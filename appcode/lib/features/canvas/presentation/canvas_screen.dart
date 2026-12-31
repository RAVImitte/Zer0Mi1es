import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/utils/names.dart';
import '../../../core/widgets/card_sheet.dart';
import '../../../core/widgets/table_page.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../data/canvas_repository.dart';
import '../domain/stroke.dart';
import 'card_back.dart';

const _inks = <String, Color>{
  'White': AppColors.stock,
  'Yellow': AppColors.sun,
  'Black': AppColors.ink,
  'Blue': AppColors.sky,
  'Green': AppColors.leaf,
  'Peach': AppColors.dawn,
};

const _widths = <String, double>{'Thin': 3, 'Medium': 7, 'Thick': 14};

/// Both people draw on the back of their cards, live.
class CanvasScreen extends ConsumerStatefulWidget {
  const CanvasScreen({super.key});

  @override
  ConsumerState<CanvasScreen> createState() => _CanvasScreenState();
}

class _CanvasScreenState extends ConsumerState<CanvasScreen> {
  // Held as fields because leaving the screen still has to save.
  late final CanvasRepository _repo = ref.read(canvasRepositoryProvider);
  late final SupabaseClient _client = ref.read(supabaseClientProvider);
  late final String? _coupleId = ref.read(activeCoupleIdProvider).value;
  late final String? _uid = _client.auth.currentUser?.id;

  List<Stroke> _strokes = [];

  /// Drawn on this phone during this visit. Only these can be undone.
  final List<Stroke> _mine = [];

