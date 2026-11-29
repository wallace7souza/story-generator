import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/audio/audio_plan.dart';
import '../../../core/services/ffmpeg/media_info_service.dart';

/// Forma de onda do arquivo inteiro, destacando o trecho selecionado.
class SourceWaveformPainter extends CustomPainter {
  SourceWaveformPainter({
    required this.waveform,
    required this.durationMs,
    required this.segmentStartMs,
    required this.segmentEndMs,
    required this.activeColor,
    required this.inactiveColor,
  });

  final Waveform? waveform;
  final int durationMs;
  final int segmentStartMs;
  final int segmentEndMs;
  final Color activeColor;
  final Color inactiveColor;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.height / 2;
    const barWidth = 2.0;
    const gap = 1.0;
    final bars = (size.width / (barWidth + gap)).floor();
    final active = Paint()..color = activeColor;
    final inactive = Paint()..color = inactiveColor;
    for (var i = 0; i < bars; i++) {
      final from = (i / bars * durationMs).round();
      final to = ((i + 1) / bars * durationMs).round();
      final peak = waveform?.peakBetween(from, to) ?? 0.25;
      final h = math.max(1.5, peak * (size.height - 2));
      final x = i * (barWidth + gap);
      final inSegment = from >= segmentStartMs && to <= segmentEndMs;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, mid - h / 2, barWidth, h),
          const Radius.circular(1),
        ),
        inSegment ? active : inactive,
      );
    }
  }

  @override
  bool shouldRepaint(SourceWaveformPainter old) =>
      old.waveform != waveform ||
      old.segmentStartMs != segmentStartMs ||
      old.segmentEndMs != segmentEndMs ||
      old.activeColor != activeColor ||
      old.durationMs != durationMs;
}

/// Forma de onda como ela soa na timeline: repetições, fades e volume.
class TimelineWaveformPainter extends CustomPainter {
  TimelineWaveformPainter({
    required this.waveform,
    required this.plan,
    required this.pxPerMs,
    required this.color,
    required this.separatorColor,
  });

  final Waveform? waveform;
  final AudioPlan plan;
  final double pxPerMs;
  final Color color;
  final Color separatorColor;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.height / 2;
    final paint = Paint()..color = color;
    final width = math.min(size.width, plan.audioEndMs * pxPerMs);
    const step = 3.0;
    final maxGain = math.max(plan.volume, 0.0001);
    for (var x = 0.0; x < width; x += step) {
      final t0 = (x / pxPerMs).round();
      final t1 = ((x + step) / pxPerMs).round();
      final s0 = plan.sourcePositionAt(t0);
      if (s0 == null) continue;
      final s1 = math.min(s0 + (t1 - t0), plan.segmentEndMs);
      final peak = waveform?.peakBetween(s0, math.max(s1, s0 + 1)) ?? 0.3;
      // Envelope relativo ao volume (fades visíveis; volume não achata).
      final env = (plan.gainAt(t0) / maxGain).clamp(0.0, 1.0);
      final h = math.max(1.0, peak * env * (size.height - 4));
      canvas.drawRect(Rect.fromLTWH(x, mid - h / 2, step - 1, h), paint);
    }
    // Separadores entre repetições.
    final sep = Paint()
      ..color = separatorColor
      ..strokeWidth = 1;
    for (var i = 1; i < plan.repetitions; i++) {
      final x = i * plan.segmentLengthMs * pxPerMs;
      if (x >= width) break;
      canvas.drawLine(Offset(x, 2), Offset(x, size.height - 2), sep);
    }
  }

  @override
  bool shouldRepaint(TimelineWaveformPainter old) =>
      old.waveform != waveform ||
      old.pxPerMs != pxPerMs ||
      old.color != color ||
      old.plan.audioEndMs != plan.audioEndMs ||
      old.plan.segmentStartMs != plan.segmentStartMs ||
      old.plan.segmentEndMs != plan.segmentEndMs ||
      old.plan.fadeInMs != plan.fadeInMs ||
      old.plan.fadeOutMs != plan.fadeOutMs ||
      old.plan.fadeOutEndMs != plan.fadeOutEndMs;
}
