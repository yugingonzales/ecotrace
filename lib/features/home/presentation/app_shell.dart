import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/data/auth_client.dart';
import 'data/event_client.dart';
import 'data/notification_store.dart';
import 'models/local_event.dart';
import 'models/alert_data.dart';
import 'screens/alerts/alert_details_screen.dart';
import 'screens/alerts/alerts_screen.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'screens/events/events_screen.dart';
import 'screens/verification/verification_status_screen.dart';
import 'screens/map/map_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'widgets/events/announcements_sheet.dart';
import 'widgets/events/participation_receipt.dart';
import 'widgets/navigation/bottom_navigation.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.user});

  final User? user;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _index = 0;
  bool _joinedRefreshInProgress = false;
  Future<void>? _activeJoinedRefresh;
  Set<String> _joinedEventIds = <String>{};
  List<LocalEvent> _joinedEvents = <LocalEvent>[];
  int _unreadNotificationCount = 0;
  String? _focusEventId;
  String? _openManageActivityEventId;
  String? _openParticipationReceiptForEventId;
  bool _notificationRefreshInProgress = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadJoinedEvents();
    _refreshUnreadNotificationCount();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshJoinedEvents();
      _refreshUnreadNotificationCount();
    }
  }

  Future<void> _refreshJoinedEvents() async {
    final activeRefresh = _activeJoinedRefresh;
    if (activeRefresh != null) {
      await activeRefresh;
      return;
    }

    final refresh = _performJoinedRefresh();
    _activeJoinedRefresh = refresh;
    try {
      await refresh;
    } finally {
      if (identical(_activeJoinedRefresh, refresh)) {
        _activeJoinedRefresh = null;
      }
    }
  }

  Future<void> _performJoinedRefresh() async {
    if (_joinedRefreshInProgress) return;
    _joinedRefreshInProgress = true;
    try {
      await _loadJoinedEvents();
    } finally {
      _joinedRefreshInProgress = false;
    }
  }

  Future<void> _loadJoinedEvents() async {
    try {
      final events = await EventClient.joined();
      if (!mounted) return;
      setState(() {
        _joinedEvents = events;
        _joinedEventIds = events.map((event) => event.id).toSet();
      });
    } catch (_) {}
  }

  void _setJoinedEventIds(Set<String> ids) {
    setState(() {
      _joinedEventIds = ids;
      _joinedEvents = _joinedEvents
          .where((event) => ids.contains(event.id))
          .toList();
    });
  }

  Future<void> _refreshUnreadNotificationCount() async {
    if (_notificationRefreshInProgress) return;
    _notificationRefreshInProgress = true;
    try {
      final session = await AuthSession.restore();
      if (session == null) return;
      final token = await AuthSession.token();
      final response = await http
          .get(
            Uri.parse(ApiConfig.alerts),
            headers: token == null ? null : {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final remote = (body['items'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map((item) => AlertData.fromApi(item));
      final local = (await NotificationStore.read(session.user.id))
          .map(AlertData.fromLocal);
      final readIds = await NotificationStore.readIds(session.user.id);
      final seen = <String>{};
      final count = [...local, ...remote]
          .where((alert) => seen.add(alert.id))
          .where((alert) => !alert.read && !readIds.contains(alert.id))
          .length;
      if (mounted) setState(() => _unreadNotificationCount = count);
    } catch (_) {
      // The existing badge remains visible when a transient refresh fails.
    } finally {
      _notificationRefreshInProgress = false;
    }
  }

  void _selectTab(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    _refreshUnreadNotificationCount();
    if (index == 0 || index == 4) _refreshJoinedEvents();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _showAlertUnavailable(String eventId) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('This event is no longer available.')),
      );
  }

  Future<void> _openAnnouncements() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EcoTraceColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const AnnouncementsSheet(),
    );
  }

  Future<void> _handleAlertAction(AlertData alert) async {
    final isParticipationConfirmed =
        alert.notificationCode == 'participation_confirmed' ||
        alert.title.trim().toLowerCase() == 'participation confirmed';

    if (isParticipationConfirmed) {
      await _openParticipationReceiptFromAlert(alert);
      return;
    }

    final isClosingSoon =
        alert.notificationCode == 'event_closing' ||
        alert.title.toLowerCase().contains('closing soon');
    if (isClosingSoon) {
      _focusEventFromAlert(alert);
      return;
    }

    switch (alert.notificationCode) {
      case 'platform_announcement':
        _openAnnouncements();
        return;
      case 'event_live':
        // Event just started - direct user to manage activity interface
        final eventId = alert.eventId;
        if (eventId == null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AlertDetailsScreen(alert: alert),
            ),
          );
          return;
        }
        setState(() {
          _openManageActivityEventId = eventId;
          _focusEventId = null;
          _index = 0;
        });
        // Clear after next frame to ensure EventsScreen receives it once
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() => _openManageActivityEventId = null);
          }
        });
        return;
      case 'participation_confirmed':
        // Keep the Alerts tab visible while refreshing and showing the same
        // floating receipt used after joining from the Events tab.
        await _openParticipationReceiptFromAlert(alert);
        return;
      case 'event_conclusion':
      case 'event_closing':
      case 'upcoming_event':
      case 'event_extended':
      case 'event_update':
        // Other event notifications show details sheet
        final eventId = alert.eventId;
        if (eventId == null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AlertDetailsScreen(alert: alert),
            ),
          );
          return;
        }
        setState(() {
          _focusEventId = eventId;
          _openManageActivityEventId = null;
          _index = 0;
        });
        // Clear after next frame to ensure EventsScreen receives it once
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() => _focusEventId = null);
          }
        });
        return;
      case 'verification_update':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const VerificationStatusScreen(),
          ),
        );
        return;
      default:
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => AlertDetailsScreen(alert: alert),
          ),
        );
    }
  }

  void _focusEventFromAlert(AlertData alert) {
    final eventId = alert.eventId;
    if (eventId == null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AlertDetailsScreen(alert: alert),
        ),
      );
      return;
    }

    setState(() {
      _focusEventId = eventId;
      _openManageActivityEventId = null;
      _index = 0;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _focusEventId = null);
    });
  }

  Future<void> _openParticipationReceiptFromAlert(AlertData alert) async {
    await _refreshJoinedEvents();
    if (!mounted) return;

    final eventId = alert.eventId;
    final event = eventId == null
        ? _findJoinedEventFromAlert(alert)
        : _joinedEvents.where((item) => item.id == eventId).firstOrNull;
    if (event == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This participation record is unavailable.'),
        ),
      );
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showParticipationReceipt(context, event);
    });
  }

  LocalEvent? _findJoinedEventFromAlert(AlertData alert) {
    final body = alert.body.toLowerCase();
    final eventName = alert.eventName?.trim().toLowerCase();
    return _joinedEvents.where((event) {
      final title = event.title.toLowerCase();
      return (eventName != null &&
              eventName.isNotEmpty &&
              title == eventName) ||
          (body.contains('you joined') && body.contains(title));
    }).firstOrNull;
  }

  void _leaveFromDashboard(LocalEvent event) {
    final next = {..._joinedEventIds}..remove(event.id);
    _setJoinedEventIds(next);
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      EventsScreen(
        active: _index == 0,
        joinedEventIds: _joinedEventIds,
        onJoinedEventsChanged: _setJoinedEventIds,
        onEventUnavailable: _showAlertUnavailable,
        focusEventId: _focusEventId,
        openManageActivityForEventId: _openManageActivityEventId,
        openParticipationReceiptForEventId: _openParticipationReceiptForEventId,
      ),
      _LazyTab(active: _index == 1, builder: (context) => const MapScreen()),
      AlertsScreen(
        isOpen: _index == 2,
        onUnreadCountChanged: (count) {
          if (mounted) setState(() => _unreadNotificationCount = count);
        },
        onAction: _handleAlertAction,
      ),
      ProfileScreen(user: widget.user),
      DashboardScreen(
        events: _joinedEvents,
        joinedEventIds: _joinedEventIds,
        onLeave: _leaveFromDashboard,
        onMap: () => setState(() => _index = 1),
      ),
    ];
    final dashboardSelected = _index == 4;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dashboardSelected
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: dashboardSelected
            ? Brightness.dark
            : Brightness.light,
        systemNavigationBarColor: EcoTraceColors.canvas,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: EcoTraceColors.canvas,
        body: IndexedStack(index: _index, children: pages),
        bottomNavigationBar: BottomNavigation(
          selectedIndex: _index,
          onSelected: _selectTab,
          onProgress: () => _selectTab(4),
          unreadCount: _unreadNotificationCount,
        ),
      ),
    );
  }
}

/// Builds its child only while `active`, then keeps it alive forever after.
///
class _LazyTab extends StatefulWidget {
  const _LazyTab({required this.active, required this.builder});

  final bool active;
  final WidgetBuilder builder;

  @override
  State<_LazyTab> createState() => _LazyTabState();
}

class _LazyTabState extends State<_LazyTab> {
  Widget? _cached;

  @override
  Widget build(BuildContext context) {
    final cached = _cached;
    if (cached != null) return cached;
    if (!widget.active) return const SizedBox.shrink();
    return _cached = widget.builder(context);
  }
}
