---
status: Accepted
---

# ADR-0015 The server decides what a notification says

## Context

The push function trusted whatever it was sent. Anyone who knew its address could ring any couple's phones with words of their own, without signing in. It also wrote private notes into its logs, kept one phone per account, and rang again for every edit and every kiss.

## Decision

- The app says only which table it just wrote to, and the type. `claim_push` in the database finds the signed-in person's partner, looks up what really happened, and marks it as announced. Each thing is announced once.
- The function needs a signed-in user. The wording lives in `push-notification/message.ts`. Logs hold no names, words or device tokens.
- Every phone and tablet has a row in `push_devices`. Signing out removes it, and so does Google saying the app is gone. `profiles.fcm_token` stays for older versions of the app.
- Android channels let people switch off one kind at a time: `love`, `messages`, `talk`, `daily`, `days` and `quiet`.
- Good night and photo reactions never make a sound. Good morning and outfits send nothing, because Home and the widget show them. Nothing makes a sound that arrives while the receiver sleeps, or outside hours they set themselves. Only an answer to their own talk request may ring then.
- The first kiss rings. More within 30 minutes only change the number on the same notification.
- While Home is on screen it shows things itself, so nothing is put on top of it except what it does not show: reminders, photo reactions and used promises.
- Some things come with the clock, not with a tap: the day before a visit and the evening after, birthdays and anniversaries, one evening reminder when only your card is missing, and a partner who has felt sad, angry or devastated for five minutes. `due_reminders` lists them. Every ten minutes `send_due_reminders` looks, and calls `push-reminders` only when something is due. Apart from a hard mood, they wait until the receiver is up, between 9:00 and 21:30 where they are.
- `push-reminders` has no signed-in user. It accepts only a secret that migration 36 makes inside the database vault. The secret can ask for what is due and nothing else.

## Consequences

- Migrations 35 and 36 go live before the functions, and the functions before the app.
- A reminder that Google refuses twice is not sent again. Home shows the same thing anyway.
- A new kind of notification needs a branch in `claim_push` or `due_reminders`, and one in `message.ts`. A test keeps channels and destinations the same on both sides.
- Streaks still never notify (ADR-0014). Neither do a hungry pet, a new daily question or a partner coming online.
