import 'dart:convert';

import 'package:flutter/material.dart';

enum AlertFilter { all, recent }

class AlertData {
  const AlertData({
    required this.id,
    required this.title,
    required this.time,
    required this.label,
    required this.color,
    required this.textColor,
    required this.body,
    required this.filter,
    this.eventName,
    this.eventId,
    this.notificationCode,
    this.metadata = const <String, dynamic>{},
    this.starCount = 0,
    this.starred = false,
    this.read = false,
  });

  final String id;

  final String title;
  final String time;
  final String label;
  final Color color;
  final Color textColor;
  final String body;
  final AlertFilter filter;
  final String? eventName;
  final String? eventId;
  final String? notificationCode;
  final Map<String, dynamic> metadata;
  final int starCount;
  final bool starred;
  final bool read;

  /// Every alert opens an existing destination or the generic alert detail
  /// view. Event alerts use their event context when it is available.
  bool get isActionable => true;

  factory AlertData.fromApi(Map<String, dynamic> json) {
    final type = json['alert_type'] as String? ?? 'info';
    final published =
        DateTime.tryParse(json['published_at'] as String? ?? '') ??
        DateTime.now();
    final colors = switch (type) {
      'success' => (Color(0xFFD7F5E3), Color(0xFF15803D)),
      'warning' => (Color(0xFFFEF3C7), Color(0xFFD97706)),
      'error' => (Color(0xFFFEE2E2), Color(0xFFB91C1C)),
      _ => (Color(0xFFE0F2FE), Color(0xFF0284C7)),
    };
    final rawRead = json['read'];
    final isRead = rawRead is bool
        ? rawRead
        : rawRead is num
        ? rawRead != 0
        : rawRead?.toString().toLowerCase() == 'true';
    return AlertData(
      id: 'api-${json['alert_id']}',
      title: json['alert_title'] as String? ?? 'EcoTrace alert',
      time: _relativeTime(published),
      label: (json['alert_label'] as String? ?? 'INFO').toUpperCase(),
      color: colors.$1,
      textColor: colors.$2,
      body: json['alert_body'] as String? ?? '',
      filter: AlertFilter.recent,
      read: isRead,
      eventName: json['event_title'] as String?,
      eventId: _eventId(json['event_id']),
      notificationCode: json['notification_code'] as String?,
      metadata: _metadata(json['metadata']),
      starCount: _intValue(json['star_count']),
      starred: _boolValue(json['starred']),
    );
  }

  factory AlertData.fromLocal(Map<String, dynamic> json) {
    final published =
        DateTime.tryParse(json['published_at'] as String? ?? '') ??
        DateTime.now();
    final type = json['alert_type'] as String? ?? 'info';
    final colors = switch (type) {
      'success' => (Color(0xFFD7F5E3), Color(0xFF15803D)),
      'warning' => (Color(0xFFFEF3C7), Color(0xFFD97706)),
      'error' => (Color(0xFFFEE2E2), Color(0xFFB91C1C)),
      _ => (Color(0xFFE0F2FE), Color(0xFF0284C7)),
    };
    return AlertData(
      id: json['id'] as String? ?? 'local-${published.toIso8601String()}',
      title: json['title'] as String? ?? 'EcoTrace notification',
      time: _relativeTime(published),
      label: (json['label'] as String? ?? 'INFO').toUpperCase(),
      color: colors.$1,
      textColor: colors.$2,
      body: json['body'] as String? ?? '',
      filter: AlertFilter.recent,
      read: json['read'] as bool? ?? false,
      eventName: json['eventName'] as String?,
      eventId: _eventId(json['eventId']),
      notificationCode: json['notification_code'] as String?,
      metadata: _metadata(json['metadata']),
    );
  }

  static String? _eventId(dynamic value) {
    if (value == null) return null;
    final text = value.toString();
    return text.startsWith('api-') ? text : 'api-$text';
  }

  static int _intValue(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? 0;

  static bool _boolValue(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    return '$value'.toLowerCase() == 'true';
  }

  static Map<String, dynamic> _metadata(dynamic value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is String) {
      final decoded = jsonDecode(value);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    }
    return const <String, dynamic>{};
  }

  static String _relativeTime(DateTime value) {
    final difference = DateTime.now().difference(value);
    if (difference.inMinutes < 60) return '${difference.inMinutes} min ago';
    if (difference.inHours < 24) return '${difference.inHours} hr ago';
    if (difference.inDays < 7) return '${difference.inDays} days ago';
    return '${value.month}/${value.day}/${value.year}';
  }
}
