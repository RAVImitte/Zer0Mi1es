---
status: Accepted
---

# ADR-0012 The Android widget can send a kiss or a hug

Replaces the "snapshot only" part of [ADR-0008](0008-android-widget-no-talk.md). Its privacy rule stays.

## Context

The old widget showed the partner and opened the app. It went stale as soon as the app closed, and it kept showing the partner after signing out. We wanted it to be useful by itself without showing anything private.

## Decision

**What it may show.** Both people, their moods, sleep and clothes, both local times, the days until the next visit, and whether today's question and photo are your turn, waiting or ready to open.

**What it must never show.** Anything received: kisses, hugs, sorries, notes, answers, photos, voice messages, promises, or requests to talk. Anyone who picks up the phone can read a home screen.

**Sending is allowed.** Kiss and Hug send without opening the app, because the person holding the phone chose to. Sorry, notes and talk need the app.

**We run our own background code.** `WidgetActionReceiver` starts `WidgetWorker`, which runs the Dart function `widgetMain` in a small engine. We don't use the receiver in the `home_widget` plugin, for two reasons:

- It must be exported, so any other app could send a kiss.
- It finds our code through a saved number that goes stale after an app update.

**One sign-in at a time.** If the app is alive, the widget asks it to do the job through `IsolateNameServer`. Two copies of one sign-in would each renew it, and the server would then sign the person out. The app only starts once the widget has confirmed that it heard back, so one tap cannot send twice.

**Never claim more than we know.** The button says Sent only after the server accepts it. If the answer never comes, it says "Check app" and opens the app instead of sending again.

## Consequences

- The widget looks for news every 30 minutes, and when a notification arrives.
- Clocks, skies, days to go and the end of sleep are worked out in Kotlin, so they stay right offline.
- Signing out or unpairing clears the widget and deletes its pictures.
- There is no iOS widget. It would need its own target, built on a Mac.
