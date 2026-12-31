import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/utils/names.dart';
import '../../../core/widgets/card_sheet.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/table_page.dart';
import '../../auth/data/supabase_auth_repository.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../../figure/domain/figure.dart';
import '../../figure/presentation/figure_painter.dart';
import '../../people/data/people.dart';
import '../../today/presentation/providers/ritual_providers.dart';
import '../data/canvas_repository.dart';
import '../domain/ideas.dart';
import '../domain/stroke.dart';
import 'card_back.dart';
import 'sketchbook_screen.dart';

const _inks = <String, Color>{
  'White': AppColors.stock,
  'Yellow': AppColors.sun,
  'Peach': AppColors.dawn,
  'Pink': AppColors.blush,
  'Red': AppColors.red,
  'Orange': Color(0xFFF58A3C),
  'Mint': AppColors.mint,
  'Green': AppColors.leaf,
  'Blue': AppColors.sky,
  'Lilac': Color(0xFFBCA7E8),
  'Purple': Color(0xFF6F4AA5),
  'Black': AppColors.ink,
};

const _papers = <String, Color>{
  'Red paper': AppColors.red,
  'White paper': AppColors.stock,
  'Pink paper': AppColors.table,
  'Sky paper': AppColors.afternoon,
  'Mint paper': AppColors.mint,
  'Yellow paper': Color(0xFFFFE7A3),
  'Lilac paper': AppColors.tableNight,
  'Night paper': AppColors.night,
};

const _stamps = [
  '💋', '💖', '🌸', '⭐', '🐻', '🐰', '🌙', '☁️', '🍓', '🦋', '🌈', '✨', '🎈', //
];

const _widths = <String, double>{'Thin': 4, 'Medium': 9, 'Thick': 18};

/// Both people draw on one page, live. The page is also what hides unopened
/// answers, so it is always worth coming back to.
class CanvasScreen extends ConsumerStatefulWidget {
  const CanvasScreen({super.key});

  @override
  ConsumerState<CanvasScreen> createState() => _CanvasScreenState();
}

