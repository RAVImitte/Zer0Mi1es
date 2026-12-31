import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/card_sheet.dart';
import '../../../../core/widgets/deck_button.dart';
import '../../../../core/widgets/play_card.dart';
import '../../../../core/widgets/table_page.dart';
import '../../../couple/data/supabase_couple_repository.dart';
import '../../../daily_photo/data/supabase_photo_repository.dart';
import '../../../daily_photo/domain/daily_photo.dart';
import '../../../daily_photo/presentation/providers/photo_providers.dart';
import '../providers/ritual_providers.dart';
import '../providers/today_signal.dart';

/// A private photo, fetched with a short-lived link.
class PrivatePhoto extends ConsumerWidget {
  const PrivatePhoto({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.width,
  });

  final String path;
  final BoxFit fit;

  /// Logical width it is shown at, so small cards decode small images.
  final double? width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(photoUrlProvider(path));
    void retry() => ref.invalidate(photoUrlProvider(path));
    final failed = Center(
      child: TableIconButton(
        icon: AppIcons.undo,
        label: 'Photo didn’t load. Try again',
        onPressed: retry,
      ),
    );
    if (url.hasError) return failed;
    final link = url.value;
    if (link == null) return const TableLoading(label: 'Loading photo');
    return Image.network(
      link,
      fit: fit,
      cacheWidth: width == null
          ? null
          : (width! * MediaQuery.devicePixelRatioOf(context)).round(),
      errorBuilder: (_, _, _) => failed,
      loadingBuilder: (_, child, progress) =>
          progress == null ? child : const TableLoading(label: 'Loading photo'),
    );
  }
}

/// A photo from the camera or the gallery, or what to tell someone when their
/// phone would not open it.
Future<(File?, String?)> pickPhoto(ImageSource source) async {
  try {
    final image = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1080,
      maxHeight: 1080,
      imageQuality: 75,
    );
    return (image == null ? null : File(image.path), null);
  } on PlatformException catch (e) {
    debugPrint('picking a photo failed: $e');
    return (
      null,
      source == ImageSource.camera
          ? 'The camera didn’t open. Allow it in your phone’s settings.'
          : 'Your photos didn’t open. Allow them in your phone’s settings.',
    );
  }
}

class PhotoFace extends StatelessWidget {
  const PhotoFace({
    super.key,
    required this.photo,
    required this.label,
    required this.onTap,
  });

  final DailyPhoto photo;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    button: true,
    child: PlayCard(
      radius: AppRadii.handCard,
      padding: const EdgeInsets.all(7),
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: ColoredBox(
          color: AppColors.table,
          child: SizedBox.expand(
            child: PrivatePhoto(path: photo.storagePath, width: 200),
          ),
        ),
      ),
    ),
  );
}

Future<void> showAddPhoto(BuildContext context) => showCardSheet<void>(
  context: context,
  title: 'A photo from today',
  body: 'Anything counts. You see theirs once you’ve both added one.',
  pinned: true,
  builder: (context) => const _PhotoForm(),
);

class _PhotoForm extends ConsumerStatefulWidget {
  const _PhotoForm();

  @override
  ConsumerState<_PhotoForm> createState() => _PhotoFormState();
}

