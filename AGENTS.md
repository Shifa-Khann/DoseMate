# Project rules: Medicine Reminder App

Flutter + Supabase + Gemini. A university semester project handling health data.
The full specification is in `ANTIGRAVITY_PROMPT.md` in the project root. Reread the relevant section before each phase.

## Working style
- Work in the existing Flutter project. Never run `flutter create`, and never rename the package or application ID.
- Build one phase at a time. Stop at each phase end and wait for me to say "next".
- Write complete files. No `TODO`, no "rest of code here", no fake data, no buttons that do nothing. If a feature belongs to a later phase, leave its entry point out of the UI until then.
- Read a file before editing it. Do not rewrite working code that is unrelated to the task.
- If a step needs me (dashboard setting, API key, physical phone), list it under "You need to do this" with exact clicks or commands.
- Report only what you ran. If a check failed or could not be run, say so.

## Packages
- Add packages with `flutter pub add <name>` so versions match the installed Flutter SDK. Never type version numbers from memory.
- Before using a package, read the README and changelog of the **installed** version in the pub cache. Your remembered API may be outdated, especially for `flutter_local_notifications`, `timezone`, `flutter_timezone` and `supabase_flutter`.
- Do not add packages outside the list in the specification without explaining why first.

## Architecture
- `presentation -> provider -> repository -> service`. Widgets never call Supabase, notifications or AI directly.
- State management is Provider (`ChangeNotifier`) only.
- Models are immutable, with `fromJson`, `toJson` and `copyWith`.
- Repositories convert exceptions into `AppFailure` with a message a normal user understands. Never show a raw exception.
- Keep files under about 300 lines. Split large screens into widgets.
- Check `context.mounted` after every `await` before using `context`. Dispose every controller and subscription.
- Colours, spacing and text styles come from the theme.

## Security
- The app contains only the Supabase URL and publishable key, read from `env.json` with `--dart-define-from-file`. `env.json` is gitignored.
- The Gemini key and any Supabase secret key exist only as Edge Function secrets. Never put them in Dart code, assets, logs or git.
- Never disable or loosen Row Level Security to fix an error. Find the cause.
- Storage buckets stay private. Show images with short-lived signed URLs.
- Do not log medicine names, prescriptions, tokens or AI messages.
- Database changes go in a new file in `supabase/migrations/`. Do not edit the first migration after it has been run.

## Medical safety: these rules cannot be relaxed
- AI output never writes to medicines, reminders or doses directly. The user reviews it on an editable screen and presses Confirm.
- An unreadable field stays empty and is flagged. Never guess a medicine name, strength or frequency.
- AI never changes a prescribed dose, frequency or duration.
- Never identify a loose pill from its appearance.
- Never tell the user that a medicine or a combination is safe. If no interaction data is found, say "No information found. This does not mean the combination is safe. Ask a pharmacist or doctor."
- Interaction results come from the drug label source, with a link. Gemini may only explain that text.
- Reminders, dose logging and stock must work without AI.

## Checks at the end of every phase
1. `dart format .`
2. `flutter analyze` with zero issues
3. `flutter test` with all tests passing
4. `flutter build apk --debug` succeeds

Show the real output summary of each.
