# CalendarCraft

## App Title

**CalendarCraft — Calm Calendar & Planner**

## Domain

Calendar and personal productivity management.

CalendarCraft is designed for students, professionals, families, and anyone who wants to organize work, personal, health, social, focus, and connected-calendar events in one offline-first workspace.

## Description

CalendarCraft is a modern cross-platform calendar and planning application built with Flutter. It provides month, week, day, agenda, and calendar-management views; local account sign-up/sign-in; event creation, editing, deletion, recurrence, reminders, and conflict prevention; calendar visibility controls; connected-calendar sample accounts; meeting-slot suggestions; focus-time blocking; and light/dark themes.

The application stores calendar data and preferences locally on the device, so the core calendar workflow remains available without a cloud account or internet connection.

## Outcome

The expected outcome is a complete calendar workspace where an end user can:

- Create a local account and sign in.
- View calendars in month, week, day, agenda, and dashboard layouts.
- Create, edit, delete, repeat, and remind themselves about events.
- Prevent double booking when creating or changing timed events.
- Control which local or connected calendars are visible.
- Find available meeting slots and choose a suggested time.
- Add automatic focus blocks.
- Use the app on mobile, tablet, desktop, and web layouts.
- Switch between light and dark themes.
- Copy a custom event booking link.

## Learning

This project demonstrates:

- Flutter and Dart cross-platform application development.
- Material 3 responsive UI design for mobile, tablet, desktop, and web.
- Provider-based state management and controller-driven application behavior.
- Offline-first local persistence with `shared_preferences`.
- Local authentication with password hashing/salts and account storage.
- Calendar data modeling, recurrence expansion, conflict detection, and meeting-slot calculation.
- Responsive navigation, dialogs, bottom sheets, mobile navigation, and adaptive layouts.
- Android local notification scheduling, permissions, channels, boot receivers, and exact/inexact alarm fallback.
- In-app reminder monitoring for Web and other platforms.
- Theme persistence, light/dark mode, and semantic color systems.
- Build and release workflows for Web and Android APK.

## Technology Used

| Area | Technology |
|---|---|
| Framework | Flutter |
| Language | Dart |
| UI | Material 3, `material_ui`, custom responsive widgets |
| State management | Provider / `ChangeNotifier` |
| Local persistence | `shared_preferences` |
| Authentication | Local account storage, `crypto` hashing/salts |
| Date/time | `intl`, Dart `DateTime`, timezone package |
| Notifications | `flutter_local_notifications`, `flutter_timezone`, `timezone` |
| Calendar logic | Custom event recurrence, occurrence expansion, conflict detection, and meeting-slot utilities |
| Platforms | Android, Web; responsive desktop/tablet layouts |
| Build tools | Flutter SDK, Dart SDK, Gradle, Android SDK 37 |

## End-User Parameters

The application accepts the following end-user inputs and preferences:

| Parameter | Examples / Purpose |
|---|---|
| Account | Name, email, password, remember-me choice |
| Event title | Required event name |
| Event date/time | Start date, start time, end date, end time, all-day option |
| Event calendar | Local calendar/category such as Work, Personal, Health, Social, or Focus |
| Event details | Location, notes/description |
| Recurrence | Does not repeat, daily, weekly, monthly |
| Reminder | None, 10 minutes, 30 minutes, 1 hour, 1 day |
| Calendar visibility | Show/hide local calendars and connected calendars |
| Meeting duration | 15, 30, 45, or 60 minutes |
| Meeting search window | Number of days ahead |
| Working hours | Preferred start and end hour |
| Meeting preferences | Weekdays only, buffer, time of day |
| Focus blocking | Automatic daily focus blocks on selected weekdays |
| Theme | Light, dark, or system theme mode |
| Calendar connection | Provider, account/feed URL, connection name |

## Implementation

### Project Structure

