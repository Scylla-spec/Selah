# Selah

Selah is an Android-first Flutter spiritual growth companion built around Scripture, prayer, reflection and intentional partnership.

## Technology

- Flutter and Dart
- Riverpod
- GoRouter
- Supabase / PostgreSQL
- Drift planned for offline storage
- Android-first, iOS-ready architecture

## Run

From the project directory:

```powershell
cd C:\Users\byoitsupport3\Documents\Selah
C:\src\flutter\bin\flutter.bat run --no-pub -d chrome
```

To connect Supabase:

```powershell
.\scripts\Configure-Supabase.ps1
C:\src\flutter\bin\flutter.bat run --no-pub -d chrome `
  --dart-define-from-file=config/dev.json
```

The local `config/dev.json` is ignored by Git. The app only needs the project URL and publishable key. Never use a service-role key or database password in the app.

## Supabase migrations

The V1 schema and RLS policies are in `supabase/migrations/`. Apply migrations in filename order to a development project. The latest migration fixes the initial shared-table policy recursion and invitation weaknesses.

All six V1 migrations are applied to the linked Supabase project; the remote migration history matches the local chain. For future schema work:

1. Use a separate development Supabase project.
2. Authenticate the Supabase CLI with `npx.cmd --yes supabase@latest login`.
3. Run `.\scripts\Apply-Migrations.ps1` with the development project reference.
4. Review and test all policies with two test accounts before applying migrations to production.
5. Configure and test invitation emails if email delivery is required; in-app invitations are recipient-email restricted.
6. Add storage buckets and private media policies before enabling attachments.
7. Confirm the licensed Bible content source.

## Current implementation

The repository includes authentication, Scripture and devotional screens, morning/evening sessions with reflection history, prayer and gratitude journals, testimony capture and prayer linking, partnership invitations, offline caching and reminder preferences.

## V1 implementation status

- M1 foundation: complete
- M2 authentication and onboarding: complete
- M3 Scripture and devotional screens: implemented; licensed content provider is not configured
- M4 morning/evening sessions and reflection history: implemented; end-to-end testing remains
- M5 journals: prayer, testimony and gratitude CRUD, search, sharing, and testimony-to-prayer linking are implemented
- M6 one-to-one partnership: invitation RPCs and RLS deployed; two-account testing remains
- M7 local drafts, private caching and reminder preferences: implemented; prayer changes and session drafts/completions queue offline and retry on connectivity/authentication; end-to-end sync testing remains
- M8 static analysis, focused tests, web build and Android debug build: complete

Before exposing the app to users, configure production Supabase settings, configure a licensed Bible provider, run two-account RLS tests, and validate on an Android device or emulator. The Android debug APK builds successfully; Flutter Doctor still reports missing Android Command-line Tools and cannot verify license status.
