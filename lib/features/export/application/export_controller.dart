import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/render/ffmpeg_command_builder.dart';
import '../../../core/render/render_service.dart';
import '../../../core/render/split_planner.dart';
import '../../../core/timeline/timeline.dart';
import '../../audio/application/audio_controller.dart';
import '../../preview/application/playback_controller.dart';
import '../../projects/application/project_providers.dart';

/// Divisão prevista com o limite atual (usada na timeline e no diálogo).
final splitPlanProvider = Provider<SplitPlan?>((ref) {
  final timeline = ref.watch(timelineProvider);
  final maxMs = ref.watch(
    projectProvider.select((s) => s?.project.export.maxSegmentDurationMs),
  );
  if (timeline == null || maxMs == null || timeline.isEmpty) return null;
  return SplitPlanner.plan(
    timeline,
    maxFrames: msToFrames(maxMs, timeline.fps),
  );
});

final renderServiceProvider = Provider<RenderService>(
  (ref) => RenderService(ref.watch(mediaInfoProvider)),
);

sealed class ExportState {
  const ExportState();
}

class ExportIdle extends ExportState {
  const ExportIdle();
}

class ExportRunning extends ExportState {
  const ExportRunning(this.progress, {this.cancelling = false});

  final RenderProgress progress;
  final bool cancelling;
}

class ExportDone extends ExportState {
  const ExportDone(this.result);

  final RenderResult result;
}

class ExportFailed extends ExportState {
  const ExportFailed(this.message, [this.details]);

  final String message;
  final String? details;
}

class ExportCancelled extends ExportState {
  const ExportCancelled();
}

/// Controla uma exportação por vez. O FFmpeg roda como processo externo,
/// então a interface continua responsiva durante todo o render.
class ExportController extends Notifier<ExportState> {
  CancelToken? _cancel;
  Future<void>? _running;

  @override
  ExportState build() => const ExportIdle();

  bool get isRunning => state is ExportRunning;

  Future<void> start({RenderQuality quality = RenderQuality.standard}) {
    if (isRunning) return _running ?? Future.value();
    return _running = _start(quality).whenComplete(() => _running = null);
  }

  Future<void> _start(RenderQuality quality) async {
    final project = ref.read(projectProvider.notifier);
    final session = ref.read(projectProvider);
    if (session == null) return;
    ref.read(playbackProvider.notifier).pause();
    await project.flush(); // exporta exatamente o que está salvo
    final cancel = _cancel = CancelToken();
    state = const ExportRunning(
      RenderProgress(
        stage: RenderStage.preparing,
        fraction: 0,
        elapsed: Duration.zero,
      ),
    );
    try {
      final result = await ref
          .read(renderServiceProvider)
          .render(
            ref.read(projectProvider) ?? session,
            quality: quality,
            cancel: cancel,
            onProgress: (progress) {
              final current = state;
              state = ExportRunning(
                progress,
                cancelling: current is ExportRunning && current.cancelling,
              );
            },
          );
      state = ExportDone(result);
    } on RenderCancelledException {
      state = const ExportCancelled();
    } on RenderException catch (e) {
      state = ExportFailed(e.message, e.details);
    } catch (e) {
      state = ExportFailed('Erro inesperado durante a exportação.', '$e');
    } finally {
      _cancel = null;
    }
  }

  /// Pede o cancelamento e aguarda a limpeza dos arquivos temporários.
  Future<void> cancel() async {
    final current = state;
    if (current is ExportRunning) {
      state = ExportRunning(current.progress, cancelling: true);
    }
    _cancel?.cancel();
    await _running;
  }

  void reset() {
    if (!isRunning) state = const ExportIdle();
  }
}

final exportProvider = NotifierProvider<ExportController, ExportState>(
  ExportController.new,
);
