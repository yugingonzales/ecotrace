import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';

/// Keeps alert cards compact until the user asks to read the complete body.
class ExpandableAlertText extends StatefulWidget {
  const ExpandableAlertText(
    this.text, {
    required this.style,
    this.collapsedLines = 2,
    super.key,
  });

  final String text;
  final TextStyle style;
  final int collapsedLines;

  @override
  State<ExpandableAlertText> createState() => _ExpandableAlertTextState();
}

class _ExpandableAlertTextState extends State<ExpandableAlertText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    if (_expanded) {
      return RichText(
        text: TextSpan(
          style: widget.style,
          children: [
            TextSpan(text: widget.text),
            _toggleSpan(' ...less'),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final fullPainter = _painter(widget.text, constraints.maxWidth);
        if (!fullPainter.didExceedMaxLines) {
          return Text(widget.text, style: widget.style);
        }

        final suffix = ' ...more';
        var low = 0;
        var high = widget.text.length;
        var best = 0;
        while (low <= high) {
          final middle = (low + high) ~/ 2;
          final candidate =
              '${widget.text.substring(0, middle).trimRight()}$suffix';
          if (_painter(candidate, constraints.maxWidth).didExceedMaxLines) {
            high = middle - 1;
          } else {
            best = middle;
            low = middle + 1;
          }
        }

        final visible = widget.text.substring(0, best).trimRight();
        return RichText(
          maxLines: widget.collapsedLines,
          overflow: TextOverflow.clip,
          text: TextSpan(
            style: widget.style,
            children: [
              TextSpan(text: visible),
              _toggleSpan(suffix),
            ],
          ),
        );
      },
    );
  }

  TextPainter _painter(String value, double maxWidth) => TextPainter(
    text: TextSpan(text: value, style: widget.style),
    maxLines: widget.collapsedLines,
    textDirection: Directionality.of(context),
  )..layout(maxWidth: maxWidth);

  TextSpan _toggleSpan(String label) => TextSpan(
    text: label,
    style: widget.style.copyWith(
      color: EcoTraceColors.forest,
      fontWeight: FontWeight.w800,
    ),
    recognizer: TapGestureRecognizer()
      ..onTap = () => setState(() => _expanded = !_expanded),
  );
}
