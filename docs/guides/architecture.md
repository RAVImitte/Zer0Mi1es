# How Zero Miles is built

Android and iOS app in Flutter, with Supabase behind it. The look is described in [DESIGN.md](../../DESIGN.md). Decisions and their reasons are in [adr/](../adr/). Older versions are in [releases/](../releases/).

## The app (`appcode/lib`)

- **`app/`**: start-up, the root widget and the heart shown while Home gets ready.
- **`core/`**: what every feature shares: theme, routes, clocks, small text helpers, the Supabase client, and sending notifications.
- **`features/`**: one folder for each part of the app.

| Folder | What it holds |
|---|---|
| `auth`, `couple`, `people` | Signing in, pairing, and who the two people are |
| `home` | The two of them side by side, the cards at the bottom, and what Home remembers between starts |
| `figure`, `outfit` | How each person is drawn, and today's clothes |
| `connection` | Kisses, hugs, notes, moods, talk requests, good night |
| `today`, `daily_question`, `daily_photo`, `streaks`, `matches` | The daily cards, when they unlock, and days in a row |
| `voice_drop`, `box`, `promises`, `canvas` | Voice notes, the box of everything received, promises, the sketchbook |
| `us`, `deck`, `stickers`, `visit`, `meetings`, `dates`, `hours`, `pet` | The Us page and everything on it |
| `together` | The green light and holding hands |
| `home_widget` | The Android home-screen widget and its background work |
| `notifications`, `settings` | What happens when a notification arrives, and settings |

State is Riverpod. Routes are GoRouter, and `router_notifier.dart` sends people to sign in, set up or pair when they still need to.

The daily cards use one shared day for both people, the UTC day (`sharedDay()`), so two time zones always agree on "today".

## The server (`backend/supabase`)

- **Tables:** `profiles`, `couples` and `pairing_tokens`; `love_drops`, `moods`, `connection_signals`, `voice_drops`, `promises` and `canvases`; `question_pool`, `daily_connections`, `daily_answers`, `daily_photos` and `daily_outfits`; `visits`, `meetings`, `meeting_photos`, `special_dates` and `couple_pets`; `push_devices` and `push_log`.
- **Privacy:** row level security on every table. People read and write only their own couple's rows, and a partner's answer or photo stays locked until yours is in. See [SPEC-security](../specs/SPEC-security.md).
- **Live updates:** Supabase Realtime. Locked rows cannot announce themselves, so the two apps tell each other that something was added (`today_signal.dart`).
- **Scheduled jobs (pg_cron):** `generate_daily_questions_job` runs every hour and gives each couple without one today's question. It picks one they were never asked, then one from their oldest quarter. `send_due_reminders_job` looks every ten minutes for visits, special days, missing cards and hard moods. `tidy_notifications_job` runs once a day and removes old notification records.
- **Edge Functions:** the app calls `push-notification`, and the database calls `push-reminders`. Both share the wording and the sending.

The `couples` table and `daily_answers.guess` were first made in the Supabase dashboard. So the migrations alone cannot build an empty database.

## Notifications

See [ADR 0015](../adr/0015-notifications-the-server-decides.md).

1. The app saves something, then calls `PushDispatcher.notify` with the table and type. No text is sent.
2. `push-notification` checks the sign-in and asks `claim_push` what really happened.
3. `message.ts` writes the words and picks the channel, and `fcm.ts` sends it to each of the partner's devices.
4. `PushNotificationService` opens the right place when it is tapped (`notice.dart`).

iOS still needs an Apple push key and the push capability in Xcode before anything arrives there.

## Checking and releasing

```bash
# The app, from appcode/
flutter analyze
flutter test
flutter build apk --release --dart-define-from-file=.env

# The push function, from backend/supabase/functions/push-notification/
npx deno test push_test.ts ../push-reminders/reminders_test.ts

# The server, from the git root. Look at the dry run first.
npx supabase db push --dry-run --workdir backend
npx supabase functions deploy push-notification push-reminders --workdir backend
```
