import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../models/alert_data.dart';

/// Actionable fallback for alerts whose code has no more specific destination.
class AlertDetailsScreen extends StatelessWidget {
  const AlertDetailsScreen({required this.alert, super.key});

  final AlertData alert;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: EcoTraceColors.canvas,
    appBar: AppBar(
      title: const Text('Alert details'),
      backgroundColor: EcoTraceColors.canvas,
      foregroundColor: EcoTraceColors.forestDeep,
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          alert.title,
          style: const TextStyle(
            color: EcoTraceColors.forestDeep,
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        Text(alert.time, style: const TextStyle(color: EcoTraceColors.muted)),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: EcoTraceColors.border),
          ),
          child: Text(
            alert.body.trim().isEmpty
                ? 'No additional details are available.'
                : alert.body,
            style: const TextStyle(color: EcoTraceColors.muted, height: 1.5),
          ),
        ),
      ],
    ),
  );
}
