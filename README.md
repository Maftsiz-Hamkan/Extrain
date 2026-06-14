# ExTrain

A native iOS app for strength training, workout logging, custom routines, progress tracking, body measurements, and daily nutrition. Built with SwiftUI, the Observation framework, Supabase (Auth + Postgres + RLS) and HealthKit.

## Tech stack

- **SwiftUI** + **Swift**, iOS 18+ deployment target
- **@Observable** (Observation framework) for state — no Combine `ObservableObject`
- **Supabase** (`supabase-swift` via SPM) for Auth, Postgres and Row Level Security
- **HealthKit** for body weight / steps / energy
- No external UI libraries — pure SwiftUI components, dark theme only

## Project structure

```
Extrain/
  App/         AppState (root @Observable state) + workout flow helpers
  Config/      SupabaseConfig (reads keys from Info.plist)
  Models/      Codable domain models + enums (snake_case CodingKeys)
  Services/    SupabaseService (reads/auth), WorkoutRepository (mutations), HealthKitManager
  Theme/       ExTrainTheme + .exTrainCard() / .exTrainScreen() modifiers
  Helpers/     UnitsFormatter, WorkoutStats, Haptics, DemoData
  Components/   Shared UI (StatCard, ScreenHeader, EmptyState, PrimaryButton, …)
  Views/       Auth, Root, Main, Home, Nutrition, Workout, Routines, Exercises, Progress, Profile
Info.plist             (kept outside the synchronized source folder on purpose)
Secrets.xcconfig       (gitignored — your Supabase keys)
Secrets.example.xcconfig
Extrain.entitlements   (HealthKit)
supabase/
  schema.sql           (idempotent schema + RLS + signup trigger)
  seed_exercises.sql   (~120 system exercises)
```

## Setup

### 1. Supabase

1. Create a project at [supabase.com](https://supabase.com).
2. In the SQL editor, run `supabase/schema.sql` then `supabase/seed_exercises.sql`.
3. Enable the **Google** provider under Authentication → Providers (optional) and add the redirect URL `wass.extrain://auth-callback`.

### 2. Secrets

Copy the template and fill in your project URL + anon key:

```bash
cp Secrets.example.xcconfig Secrets.xcconfig
```

> ⚠️ xcconfig treats `//` as a comment. Escape the URL as
> `https:/$()/your-project.supabase.co`.

Never commit the service-role key — only the anon key is used here.

### 3. Build

Open `Extrain.xcodeproj` in Xcode 16+. The Supabase Swift package resolves automatically via SPM. Build & run.

### Demo mode

If Supabase isn't configured, the app shows a **Continue without Supabase** entry. All reads return empty data and the headline live-workout flow runs against an in-memory store, so you can explore the UI offline.

## Conventions

- All weights are stored in **kilograms**; converted for display via `UnitsFormatter`.
- Reads/auth live in `SupabaseService`; workout mutations live in `WorkoutRepository`.
- PostgREST filters are applied **before** `.order()`.
- Colors and card/screen styling are centralized in `ExTrainTheme` — never hard-coded inline.

## Future (stubbed, not built)

Open Food Facts + barcode scanning, AI meal photo recognition, an Apple Watch app, social/challenges/achievements, data export, and AI workout recommendations.
