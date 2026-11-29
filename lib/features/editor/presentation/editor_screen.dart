import 'package:flutter/material.dart';

import '../../../app/theme/sg_theme.dart';
import '../../../app/widgets/sg_panel.dart';
import '../../audio/presentation/audio_section.dart';
import '../../images/presentation/images_section.dart';
import '../../overlays/presentation/overlays_section.dart';
import '../../preview/presentation/preview_area.dart';
import '../../timeline/presentation/timeline_panel.dart';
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
class EditorScreen extends StatelessWidget {
  const EditorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.sg;
    return Column(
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
              const Expanded(child: PreviewArea()),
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
    );
  }
}