class _PhotoFormState extends ConsumerState<_PhotoForm> {
  final _caption = TextEditingController();
  File? _file;
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    setState(() => _problem = null);
    final (file, problem) = await pickPhoto(source);
    if (!mounted) return;
    setState(() {
      _file = file ?? _file;
      _problem = problem;
    });
  }

  Future<void> _share() async {
    final id = ref.read(activeCoupleIdProvider).value;
    final file = _file;
    if (id == null || file == null) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final caption = _caption.text.trim();
      await ref
          .read(photoRepositoryProvider)
          .uploadDailyPhoto(
            id,
            file,
            comment: caption.isEmpty ? null : caption,
          );
      unawaited(tellPartner(ref));
      ref.invalidate(todayPhotosProvider(id));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('photo failed: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = 'Not shared. Check your connection and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final file = _file;
    return SheetForm(
      footer: file == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DeckButton(
                  label: 'Share photo',
                  busy: _busy,
                  onPressed: _share,
                ),
                DeckLink(
                  label: 'Pick a different one',
                  onStock: true,
                  onPressed: _busy ? null : () => setState(() => _file = null),
                ),
              ],
            ),
      builder: (context, room) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (file == null) ...[
            DeckButton(
              label: 'Take a photo',
              icon: AppIcons.camera,
              onPressed: () => _pick(ImageSource.camera),
            ),
            const SizedBox(height: 10),
            DeckButton(
              label: 'Choose a photo',
              icon: AppIcons.image,
              kind: DeckButtonKind.onStock,
              onPressed: () => _pick(ImageSource.gallery),
            ),
          ] else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.control),
              child: Image.file(
                file,
                height: (room - 230).clamp(120.0, 300.0),
                fit: BoxFit.cover,
                semanticLabel: 'Your photo',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _caption,
              buildCounter: quietCounter,
              maxLength: 120,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Caption (optional)',
              ),
            ),
          ],
          if (_problem != null) ...[
            const SizedBox(height: 12),
            Text(
              _problem!,
              style: text.labelMedium?.copyWith(color: AppColors.red),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> showPhoto(
  BuildContext context, {
  required DailyPhoto photo,
  required String partner,
  required bool mine,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => PhotoPage(photo: photo, partner: partner, mine: mine),
  ),
);

const _reactions = ['💖', '🔥', '😂', '🥺', '😍'];

class PhotoPage extends ConsumerStatefulWidget {
  const PhotoPage({
    super.key,
    required this.photo,
    required this.partner,
    required this.mine,
  });

  final DailyPhoto photo;
  final String partner;
  final bool mine;

  @override
  ConsumerState<PhotoPage> createState() => _PhotoPageState();
}

class _PhotoPageState extends ConsumerState<PhotoPage> {
  late String? _emoji = widget.photo.reactionEmoji;
  bool _saving = false;

  Future<void> _react(String emoji) async {
    final before = _emoji;
    HapticFeedback.lightImpact();
    setState(() => _emoji = emoji);
    try {
      await ref
          .read(photoRepositoryProvider)
          .reactToPhoto(widget.photo.id, emoji: emoji);
      final id = ref.read(activeCoupleIdProvider).value;
      if (id != null) ref.invalidate(todayPhotosProvider(id));
    } catch (e) {
      debugPrint('reaction failed: $e');
      if (!mounted) return;
      setState(() => _emoji = before);
      notify(
        context,
        'Reaction not sent. Check your connection and try again.',
      );
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    File? file;
    try {
      final url = await ref.read(
        photoUrlProvider(widget.photo.storagePath).future,
      );
      final client = HttpClient();
      try {
        final response = await (await client.getUrl(Uri.parse(url))).close();
        if (response.statusCode != 200) {
          throw HttpException('status ${response.statusCode}');
        }
        final dir = await getTemporaryDirectory();
        file = File('${dir.path}/zero_miles_${widget.photo.id}.jpg');
        await response.pipe(file.openWrite());
      } finally {
        client.close();
      }
      await Gal.putImage(file.path);
      if (mounted) notify(context, 'Saved to your photos.');
    } catch (e) {
      debugPrint('saving a photo failed: $e');
      if (mounted) notify(context, 'Photo not saved. Try again.');
    } finally {
      // A private photo should not linger in temporary storage.
      if (file != null && file.existsSync()) await file.delete();
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final photo = widget.photo;
    final note = (photo.comment ?? '').trim();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlay,
      child: TablePage(
        title: widget.mine ? 'Your photo' : '${widget.partner}’s photo',
        scroll: false,
        actions: [
          TableIconButton(
            icon: AppIcons.download,
            label: 'Save to your photos',
            onPressed: _saving ? null : _save,
          ),
        ],
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: InteractiveViewer(
                  maxScale: 4,
                  child: PrivatePhoto(
                    path: photo.storagePath,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              if (note.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  note,
                  style: text.bodyLarge?.copyWith(color: AppColors.onTable),
                ),
              ],
              const SizedBox(height: 12),
              if (widget.mine)
                Text(
                  _emoji == null
                      ? 'No reaction yet'
                      : '${widget.partner} reacted $_emoji',
                  style: text.labelLarge?.copyWith(
                    color: AppColors.onTableSoft,
                  ),
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final emoji in _reactions)
                      Semantics(
                        button: true,
                        selected: _emoji == emoji,
                        child: Material(
                          color: _emoji == emoji
                              ? AppColors.sun
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(AppRadii.control),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(
                              AppRadii.control,
                            ),
                            onTap: () => _react(emoji),
                            child: SizedBox.square(
                              dimension: 54,
                              child: Center(
                                child: Text(
                                  emoji,
                                  style: const TextStyle(fontSize: 28),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
