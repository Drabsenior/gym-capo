import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/format.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/state/loadable.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../progress/ui/sheets.dart';
import '../data/body.dart';
import '../data/body_repository.dart';
import '../logic/body_cubits.dart';
import 'photo_image.dart';

class BodyPhotosPage extends StatefulWidget {
  const BodyPhotosPage({super.key});

  @override
  State<BodyPhotosPage> createState() => _BodyPhotosPageState();
}

class _BodyPhotosPageState extends State<BodyPhotosPage> {
  Pose? _pose;
  final _picked = <BodyPhoto>[];
  bool _comparing = false;

  void _toggle(BodyPhoto photo) {
    setState(() {
      if (_picked.contains(photo)) {
        _picked.remove(photo);
      } else {
        if (_picked.length == 2) _picked.removeAt(0);
        _picked.add(photo);
      }
    });
  }

  void _compare() {
    final pair = [..._picked]..sort((a, b) => a.takenOn.compareTo(b.takenOn));
    context.push(Routes.comparePhotos, extra: pair);
  }

  Future<void> _add() => showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => AddPhotoSheet(
      source: context.read<PhotoSource>(),
      onUpload: context.read<BodyPhotosCubit>().upload,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Body photos'),
        actions: [
          TextButton(
            onPressed: () => setState(() {
              _comparing = !_comparing;
              _picked.clear();
            }),
            child: Text(_comparing ? 'Cancel' : 'Compare'),
          ),
        ],
      ),
      floatingActionButton: _comparing
          ? FloatingActionButton.extended(
              key: const Key('compare_go'),
              onPressed: _picked.length == 2 ? _compare : null,
              backgroundColor: _picked.length == 2 ? null : theme.disabledColor,
              icon: const Icon(Icons.compare_rounded),
              label: Text(
                _picked.length == 2 ? 'Compare these two' : 'Pick two photos',
              ),
            )
          : FloatingActionButton.extended(
              key: const Key('add_photo'),
              onPressed: _add,
              icon: const Icon(Icons.add_a_photo_rounded),
              label: const Text('Add photo'),
            ),
      body: BlocBuilder<BodyPhotosCubit, Loadable<List<BodyPhoto>>>(
        builder: (context, state) {
          final photos = (state.data ?? const <BodyPhoto>[])
              .where((p) => _pose == null || p.pose == _pose)
              .toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Brand.violet.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  '🔒 Only you can see these. They\'re encrypted on our server and never shown to the AI.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _pose == null,
                    onSelected: (_) => setState(() => _pose = null),
                  ),
                  for (final p in Pose.values)
                    ChoiceChip(
                      label: Text('${p.emoji} ${p.label}'),
                      selected: _pose == p,
                      onSelected: (_) => setState(() => _pose = p),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (state.isFirstLoad)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (photos.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'No photos yet. Same pose, same light, every few weeks: future you will thank you 📸',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 0.62,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: photos.length,
                  itemBuilder: (context, i) => _Tile(
                    photo: photos[i],
                    picked: _picked.contains(photos[i]),
                    onTap: _comparing
                        ? () => _toggle(photos[i])
                        : () => _open(photos[i]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _open(BodyPhoto photo) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _PhotoViewer(
        photo: photo,
        onDelete: () => context.read<BodyPhotosCubit>().delete(photo.id),
      ),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.photo, required this.picked, required this.onTap});

  final BodyPhoto photo;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      key: Key('photo_${photo.id}'),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: PhotoImage(id: photo.id),
                ),
                if (picked)
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Brand.lime, width: 4),
                    ),
                    alignment: Alignment.topRight,
                    padding: const EdgeInsets.all(6),
                    child: const CircleAvatar(
                      radius: 12,
                      backgroundColor: Brand.lime,
                      child: Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: Brand.ink,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${photo.pose.emoji} ${dayMonth(photo.takenOn)}',
            style: theme.textTheme.labelMedium,
          ),
          if (photo.weightKg != null)
            Text(kg(photo.weightKg!), style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.photo, required this.onDelete});

  final BodyPhoto photo;
  final Future<String?> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.night,
      appBar: AppBar(
        backgroundColor: Brand.night,
        foregroundColor: Colors.white,
        title: Text('${photo.pose.label} · ${shortDate(photo.takenOn)}'),
        actions: [
          IconButton(
            tooltip: 'Delete photo',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              final yes = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Delete this photo?'),
                  content: const Text(
                    "It's gone for good, from your phone and our server.",
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Keep'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (yes == true && await onDelete() == null && context.mounted) {
                Navigator.pop(context);
              }
            },
          ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          child: PhotoImage(id: photo.id, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

/// Pick the pose and the day, then take or choose the photo. It uploads
/// straight away.
class AddPhotoSheet extends StatefulWidget {
  const AddPhotoSheet({
    super.key,
    required this.source,
    required this.onUpload,
  });

  final PhotoSource source;
  final Future<String?> Function(String path, Pose pose, DateTime takenOn)
  onUpload;

  @override
  State<AddPhotoSheet> createState() => _AddPhotoSheetState();
}

class _AddPhotoSheetState extends State<AddPhotoSheet> {
  Pose _pose = Pose.front;
  final DateTime _today = dateOnly(DateTime.now());
  late DateTime _day = _today;
  bool _camera = false;

  @override
  Widget build(BuildContext context) {
    return SheetFrame(
      title: 'New progress photo 📸',
      subtitle:
          'Same pose, same spot, same light each time makes the comparison honest.',
      buttonLabel: _camera ? 'Take photo' : 'Choose from library',
      onSubmit: () async {
        final path = await widget.source.pick(camera: _camera);
        if (path == null) return 'No photo picked.';
        return widget.onUpload(path, _pose, _day);
      },
      children: [
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final p in Pose.values)
              ChoiceChip(
                label: Text('${p.emoji} ${p.label}'),
                selected: _pose == p,
                onSelected: (_) => setState(() => _pose = p),
              ),
          ],
        ),
        const SizedBox(height: 12),
        DayChips(
          today: _today,
          value: _day,
          onChanged: (d) => setState(() => _day = d),
        ),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: false,
              icon: Icon(Icons.photo_library_rounded),
              label: Text('Library'),
            ),
            ButtonSegment(
              value: true,
              icon: Icon(Icons.photo_camera_rounded),
              label: Text('Camera'),
            ),
          ],
          selected: {_camera},
          onSelectionChanged: (v) => setState(() => _camera = v.first),
        ),
      ],
    );
  }
}
