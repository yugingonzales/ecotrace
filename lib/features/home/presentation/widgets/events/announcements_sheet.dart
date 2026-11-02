import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../../../core/config/api_config.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../auth/data/auth_client.dart';
import '../../models/alert_data.dart';
import '../shared/expandable_alert_text.dart';

class AnnouncementsSheet extends StatefulWidget {
  const AnnouncementsSheet({super.key});

  @override
  State<AnnouncementsSheet> createState() => _AnnouncementsSheetState();
}

class _AnnouncementsSheetState extends State<AnnouncementsSheet> {
  bool _loading = true;
  bool _failed = false;
  List<AlertData> _announcements = <AlertData>[];
  final Set<String> _starRequests = <String>{};

  @override
  void initState() {
    super.initState();
    _loadAnnouncements();
  }

  Future<void> _loadAnnouncements() async {
    try {
      final token = await AuthSession.token();
      final response = await http
          .get(
            Uri.parse(ApiConfig.alerts),
            headers: token == null ? null : {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) throw Exception('request failed');
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final items = body['items'] as List<dynamic>? ?? const <dynamic>[];
      final announcements = items
          .whereType<Map<String, dynamic>>()
          .map(AlertData.fromApi)
          .where(
            (alert) =>
                alert.label.toUpperCase() == 'ANNOUNCEMENT' ||
                alert.notificationCode == 'platform_announcement',
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _announcements = announcements;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _toggleStar(AlertData announcement) async {
    if (_starRequests.contains(announcement.id)) return;
    final token = await AuthSession.token();
    if (token == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sign in again to star announcements.')),
        );
      }
      return;
    }
    final numericId = announcement.id.replaceFirst('api-', '');
    setState(() => _starRequests.add(announcement.id));
    try {
      final response = await http.post(
        Uri.parse(ApiConfig.alertStar(numericId)),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );
      if (response.statusCode != 200) {
        String? serverMessage;
        try {
          final body = jsonDecode(response.body) as Map<String, dynamic>;
          serverMessage = body['message'] as String?;
        } catch (_) {}
        throw Exception(
          serverMessage ??
              (response.statusCode == 503
                  ? 'Announcement stars are not enabled on the server yet.'
                  : 'Unable to update star (${response.statusCode}).'),
        );
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final updated = AlertData(
        id: announcement.id,
        title: announcement.title,
        time: announcement.time,
        label: announcement.label,
        color: announcement.color,
        textColor: announcement.textColor,
        body: announcement.body,
        filter: announcement.filter,
        eventName: announcement.eventName,
        eventId: announcement.eventId,
        notificationCode: announcement.notificationCode,
        metadata: announcement.metadata,
        starCount:
            (data['star_count'] as num?)?.toInt() ?? announcement.starCount,
        starred: data['starred'] as bool? ?? !announcement.starred,
        read: announcement.read,
      );
      if (mounted) {
        setState(
          () => _announcements = _announcements
              .map((item) => item.id == updated.id ? updated : item)
              .toList(),
        );
      }
    } catch (error) {
      if (mounted) {
        final message = error is Exception
            ? error.toString().replaceFirst('Exception: ', '')
            : 'Unable to update star.';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _starRequests.remove(announcement.id));
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .86,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD5DFD8),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: EcoTraceColors.lemon,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.campaign_rounded,
                    color: EcoTraceColors.forest,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ANNOUNCEMENTS',
                        style: TextStyle(
                          color: EcoTraceColors.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Latest updates',
                        style: TextStyle(
                          color: EcoTraceColors.forestDeep,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (_failed)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('Unable to load announcements.')),
              )
            else if (_announcements.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('No announcements yet.')),
              )
            else
              ..._announcements.map(
                (announcement) => _AnnouncementCard(
                  announcement: announcement,
                  onStar: () => _toggleStar(announcement),
                  starInProgress: _starRequests.contains(announcement.id),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({
    required this.announcement,
    required this.onStar,
    required this.starInProgress,
  });

  final AlertData announcement;
  final VoidCallback onStar;
  final bool starInProgress;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
    decoration: BoxDecoration(
      color: const Color(0xFFF7FCF9),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: EcoTraceColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(
                Icons.campaign_outlined,
                color: EcoTraceColors.forest,
                size: 18,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                announcement.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: EcoTraceColors.forestDeep,
                  fontSize: 15,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  announcement.time,
                  style: const TextStyle(
                    color: EcoTraceColors.muted,
                    fontSize: 11,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${announcement.starCount}',
                      style: const TextStyle(
                        color: EcoTraceColors.muted,
                        fontSize: 12,
                      ),
                    ),
                    IconButton(
                      onPressed: starInProgress ? null : onStar,
                      icon: starInProgress
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              announcement.starred
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              color: announcement.starred
                                  ? Colors.amber
                                  : EcoTraceColors.muted,
                              size: 20,
                            ),
                      tooltip: announcement.starred
                          ? 'Remove star'
                          : 'Star announcement',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        if (announcement.body.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          ExpandableAlertText(
            announcement.body,
            style: const TextStyle(
              color: EcoTraceColors.muted,
              fontSize: 13,
              height: 1.35,
            ),
          ),
        ],
      ],
    ),
  );
}
