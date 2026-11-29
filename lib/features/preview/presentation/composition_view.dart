import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../core/composition/composition.dart';
import '../../../core/models/models.dart';
import '../../../core/services/app_paths.dart';
import '../../../core/services/image_probe.dart';
import '../../editor/application/selection.dart';
import '../../images/application/images_controller.dart';
import '../../projects/application/project_providers.dart';
import '../application/playback_controller.dart';

/// Dimensões lidas do arquivo, para imagens antigas sem `sourceWidth`.
final imageDimensionsProvider = FutureProvider.family<ImageDimensions?, String>(
  (ref, path) => ref.read(imageProbeProvider).dimensions(path),
);

/// Renderiza o canvas no frame atual do cursor, usando a mesma geometria
/// do render final ([Composition]). Com uma imagem selecionada e parada,
/// permite arrastar (posição) e rolar a roda do mouse (zoom).
class CompositionView extends ConsumerWidget {
  const CompositionView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(projectProvider);
    final timeline = ref.watch(timelineProvider);
    final playback = ref.watch(playbackProvider);
    final selectedId = ref.watch(selectedImageIdProvider);
    if (session == null || timeline == null) return const SizedBox.shrink();

    final project = session.project;
    final canvas = project.canvas;
    final state = timeline.stateAt(playback.frame);

    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = constraints.maxWidth / canvas.width;
        final w = canvas.width * scale;
        final h = canvas.height * scale;

        final layers = <Widget>[];
        String? editableId;
        if (state != null) {
          final current = project.images[state.clipIndex];
          final p = state.transitionProgress;
          if (state.inTransition) {
            final previous = project.images[state.previousClipIndex!];
            final type = timeline.clips[state.clipIndex].transition;
            final (prevShift, curShift, curOpacity) = _transitionPose(
              type,
              p,
              w,
              h,
            );
            layers
              ..add(
                _layer(
                  ref,
                  session.layout,
                  project,
                  previous,
                  scale,
                  prevShift,
                  1,
                ),
              )
              ..add(
                _layer(
                  ref,
                  session.layout,
                  project,
                  current,
                  scale,
                  curShift,
                  curOpacity,
                ),
              );
          } else {
            layers.add(
              _layer(
                ref,
                session.layout,
                project,
                current,
                scale,
                Offset.zero,
                1,
              ),
            );
            if (!playback.playing && current.id == selectedId) {
              editableId = current.id;
            }
          }
        }

        Widget canvasWidget = SizedBox(
          width: w,
          height: h,
          child: ClipRect(child: Stack(children: layers)),
        );

        if (editableId != null) {
          canvasWidget = _EditGestures(
            imageId: editableId,
            displayScale: scale,
            child: canvasWidget,
          );
        }
        return canvasWidget;
      },
    );
  }

  /// Deslocamento da imagem que sai, da que entra, e opacidade da que entra.
  static (Offset, Offset, double) _transitionPose(
    TransitionType type,
    double p,
    double w,
    double h,
  ) => switch (type) {
    TransitionType.none => (Offset.zero, Offset.zero, 1.0),
    TransitionType.fade ||
    TransitionType.dissolve => (Offset.zero, Offset.zero, p),
    TransitionType.slideLeft => (
      Offset(-p * w, 0),
      Offset((1 - p) * w, 0),
      1.0,
    ),
    TransitionType.slideRight => (
      Offset(p * w, 0),
      Offset(-(1 - p) * w, 0),
      1.0,
    ),
    TransitionType.slideUp => (Offset(0, -p * h), Offset(0, (1 - p) * h), 1.0),
    TransitionType.slideDown => (
      Offset(0, p * h),
      Offset(0, -(1 - p) * h),
      1.0,
    ),
  };

  Widget _layer(
    WidgetRef ref,
    ProjectLayout layout,
    Project project,
    ImageItem image,
    double scale,
    Offset shift,
    double opacity,
  ) {
    return _ImageLayer(
      key: ValueKey(image.id),
      image: image,
      canvas: project.canvas,
      file: layout.resolve(image.path),
      displayScale: scale,
      shift: shift,
      opacity: opacity,
    );
  }
}

class _ImageLayer extends ConsumerWidget {
  const _ImageLayer({
    super.key,
    required this.image,
    required this.canvas,
    required this.file,
    required this.displayScale,
    required this.shift,
    required this.opacity,
  });

  final ImageItem image;
  final CanvasSettings canvas;
  final String file;
  final double displayScale;
  final Offset shift;
  final double opacity;

  /// Larguras de decodificação: trocar de faixa só quando necessário evita
  /// redecodificar a cada passo de zoom.
  static const _buckets = [256, 512, 768, 1024, 1536, 2048, 3072, 4096];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var sw = image.sourceWidth?.toDouble();
    var sh = image.sourceHeight?.toDouble();
    if (sw == null || sh == null) {
      final probed = ref.watch(imageDimensionsProvider(file)).value;
      if (probed == null) return const SizedBox.shrink();
      sw = probed.width.toDouble();
      sh = probed.height.toDouble();
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => ref
            .read(imagesControllerProvider)
            .backfillDimensions(image.id, probed),
      );
    }

    final r = Composition.imageRect(
      canvas: canvas,
      image: image,
      sourceWidth: sw,
      sourceHeight: sh,
    );
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final target = r.width * displayScale * dpr;
    final cacheWidth = math.min(
      sw.round(),
      _buckets.firstWhere((b) => b >= target, orElse: () => _buckets.last),
    );

    return Positioned(
      left: r.left * displayScale + shift.dx,
      top: r.top * displayScale + shift.dy,
      width: r.width * displayScale,
      height: r.height * displayScale,
      child: Opacity(
        opacity: opacity.clamp(0, 1),
        child: Image.file(
          File(file),
          fit: BoxFit.fill, // o retângulo já preserva a proporção
          cacheWidth: cacheWidth,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, _, _) => ColoredBox(
            color: context.sg.control,
            child: Center(
              child: Icon(
                CupertinoIcons.exclamationmark_triangle,
                color: context.sg.warning,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Arrastar move a imagem; a roda do mouse altera o zoom (ancorado no centro).
class _EditGestures extends ConsumerWidget {
  const _EditGestures({
    required this.imageId,
    required this.displayScale,
    required this.child,
  });

  final String imageId;
  final double displayScale;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(imagesControllerProvider);
    return Listener(
      onPointerSignal: (event) {
        if (event is! PointerScrollEvent) return;
        final factor = math.exp(-event.scrollDelta.dy / 600);
        controller.updateImage(
          imageId,
          (i) => i.copyWith(zoom: (i.zoom * factor).clamp(0.1, 10).toDouble()),
        );
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.move,
        child: GestureDetector(
          onPanUpdate: (d) => controller.updateImage(
            imageId,
            (i) => i.copyWith(
              offsetX: i.offsetX + d.delta.dx / displayScale,
              offsetY: i.offsetY + d.delta.dy / displayScale,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
