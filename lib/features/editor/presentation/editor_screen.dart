import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../audio/presentation/audio_section.dart';
import '../../images/application/image_actions.dart';
import '../../images/application/images_controller.dart';
import '../../images/presentation/images_section.dart';
import '../../overlays/presentation/overlays_section.dart';
import '../../preview/application/playback_controller.dart';
import '../../preview/presentation/preview_area.dart';
import '../../projects/application/project_providers.dart';
import '../../timeline/presentation/timeline_panel.dart';
import '../application/selection.dart';
import 'inspector_panel.dart';

/// Layout principal do editor:
///
/// ```
/// ┌──────────┬─────────────────────┬────────────┐
/// │ mídia    │ preview 9:16        │ inspetor   │
/// ├──────────┴─────────────────────┴────────────┤
/// │ timeline                                    │
/// └─────────────────────────────────────────────┘
/// ```
class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key});

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  bool _dragging = false;

  /// Atalhos não devem disparar enquanto o usuário digita num campo.
  bool get _typing {
    final focused = FocusManager.instance.primaryFocus?.context;
    return focused != null &&
        focused.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _guard(VoidCallback action) {
    if (!_typing) action();
  }

  void _step(int delta) {
    final timeline = ref.read(timelineProvider);
    if (timeline == null || timeline.isEmpty) return;
    final frame = ref.read(playbackProvider).frame;
    final index = timeline.stateAt(frame)?.clipIndex ?? 0;
    final target = (index + delta).clamp(0, timeline.clips.length - 1);
    ref
        .read(selectionProvider.notifier)
        .selectImage(timeline.clips[target].imageId);
  }

  void _removeSelected() {
    final id = ref.read(selectedImageIdProvider);
    if (id != null) ref.read(imagesControllerProvider).remove(id);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): () =>
            _guard(ref.read(playbackProvider.notifier).toggle),
        const SingleActivator(LogicalKeyboardKey.delete): () =>
            _guard(_removeSelected),
        const SingleActivator(LogicalKeyboardKey.backspace): () =>
            _guard(_removeSelected),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _guard(() => _step(-1)),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _guard(() => _step(1)),
        const SingleActivator(LogicalKeyboardKey.home): () =>
            _guard(() => ref.read(playbackProvider.notifier).seek(0)),
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            _guard(ref.read(selectionProvider.notifier).clear),
      },
      child: Focus(
        autofocus: true,
        child: DropTarget(
          onDragEntered: (_) => setState(() => _dragging = true),
          onDragExited: (_) => setState(() => _dragging = false),
          onDragDone: (details) {
            setState(() => _dragging = false);
            ImageActions.importPaths(context, ref, [
              for (final f in details.files) f.path,
            ]);
          },
          child: Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: SgMetrics.sidebarWidth,
                          color: c.sidebar,
                          child: ListView(
                            padding: const EdgeInsets.only(bottom: 12),
                            children: const [
                              ImagesSection(),
                              OverlaysSection(),
                              AudioSection(),
                            ],
                          ),
                        ),
                        const SgDivider(vertical: true),
                        // Clicar no fundo do preview tira a seleção.
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTap: () => FocusScope.of(context).unfocus(),
                            child: const PreviewArea(),
                          ),
                        ),
                        const SgDivider(vertical: true),
                        Container(
                          width: SgMetrics.inspectorWidth,
                          color: c.sidebar,
                          child: const InspectorPanel(),
                        ),
                      ],
                    ),
                  ),
                  const SgDivider(),
                  Container(
                    height: SgMetrics.timelineHeight,
                    color: c.sidebar,
                    child: const TimelinePanel(),
                  ),
                ],
              ),
              IgnorePointer(
                child: AnimatedOpacity(
                  duration: SgMetrics.fast,
                  opacity: _dragging ? 1 : 0,
                  child: _DropOverlay(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DropOverlay extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return Container(
      margin: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(SgMetrics.radiusXL),
        border: Border.all(color: c.accent, width: 2),
      ),
      child: Center(
        child: GlassPanel(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.photo_on_rectangle, color: c.accent),
              const SizedBox(width: 12),
              Text('Solte para adicionar imagens', style: SgText.headline(c)),
            ],
          ),
        ),
      ),
    );
  }
}