  /// Mine, not yet stored.
  final Set<Stroke> _unsaved = {};
  Stroke? _current;
  int _revision = 0;
  RealtimeChannel? _live;
  RealtimeChannel? _table;
  Timer? _saveTimer;
  Timer? _partnerTimer;
  bool _loaded = false;
  bool _loadFailed = false;
  bool _dirty = false;
  bool _saveFailed = false;
  bool _partnerDrawing = false;
  bool _erasing = false;
  double _width = _widths['Medium']!;
  Color _ink = AppColors.stock;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _partnerTimer?.cancel();
    if (_dirty) unawaited(_save(leaving: true));
    if (_live != null) _client.removeChannel(_live!);
    if (_table != null) _client.removeChannel(_table!);
    super.dispose();
  }

  Future<void> _load() async {
    final id = _coupleId;
    if (id == null || _uid == null) return;
    setState(() => _loadFailed = false);
    try {
      final mural = await _repo.load(id);
      if (!mounted) return;
      setState(() {
        _strokes = mural == null ? [] : strokesFrom(mural.strokes);
        _loaded = true;
      });
      _listen(id);
    } catch (e) {
      debugPrint('drawing did not load: $e');
      // Never treated as an empty drawing: saving that would erase theirs.
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  static bool _same(Stroke a, Stroke b) =>
      a.color == b.color &&
      a.erase == b.erase &&
      a.points.length == b.points.length &&
      a.points.first == b.points.first &&
      a.points.last == b.points.last;

  void _listen(String id) {
    _table = _repo.subscribe(id, onRemote: (mural) {
      if (!mounted) return;
      final remote = strokesFrom(mural.strokes);
      setState(() {
        _strokes = [
          ...remote,
          for (final stroke in _unsaved)
            if (stroke.points.isNotEmpty &&
                !remote.any((r) => r.points.isNotEmpty && _same(r, stroke)))
              stroke,
        ];
        _revision++;
      });
    });
    _live = _client.channel('canvas:$id')
      ..onBroadcast(
        event: 'stroke',
        callback: (payload) {
          if (payload['user_id'] == _uid || !mounted) return;
          final stroke = Stroke.fromJson(payload);
          if (stroke == null) return;
          _partnerTimer?.cancel();
          _partnerTimer = Timer(const Duration(seconds: 3), () {
            if (mounted) setState(() => _partnerDrawing = false);
          });
          setState(() {
            _partnerDrawing = true;
            _strokes = [..._strokes, stroke];
          });
        },
      ).onBroadcast(
        event: 'clear',
        callback: (payload) {
          if (payload['user_id'] == _uid || !mounted) return;
          setState(() {
            _strokes = [];
            _mine.clear();
            _unsaved.clear();
          });
        },
      ).subscribe();
  }

  Future<bool> _save({bool leaving = false}) async {
    final id = _coupleId;
    if (!_loaded || id == null) return false;
    _saveTimer?.cancel();
    final sent = Set.of(_unsaved);
    _dirty = false;
    try {
      await _repo.save(id, [for (final s in _strokes) s.toJson()]);
      _unsaved.removeAll(sent);
      if (!leaving && mounted) {
        if (_saveFailed) setState(() => _saveFailed = false);
        ref.invalidate(cardBackProvider);
      }
      return true;
    } catch (e) {
      debugPrint('drawing did not save: $e');
      _dirty = true;
      if (!leaving && mounted) setState(() => _saveFailed = true);
      return false;
    }
  }

  void _changed() {
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), _save);
  }

  Offset _at(Offset local, Size size) => Offset(
        (local.dx / size.width).clamp(0.0, 1.0),
        (local.dy / size.height).clamp(0.0, 1.0),
      );

  void _begin(Offset local, Size size) {
    final stroke = Stroke(
      _ink,
      [_at(local, size)],
      erase: _erasing,
      width: _erasing ? _width * 2.2 : _width,
    );
    setState(() {
      _current = stroke;
      _strokes = [..._strokes, stroke];
    });
  }

  void _extend(Offset local, Size size) {
    final current = _current;
    if (current == null) return;
    final next = _at(local, size);
    // Points closer than a pixel only make the drawing heavier to store.
    if ((next - current.points.last).distance * size.width < 1.2) return;
    setState(() {
      current.points.add(next);
      _revision++;
    });
  }

  void _finish() {
    final stroke = _current;
    if (stroke == null) return;
    _current = null;
    setState(() {
      _mine.add(stroke);
      _unsaved.add(stroke);
    });
    _live?.sendBroadcastMessage(
        event: 'stroke', payload: {'user_id': _uid, ...stroke.toJson()});
    _changed();
  }

  void _undo() {
    if (_mine.isEmpty) return;
    final last = _mine.removeLast();
    setState(() {
      _unsaved.remove(last);
      _strokes = [
        for (final s in _strokes)
          if (!identical(s, last) &&
              !(s.points.isNotEmpty && _same(s, last)))
            s,
      ];
    });
    _changed();
  }

  Future<void> _clear() async {
    final ok = await confirmOnCard(
      context: context,
      title: 'Wipe the whole drawing?',
      body: 'This removes what both of you drew. It can’t be undone.',
      action: 'Wipe it',
      cancel: 'Keep it',
      danger: true,
    );
    if (!ok || !mounted) return;
    final before = _strokes;
    setState(() {
      _strokes = [];
      _mine.clear();
      _unsaved.clear();
    });
    if (await _save()) {
      _live?.sendBroadcastMessage(event: 'clear', payload: {'user_id': _uid});
    } else if (mounted) {
      setState(() {
        _strokes = before;
        _dirty = false;
        _saveFailed = false;
      });
      notify(context, 'Not wiped. Check your connection and try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final partner = firstName(ref.watch(partnerNameProvider).value);
    return TablePage(
      title: 'Your drawing',
      scroll: false,
      actions: [
        TableIconButton(
          icon: AppIcons.undo,
          label: 'Undo your last line',
          onPressed: _mine.isEmpty ? null : _undo,
        ),
        TableIconButton(
          icon: AppIcons.trash,
          label: 'Wipe the drawing',
          onPressed: _strokes.isEmpty || !_loaded ? null : _clear,
        ),
      ],
      footer: _loaded ? _tools() : null,
      child: _loadFailed
          ? TableMessage.failed(
              title: 'Your drawing didn’t load', onRetry: _load)
          : !_loaded
              ? const TableLoading(label: 'Loading your drawing')
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 6),
                      child: Text(
                        _saveFailed
                            ? 'Not saved yet. It retries when you draw again.'
                            : _partnerDrawing
                                ? '$partner is drawing'
                                : _strokes.isEmpty
                                    ? 'Draw together. It covers your hidden answers.'
                                    : 'Saved for both of you',
                        style: text.labelMedium
                            ?.copyWith(color: AppColors.onTableSoft),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: AspectRatio(
                            aspectRatio: kCardAspect,
                            child: _card(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _card() => LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest;
          return Semantics(
            label: 'Drawing area',
            child: GestureDetector(
              // Pan, so drawing sideways is never mistaken for going back.
              onPanDown: (d) => _begin(d.localPosition, size),
              onPanUpdate: (d) => _extend(d.localPosition, size),
              onPanEnd: (_) => _finish(),
              onPanCancel: _finish,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.card),
                child: ColoredBox(
                  color: AppColors.red,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: StrokesPainter(_strokes, revision: _revision),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );

  Widget _tools() => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final MapEntry(key: name, value: color) in _inks.entries)
                _Tool(
                  label: '$name ink',
                  selected: !_erasing && _ink == color,
                  onTap: () => setState(() {
                    _ink = color;
                    _erasing = false;
                  }),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.onTable, width: 1.5),
                    ),
                    child: const SizedBox.square(dimension: 28),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final MapEntry(key: name, value: width)
                  in _widths.entries) ...[
                _Tool(
                  label: '$name line',
                  selected: _width == width,
                  onTap: () => setState(() => _width = width),
                  child: Container(
                    width: 26,
                    height: width + 1,
                    decoration: BoxDecoration(
                      color: AppColors.onTable,
                      borderRadius: BorderRadius.circular(width),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              const Spacer(),
              TextButton.icon(
                onPressed: () => setState(() => _erasing = !_erasing),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor:
                      _erasing ? AppColors.ink : AppColors.onTable,
                  backgroundColor: _erasing ? AppColors.sun : null,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control)),
                  textStyle: Theme.of(context).textTheme.labelMedium,
                ),
                icon: Icon(AppIcons.erase, size: 22),
                label: Text(_erasing ? 'Erasing' : 'Erase'),
              ),
            ],
          ),
        ],
      );
}

class _Tool extends StatelessWidget {
  const _Tool({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.field),
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.field),
              border: Border.all(
                color: selected ? AppColors.sun : Colors.transparent,
                width: 3,
              ),
            ),
            child: child,
          ),
        ),
      );
}