class _CanvasScreenState extends ConsumerState<CanvasScreen>
    with SingleTickerProviderStateMixin {
  // Held as fields because leaving the screen still has to save.
  late final CanvasRepository _repo = ref.read(canvasRepositoryProvider);
  late final SupabaseClient _client = ref.read(supabaseClientProvider);
  String? _coupleId;
  late final String? _uid = ref.read(currentUserIdProvider);
  late final _replay = AnimationController(vsync: this);

  List<Stroke> _strokes = [];

  /// Drawn on this phone during this visit. Only these can be undone.
  final List<Stroke> _mine = [];

  /// Mine, not yet stored.
  final Set<Stroke> _unsaved = {};
  Stroke? _current;

  /// What the partner is drawing this very moment.
  Stroke? _theirs;
  int _revision = 0;
  int _sentPoints = 0;
  DateTime _sentAt = DateTime(0);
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
  bool _keeping = false;
  Pen _pen = Pen.marker;
  double _width = _widths['Medium']!;
  Color _ink = AppColors.stock;
  String _stamp = _stamps.first;

  @override
  void initState() {
    super.initState();
    _replay.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) setState(() {});
    });
    // Keeps the couple around while it loads.
    ref.listenManual(activeCoupleIdProvider, (_, _) {});
    _load();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _partnerTimer?.cancel();
    _replay.dispose();
    if (_dirty) unawaited(_save(leaving: true));
    if (_live != null) _client.removeChannel(_live!);
    if (_table != null) _client.removeChannel(_table!);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadFailed = false);
    try {
      final id = _coupleId = await ref.read(activeCoupleIdProvider.future);
      if (id == null || _uid == null) throw StateError('not paired');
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

  // Together --------------------------------------------------------------

  void _listen(String id) {
    _table = _repo.subscribe(
      id,
      onRemote: (mural) {
        if (!mounted) return;
        final remote = strokesFrom(mural.strokes);
        setState(() {
          _strokes = [
            ...remote,
            for (final stroke in _unsaved)
              if (!remote.any(stroke.same)) stroke,
          ];
          _revision++;
        });
      },
    );
    _live = _client.channel('canvas:$id')
      ..onBroadcast(event: 'move', callback: _onMove)
          .onBroadcast(event: 'stroke', callback: _onStroke)
          .onBroadcast(event: 'clear', callback: _onClear)
          .subscribe();
  }

  bool _fromPartner(Map<String, dynamic> payload) =>
      mounted && payload['user_id'] != _uid;

  void _seePartner() {
    _partnerTimer?.cancel();
    _partnerTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _partnerDrawing = false;
          _theirs = null;
        });
      }
    });
    _partnerDrawing = true;
  }

  /// The newest few points of a line that is still being drawn.
  void _onMove(Map<String, dynamic> payload) {
    if (!_fromPartner(payload)) return;
    final part = Stroke.fromJson(payload);
    if (part == null || part.points.isEmpty) return;
    setState(() {
      _seePartner();
      if (payload['first'] == true || _theirs == null) {
        _theirs = part;
      } else {
        _theirs!.points.addAll(part.points);
      }
      _revision++;
    });
  }

  void _onStroke(Map<String, dynamic> payload) {
    if (!_fromPartner(payload)) return;
    final stroke = Stroke.fromJson(payload);
    if (stroke == null) return;
    setState(() {
      _seePartner();
      _theirs = null;
      _strokes = [..._strokes, stroke];
    });
  }

  void _onClear(Map<String, dynamic> payload) {
    if (!_fromPartner(payload)) return;
    _replay.stop();
    setState(() {
      _strokes = [];
      _theirs = null;
      _mine.clear();
      _unsaved.clear();
    });
    ref.invalidate(sketchbookProvider);
    if (payload['kept'] == true) {
      notify(context, 'This page is in your sketchbook. Here’s a fresh one.');
    }
  }

  void _tell(String event, Map<String, dynamic> what) => _live
      ?.sendBroadcastMessage(event: event, payload: {'user_id': _uid, ...what});

  /// Sends the points drawn since last time, a few times a second.
  void _share(Stroke stroke) {
    final now = DateTime.now();
    if (now.difference(_sentAt) < const Duration(milliseconds: 110)) return;
    _sentAt = now;
    final part = Stroke(
      stroke.color,
      stroke.points.sublist(_sentPoints),
      erase: stroke.erase,
      width: stroke.width,
      pen: stroke.pen,
      stamp: stroke.stamp,
    );
    _tell('move', {...part.toJson(), 'first': _sentPoints == 0});
    _sentPoints = stroke.points.length;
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

  // Drawing ---------------------------------------------------------------

  Offset _at(Offset local, Size size) => Offset(
    (local.dx / size.width).clamp(0.0, 1.0),
    (local.dy / size.height).clamp(0.0, 1.0),
  );

  void _begin(Offset local, Size size) {
    if (_replay.isAnimating) {
      _replay.stop();
      setState(() {});
      return;
    }
    final stamping = !_erasing && _pen == Pen.stamp;
    if (stamping) HapticFeedback.lightImpact();
    final stroke = Stroke(
      _ink,
      [_at(local, size)],
      erase: _erasing,
      width: _erasing
          ? _width * 2.2
          : stamping
          ? _width * 3 + 26
          : _width,
      // Paper is only laid from the paper row, never drawn with.
      pen: _erasing || _pen == Pen.paper ? Pen.marker : _pen,
      stamp: stamping ? _stamp : null,
    );
    _sentPoints = 0;
    setState(() => _current = stroke);
    _share(stroke);
  }

  void _extend(Offset local, Size size) {
    final current = _current;
    if (current == null) return;
    final next = _at(local, size);
    setState(() {
      if (current.pen == Pen.stamp) {
        // A stamp follows the finger until it is let go.
        current.points[0] = next;
      } else {
        // Points closer than this only make the drawing heavier to store.
        final step = next - current.points.last;
        if (Offset(step.dx * size.width, step.dy * size.height).distance < 2) {
          return;
        }
        current.points.add(next);
      }
      _revision++;
    });
    if (current.pen != Pen.stamp) _share(current);
  }

  void _finish() {
    final stroke = _current;
    if (stroke == null) return;
    _current = null;
    _add(stroke);
  }

  void _add(Stroke stroke) {
    setState(() {
      _strokes = [..._strokes, stroke];
      _mine.add(stroke);
      _unsaved.add(stroke);
    });
    _tell('stroke', stroke.toJson());
    _changed();
  }

  void _undo() {
    if (_mine.isEmpty) return;
    final last = _mine.removeLast();
    setState(() {
      _unsaved.remove(last);
      _strokes = [
        for (final s in _strokes)
          if (!identical(s, last) && !s.same(last)) s,
      ];
    });
    _changed();
  }

  /// Draws the whole page again from the first line.
  void _playBack() {
    if (_replay.isAnimating) {
      _replay.stop();
      setState(() {});
      return;
    }
    final ink = inkIn(_strokes);
    if (ink == 0) return;
    _replay
      ..duration = Duration(milliseconds: (ink * 9).clamp(1500, 12000))
      ..forward(from: 0);
    setState(() {});
  }

  /// Empties the page for both people. False when nothing changed.
  Future<bool> _freshPage({required bool kept}) async {
    final before = _strokes;
    setState(() {
      _strokes = [];
      _mine.clear();
      _unsaved.clear();
    });
    if (await _save()) {
      _tell('clear', {'kept': kept});
      return true;
    }
    if (mounted) {
      setState(() {
        _strokes = before;
        _dirty = false;
        _saveFailed = false;
      });
    }
    return false;
  }

  Future<void> _wipe() async {
    final ok = await confirmOnCard(
      context: context,
      title: 'Wipe the whole page?',
      body: 'This removes what both of you drew. It can’t be undone.',
      action: 'Wipe it',
      cancel: 'Leave it',
      danger: true,
    );
    if (!ok || !mounted) return;
    if (!await _freshPage(kept: false) && mounted) {
      notify(context, 'Not wiped. Check your connection and try again.');
    }
  }

  Future<void> _keep() async {
    final id = _coupleId;
    if (id == null || _keeping) return;
    setState(() => _keeping = true);
    try {
      final page = await pagePng(_strokes, card: AppColors.red);
      await _repo.keepPage(id, Uint8List.fromList(page));
      if (!mounted) return;
      ref.invalidate(sketchbookProvider);
      final fresh = await _freshPage(kept: true);
      if (!mounted) return;
      notify(
        context,
        fresh
            ? 'Kept in your sketchbook. Here’s a fresh page.'
            : 'Kept in your sketchbook. This page is still here too.',
      );
    } catch (e) {
      debugPrint('page not kept: $e');
      if (mounted) {
        notify(context, 'Not kept. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _keeping = false);
    }
  }

  Future<void> _saveToPhone() async {
    try {
      final page = await pagePng(_strokes, card: AppColors.red);
      await Gal.putImageBytes(
        Uint8List.fromList(page),
        name: 'zero_miles_${DateTime.now().millisecondsSinceEpoch}',
      );
      if (mounted) notify(context, 'Saved to your photos.');
    } catch (e) {
      debugPrint('page not saved to the phone: $e');
      if (mounted) notify(context, 'Not saved. Try again.');
    }
  }

  Future<void> _more() async {
    final drawn = _strokes.isNotEmpty;
    final what = await showCardSheet<Future<void> Function()>(
      context: context,
      title: 'This page',
      body: drawn ? null : 'Draw something first, then you can keep it.',
      builder: (context) {
        Widget choice(
          String label,
          IconData icon,
          Future<void> Function()? run, {
          DeckButtonKind kind = DeckButtonKind.onStock,
        }) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: DeckButton(
            label: label,
            icon: icon,
            kind: kind,
            onPressed: run == null ? null : () => Navigator.pop(context, run),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            choice(
              'Keep it and start a new one',
              AppIcons.star,
              drawn ? _keep : null,
              kind: DeckButtonKind.main,
            ),
            choice(
              'Open your sketchbook',
              AppIcons.book,
              () async => unawaited(this.context.push(AppRoutes.sketchbook)),
            ),
            choice(
              'Save to your photos',
              AppIcons.download,
              drawn ? _saveToPhone : null,
            ),
            choice(
              'Wipe the page',
              AppIcons.trash,
              drawn ? _wipe : null,
            ),
          ],
        );
      },
    );
    if (what != null && mounted) await what();
  }

  // Layout ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final playing = _replay.isAnimating;
    final note = _saveFailed
        ? 'Not saved yet. It retries when you draw again.'
        : _keeping
        ? 'Keeping this page'
        : _partnerDrawing
        ? '$partner is drawing with you'
        : 'Today’s idea: ${ideaFor(ref.watch(sharedDayProvider))}';
    return TablePage(
      title: 'Draw together',
      scroll: false,
      actions: [
        TableIconButton(
          icon: AppIcons.undo,
          label: 'Undo your last line',
          onPressed: _mine.isEmpty || playing ? null : _undo,
        ),
        TableIconButton(
          icon: playing ? AppIcons.stop : AppIcons.play,
          label: playing ? 'Stop' : 'Watch it being drawn',
          onPressed: _strokes.isEmpty ? null : _playBack,
        ),
        TableIconButton(
          icon: AppIcons.more,
          label: 'Keep, save or wipe',
          onPressed: _loaded && !_keeping ? _more : null,
        ),
      ],
      footer: _loaded ? _tools() : null,
      child: _loadFailed
          ? TableMessage.failed(
              title: 'Your drawing didn’t load',
              onRetry: _load,
            )
          : !_loaded
          ? const TableLoading(label: 'Loading your drawing')
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    note,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: text.labelMedium?.copyWith(color: AppColors.onTable),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: AspectRatio(aspectRatio: kCardAspect, child: _page()),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _page() => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      final current = _current;
      final theirs = _theirs;
      // Erasing has to happen inside the drawing. New lines lie on top, so a
      // moving finger never repaints everything.
      final under = [
        ..._strokes,
        if (theirs != null && theirs.erase) theirs,
        if (current != null && current.erase) current,
      ];
      final over = [
        if (theirs != null && !theirs.erase) theirs,
        if (current != null && !current.erase) current,
      ];
      final erasing = under.length != _strokes.length;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Semantics(
            label: 'Drawing area',
            child: GestureDetector(
              // Pan, so drawing sideways is never mistaken for going back.
              onPanDown: (d) => _begin(d.localPosition, size),
              onPanUpdate: (d) => _extend(d.localPosition, size),
              onPanEnd: (_) => _finish(),
              onPanCancel: _finish,
              child: Container(
                clipBehavior: Clip.antiAlias,
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: AppColors.ink, width: 3),
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.card),
                ),
                child: ColoredBox(
                  color: AppColors.red,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(
                        child: AnimatedBuilder(
                          animation: _replay,
                          builder: (context, _) => CustomPaint(
                            painter: StrokesPainter(
                              erasing ? under : _strokes,
                              revision: erasing ? _revision : 0,
                              ink: _replay.isAnimating
                                  ? (_replay.value * inkIn(_strokes)).ceil()
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      if (!_replay.isAnimating)
                        RepaintBoundary(
                          child: CustomPaint(
                            painter: StrokesPainter(over, revision: _revision),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (theirs != null)
            _PartnerPen(
              at: Offset(
                theirs.points.last.dx * size.width,
                theirs.points.last.dy * size.height,
              ),
            ),
        ],
      );
    },
  );

  Widget _tools() {
    final paper = !_erasing && _pen == Pen.paper;
    final stamps = !_erasing && _pen == Pen.stamp;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              for (final (label, pen) in const [
                ('Marker', Pen.marker),
                ('Glow', Pen.glow),
                ('Rainbow', Pen.rainbow),
                ('Hearts', Pen.hearts),
                ('Stamps', Pen.stamp),
                ('Paper', Pen.paper),
              ])
                Expanded(
                  child: _PenButton(
                    label: label,
                    pen: pen,
                    color: _ink,
                    stamp: _stamp,
                    selected: !_erasing && _pen == pen,
                    onTap: () => setState(() {
                      _pen = pen;
                      _erasing = false;
                    }),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                if (stamps)
                  for (final stamp in _stamps)
                    _Tool(
                      label: '$stamp stamp',
                      selected: _stamp == stamp,
                      onTap: () => setState(() => _stamp = stamp),
                      child: Text(stamp, style: const TextStyle(fontSize: 25)),
                    )
                else if (paper)
                  for (final MapEntry(key: name, value: color)
                      in _papers.entries)
                    _Tool(
                      label: name,
                      selected: false,
                      onTap: () => _add(
                        Stroke(color, const [Offset(0.5, 0.5)], pen: Pen.paper),
                      ),
                      child: _Swatch(color: color, paper: true),
                    )
                else
                  for (final MapEntry(key: name, value: color) in _inks.entries)
                    _Tool(
                      label: '$name ink',
                      selected: !_erasing && _ink == color,
                      onTap: () => setState(() {
                        _ink = color;
                        _erasing = false;
                        // The rainbow brings its own colours.
                        if (_pen == Pen.rainbow) _pen = Pen.marker;
                      }),
                      child: _Swatch(color: color),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              for (final MapEntry(key: name, value: width) in _widths.entries)
                _Tool(
                  label: '$name line',
                  selected: _width == width,
                  onTap: () => setState(() => _width = width),
                  child: Container(
                    width: width + 5,
                    height: width + 5,
                    decoration: const BoxDecoration(
                      color: AppColors.onTable,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => setState(() => _erasing = !_erasing),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: AppColors.ink,
                  backgroundColor: _erasing ? AppColors.sun : null,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.control),
                  ),
                  textStyle: Theme.of(context).textTheme.labelMedium,
                ),
                icon: Icon(AppIcons.erase, size: 22),
                label: Text(_erasing ? 'Erasing' : 'Erase'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The partner's face follows their finger, so you can see where they are.
class _PartnerPen extends ConsumerWidget {
  const _PartnerPen({required this.at});

  final Offset at;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AnimatedPositioned(
    duration: AppMotion.reduced(context)
        ? Duration.zero
        : const Duration(milliseconds: 120),
    left: at.dx - 21,
    top: at.dy - 52,
    child: IgnorePointer(
      child: ExcludeSemantics(
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.stock,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.ink, width: 2.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: FigureHead(
            figure: ref.watch(partnerFigureProvider),
            clothes:
                ref.watch(partnerClothesProvider) ??
                Clothes.defaultFor(
                  null,
                  ref.watch(partnerFigureProvider).gender,
                ),
            mood: FaceMood.happy,
            size: 37,
          ),
        ),
      ),
    ),
  );
}

/// A pen, shown by a line drawn with it.
class _PenButton extends StatelessWidget {
  const _PenButton({
    required this.label,
    required this.pen,
    required this.color,
    required this.stamp,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Pen pen;
  final Color color;
  final String stamp;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: selected ? AppColors.sun : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.field),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.field),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(3, 4, 3, 4),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 32,
                    color: pen == Pen.paper ? AppColors.stock : AppColors.red,
                    child: switch (pen) {
                      Pen.stamp => Center(
                        child: Text(stamp, style: const TextStyle(fontSize: 19)),
                      ),
                      Pen.paper => Center(
                        child: Icon(
                          AppIcons.palette,
                          size: 21,
                          color: AppColors.ink,
                        ),
                      ),
                      _ => CustomPaint(
                        painter: StrokesPainter([_sample()]),
                        child: const SizedBox.expand(),
                      ),
                    },
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Stroke _sample() => Stroke(
    // Red ink would vanish on the red card.
    color == AppColors.red ? AppColors.stock : color,
    [
      for (var i = 0; i <= 14; i++)
        Offset(0.15 + 0.05 * i, 0.5 + 0.2 * math.sin(i * 0.45)),
    ],
    width: pen == Pen.hearts ? 34 : 38,
    pen: pen,
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, this.paper = false});

  final Color color;
  final bool paper;

  @override
  Widget build(BuildContext context) => Container(
    width: paper ? 25 : 30,
    height: paper ? 34 : 30,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(paper ? 6 : 15),
      border: Border.all(color: AppColors.ink, width: 2),
    ),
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
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.field),
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.sun : null,
          borderRadius: BorderRadius.circular(AppRadii.field),
        ),
        child: child,
      ),
    ),
  );
}
