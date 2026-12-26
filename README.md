# DoseMate — Medicine Reminder & Adherence App

DoseMate is a cross-platform Flutter medicine reminder, dose tracking, stock management, and AI-assisted drug-information app backed by Supabase and Google Gemini.

> **Medical Safety:** AI features provide general information only and never make medical decisions, change prescribed doses, or save medicines/doses without explicit user confirmation. Reminders, dose logging, and stock tracking work offline without AI.

---

## Features

- **Accounts & Security:** Email/password sign-up, login, email confirmation resend, password recovery deep link (`medicinereminder://reset-password`), Row Level Security (RLS), and private storage buckets with short-lived signed URLs.
- **Medicines & Schedules:** Active / Upcoming / Completed / Archived courses, daily / weekly / interval schedules (`sync_reminders`), duplicate-time prevention, optional medicine photos, and safe archive vs. permanent delete.
- **Reliable Local Reminders & Offline Queue:**
  - Pure-Dart `DoseCalculator` with UTC calendar-date arithmetic (DST-safe).
  - `ReminderScheduler` (14-day window, 60 iOS / 400 Android cap, 30-min follow-up, refill reminder, snooze preservation).
  - Notification actions (**Taken**, **Skip**, **Snooze 10 min**) handled in a background isolate with per-dose `SharedPreferencesAsync` keys and automatic sync via `DoseSyncService`.
- **Smart Management:** Prescriptions with pinch-to-zoom & side-by-side medicine entry, stock & expiry tracking with one-time alerts, month/week Calendar, and 7-day / 30-day Reports & Charts (`fl_chart`).
- **AI Assistant (via Supabase Edge Functions):**
  - Explicit first-use consent gate & daily quota (`40` requests/day).
  - **Medicine Assistant:** openFDA label lookup + Gemini plain-language answers, immediate emergency guidance without waiting for AI, and refusal of personal dosing questions.
  - **Prescription Scanner & Package Reader:** Structured extraction with unclear-field flagging; refuses loose pills.
  - **Interaction Checker:** RxNav ingredient normalization + openFDA `drug_interactions` label search + Gemini summary.
  - **Schedule Assistant:** Code-enforced dose-count preservation.
  - **Weekly Summary & Voice Commands:** On-device `speech_to_text` + fixed intent classification with mandatory confirmation before marking taken.

---

## Architecture

```mermaid
flowchart LR
  UI["Presentation (Screens & Widgets)"] --> Prov["Providers (ChangeNotifier)"]
  Prov --> Repo["Repositories (Auth, Profile, Medicine, Reminder, Dose, Stock, Prescription, Chat)"]
  Repo --> Svc["Services (DoseCalculator, ReminderScheduler, DoseSyncService, LocalCacheService, StorageService, AiService)"]
  Svc --> Local["Device OS (Local Notifications, SharedPreferencesAsync, Speech-to-Text)"]
  Svc --> Supa["Supabase (Auth, Postgres + RLS + RPCs, Private Storage, Edge Functions)"]
  Supa --> Ext["External APIs (Gemini API, openFDA Drug Labels, RxNav Ingredients)"]
```

---

## Database Schema

```mermaid
erDiagram
  AUTH_USERS ||--|| PROFILES : has
  AUTH_USERS ||--o{ PRESCRIPTIONS : owns
  AUTH_USERS ||--o{ MEDICINES : owns
  AUTH_USERS ||--o{ AI_CONVERSATIONS : owns
  AUTH_USERS ||--o{ AI_USAGE : tracks
  PRESCRIPTIONS ||--o{ MEDICINES : links
  MEDICINES ||--o{ REMINDERS : schedules
  MEDICINES ||--o| MEDICINE_STOCK : tracks
  REMINDERS ||--o{ DOSE_LOGS : logs

  PROFILES {
    uuid id PK
    text name
    date date_of_birth
    text avatar_path
  }
  PRESCRIPTIONS {
    uuid id PK
    uuid user_id FK
    text image_path
    date prescription_date
    text doctor_name
  }
  MEDICINES {
    uuid id PK
    uuid user_id FK
    uuid prescription_id FK
    text name
    text generic_name
    text dosage
    text type
    date start_date
    date end_date
    boolean is_archived
  }
  REMINDERS {
    uuid id PK
    uuid medicine_id FK
    time reminder_time
    text frequency
    smallint[] days_of_week
    smallint interval_days
    numeric dose_quantity
    timestamptz valid_from
    timestamptz valid_to
  }
  DOSE_LOGS {
    uuid id PK
    uuid reminder_id FK
    date scheduled_date
    timestamptz scheduled_at
    text status
    timestamptz taken_at
    numeric stock_deducted
  }
  MEDICINE_STOCK {
    uuid medicine_id PK
    numeric quantity
    numeric min_quantity
    date expiry_date
  }
```

---

## Setup Instructions

### 1. Supabase Project
1. Create a Supabase project and run [`supabase/migrations/20260101000000_init.sql`](supabase/migrations/20260101000000_init.sql) in **SQL Editor**.
2. Under **Authentication → URL Configuration → Redirect URLs**, add:
   `medicinereminder://reset-password`

### 2. Local App Configuration
1. Copy `env.example.json` to `env.json` (gitignored):
   ```powershell
   Copy-Item env.example.json env.json
   ```
2. Fill in `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` from **Project Settings → API Keys**.

### 3. Deploy AI Edge Functions
```powershell
npx supabase login
npx supabase link --project-ref YOUR_PROJECT_REF
npx supabase secrets set GEMINI_API_KEY="YOUR_GEMINI_API_KEY" GEMINI_MODEL="gemini-3.8-flash"
npx supabase functions deploy ai-assistant
npx supabase functions deploy scan-prescription
npx supabase functions deploy weekly-summary
npx supabase functions deploy check-interactions
npx supabase functions deploy suggest-schedule
npx supabase functions deploy voice-command
npx supabase functions deploy recognize-medicine
```

### 4. Run & Test
```powershell
flutter pub get
flutter run --dart-define-from-file=env.json
flutter test
```

---

## Known Limitations

- **OEM Battery Optimization:** Android devices from Xiaomi, Oppo, Vivo, and Samsung may delay background alarms unless battery optimization is set to Unrestricted (see **Profile → Notification help**).
- **Exact Alarms:** Android 14+ requires explicit exact-alarm permission; if denied, DoseMate falls back to inexact alarms and displays a warning banner.
- **Drug Label Coverage:** openFDA primarily covers US-marketed drugs; non-US brand names may not match unless the generic name is provided. Interaction checking searches openFDA label text only and is not a complete clinical interaction database.
- **iOS Notification Cap:** iOS keeps at most 64 pending local notifications; DoseMate caps scheduled items at 60 (earliest first) and reserves a reminder to reopen the app.
- **Offline Editing:** Confirming doses works offline and syncs automatically; adding or editing medicines requires an internet connection.
