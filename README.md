# EcoTrace

EcoTrace is an Android Flutter application for environmental tree monitoring,
field verification, incident reporting, events, alerts, and audit feedback.
The companion admin web app manages the authoritative operational data and
review workflow.

> ### Documentation
> [`DOCUMENTATION.md`](DOCUMENTATION.md) is the single source of truth for the
> admin web app/backend handoff and the Flutter application.
>
> **Updated 2026-10-16:** Authenticated event participation and joined-event synchronization are implemented across the Flutter app and Node/MariaDB API. Backend connection guides are available in the admin portal at
> `C:\xampp\htdocs\projects\ecotrace_admin\SERVER_STARTUP_AND_FLUTTER_CONNECTION.md`

## Quick facts

| | |
|---|---|
| Mobile platform | Android |
| Mobile stack | Flutter · Material 3 · `flutter_map` · `geolocator` · `http` · `image_picker` · `shared_preferences` |
| Mobile state | REST authentication plus optional JWT/profile session persistence |
| Admin reference | `C:\xampp\htdocs\projects\ecotrace_admin` |
| Database reference | `docs/schema_v2.sql` |
| Backend API | Node.js Express on port 3000 |
| Backend Database | `ecotrace_db` (or `ecotrace_v2_test`) |

## Current gates

```powershell
cd C:\flutter_workspace\ecotrace
flutter pub get
flutter analyze      # clean
flutter test         # targeted tests pass; full suite retains known shell/connectivity pumpAndSettle timeouts
```

## Mobile application

The app launches through splash, restores an opted-in session when available,
and otherwise shows staff login. Login can register/authenticate through the
configured API. “Keep me signed in” is unchecked by default; when selected,
only the JWT and non-sensitive profile fields are stored. Passwords are never
persisted. Sign-out clears the stored session and removes authenticated routes.

The current UI includes events, a 23-tree campus map, routing, field
verification, incident reporting, alerts, profile, connectivity feedback, and
a field-progress dashboard. Authenticated users can join and leave events; the
app loads and caches joined-event state, updates the dashboard/event filters,
and refreshes authenticated alerts after participation. Verification records
and tree-progress aggregation remain outside the current synchronization scope.

## Admin web app and backend

The admin web app is maintained separately at `C:\xampp\htdocs\projects\ecotrace_admin`.
It owns administrative review and the authoritative tree/site inventory. This
Flutter repository contains the integration contract and database reference,
not the admin web app source. Use `docs/phpmyadmin_schema_setup.md` to create a
fresh test database from `docs/schema_v2.sql`; do not import it into a legacy or
production database without a staged migration.

### Admin Portal Features (as of 2026-11-01)

The admin portal now includes 7 fully implemented modules:

1. **Overview** - Dashboard with system stats and attention cards
2. **Events** - Full CRUD with lifecycle automation
3. **Submissions** - Review field verifications with approve/decline workflow
4. **Map** - Interactive campus map with tree markers and boundaries
5. **Analytics** - Charts and metrics visualization
6. **Audit** - Complete activity tracking
7. **Alerts** ⭐ NEW - Push notification management with 7 notification codes

**Notification Integration:**
The admin API persists alerts and exposes them through the authenticated alert feed. It does not currently deliver OS-level push notifications through FCM or another push provider. The supported notification codes are:
- `platform_announcement` - General announcements; tap opens the announcements sheet
- `upcoming_event` - New event published; tap opens the matching event details
- `event_live` - Event started; backend timer creates it and tap opens the matching joined ongoing event's manage-activity/details sheet
- `event_conclusion` - Event ended; backend timer creates it for joined participants and tap opens the matching event details
- `event_extended` - Deadline extended; admin PATCH creates it for joined participants and tap opens the matching event details
- `event_update` - Event details changed; tap opens the matching event details
- `verification_update` - Submission reviewed; tap opens verification status

The backend lifecycle timer runs every 60 seconds while the API process is alive. See `C:\xampp\htdocs\projects\ecotrace_admin\ALERT_MANAGEMENT_PROGRESS.md` for the cross-system contract and remaining routing work.

### Connecting to Backend API

**Backend Setup:**
1. Navigate to: `C:\xampp\htdocs\projects\ecotrace_admin\server`
2. Start server: `npm run dev` (runs on port 3000)
3. Ensure XAMPP MySQL is running

**Flutter Configuration:**
Edit `lib/core/config/api_config.dart`:

```dart
class ApiConfig {
  // For Android Emulator:
  static const String baseUrl = 'http://10.0.2.2:3000/api';
  
  // For Physical Device (replace with your PC's IP):
  // static const String baseUrl = 'http://192.168.1.42:3000/api';
}
```

**Find your PC's IP:**
- Windows: `ipconfig` → Look for IPv4 Address (192.168.x.x)
- Mac/Linux: `ifconfig` → Look for inet address

**Troubleshooting:**
See `C:\xampp\htdocs\projects\ecotrace_admin\SERVER_STARTUP_AND_FLUTTER_CONNECTION.md` for:
- Complete connection setup guide
- Firewall configuration
- Network troubleshooting
- Common error solutions

## Known limitations

The proximity gate is currently disabled for UI testing. The two failing login
widget tests still depend on a real HTTP request and should be converted to
mocked-client tests; they are not evidence of a backend failure. See
`DOCUMENTATION.md` for the complete queue and verification notes.

[`ai_instructions.md`](ai_instructions.md) is binding for repository work. Do
not commit or push changes automatically.

## Admin Portal Integration

**Alert System (verified 2026-11-02):**
The admin API has alert CRUD, event-linked recipient records, and a 60-second in-process lifecycle timer. The Flutter app routes all seven notification codes, including announcements and event extensions. This is feed-based alert delivery, not OS-level push delivery; missing event records are reported gracefully.

See admin portal documentation at `C:\xampp\htdocs\projects\ecotrace_admin\ALERT_MANAGEMENT_PROGRESS.md` for:
- Notification routing logic
- `handleNotificationTap()` implementation example
- Testing scenarios for each notification type

---

**Last Updated:** 2026-11-02