- `lib/main.dart` — application entry point and notification initialization.
- `lib/app.dart` — provider setup, MaterialApp, themes, auth gate.
- `lib/screens/` — auth screen and responsive calendar shell.
- `lib/state/` — `CalendarController`, `AuthController`, and application state.
- `lib/models/` — events, categories, connections, users, meeting slots, and preferences.
- `lib/data/` — local storage and seed data.
- `lib/widgets/` — calendar views, dashboard, sidebar, dialogs, sheets, cards, and controls.
- `lib/utils/` — calendar, recurrence, meeting-slot, and booking-link helpers.
- `lib/services/` — notification service conditional implementations for Android/IO and Web.
- `lib/theme/` — light/dark semantic colors and Material theme.
- `test/` — controller and widget tests.
- `android/` — Android application, manifest, Gradle, signing, and notification configuration.
- `web/` — Web application metadata and bootstrap files.

### Core Implementation

1. **Authentication**
   - Local sign-up/sign-in flow.
   - Password hashing and salt handling.
   - Remember-me behavior and persisted account state.
   - Auth gate switches between login/signup and calendar workspace.

2. **Calendar Workspace**
   - Responsive sidebar/drawer and mobile bottom navigation.
   - Month grid, week timeline, day timeline, agenda, and calendar dashboard.
   - Mobile month/week/day views and adaptive dialogs/sheets.

3. **Event CRUD**
   - Create, edit, delete, and undo event deletion.
   - All-day and timed events.
   - Recurrence values and occurrence expansion.
   - Event categories, location, notes, reminder, and connected-calendar source.

4. **Conflict Prevention**
   - Timed event overlap detection.
   - Back-to-back events remain allowed.
   - Recurring event occurrences are checked.
   - Hidden calendars and muted connected calendars still count as busy time.
   - Existing already-overlapping events can be renamed/shrunk without creating a new conflict.

5. **Calendar Management**
   - Local calendar categories with visibility toggles and event counts.
   - Connected-calendar sample accounts with visibility toggles.
   - Unified calendar bar for showing/hiding connected calendars.
   - Dashboard summary cards and monthly calendar.

6. **Meeting Availability**
   - Find available meeting slots from selected busy calendars.
   - Duration, search window, working hours, weekdays-only, buffer, and time-of-day preferences.
   - Ranked suggested times.
   - Selected slot opens the event editor with date/time prefilled.

7. **Focus-Time Blocking**
   - Automatic focus blocks can be generated on selected weekdays.
   - Focus blocks use the preferred working hours and configured duration.
   - Focus blocks are persisted as local events and protected from accidental duplicate generation.

8. **Notifications**
   - Android scheduled local notifications for event reminders.
   - Notification permission and exact-alarm permission request when a reminder is enabled.
   - Android notification channel, boot receivers, cancellation, restore, and undo rescheduling.
   - In-app reminder banners while the app is open.
   - Web is configured for in-app reminder banners only.

9. **Booking Links**
   - Existing events can copy a custom link:
     `calendarcraft://book/<event-id>`
   - Event Editor and Event Options menu provide the copy action.
   - The current implementation copies the link only; deep-link resolution/opening is not yet implemented.

10. **Themes**
    - Light and dark semantic color systems.
    - Theme toggle and persisted theme mode.
    - Responsive Material 3 components.

### Current Integration Status

- Google Calendar connection UI and sample local connections exist.
- Live Google OAuth and Google Calendar API sync are not configured because OAuth client IDs and Google Cloud consent setup require the owner’s Google account.
- Windows notification platform setup is not present because the project currently has no Windows platform folder.
- Booking links are copy-only; custom-scheme deep-link handling is not implemented.
- Web notifications are in-app reminder banners only; background browser notifications require a service worker.

## Running the Project

```powershell
cd D:\jana\test-3\Common-Template\Source-Code
flutter pub get
flutter run -d chrome --web-port=8080
flutter run
```

## Building Release Files

```powershell
flutter build web --release
flutter build apk --release
```

The release APK is generated at:

`build/app/outputs/flutter-apk/app-release.apk`
