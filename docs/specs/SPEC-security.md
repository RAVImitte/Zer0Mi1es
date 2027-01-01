# SPEC — Security and privacy

**Created:** 2026-09-06  
**Status:** As-built  
**ADRs:** [0002](../adr/0002-couple-private-rls.md)

## Goal

All couple data is readable only by the two paired users. No social graph.

## Background

RLS on `love_drops`, `moods`, `connection_signals`, `daily_*`, `voice_drops`, `canvases`, `pairing_tokens`. Storage policies on photo and voice buckets. The push Edge Function accepts only a signed-in caller, and looks up the rest itself ([ADR 0015](../adr/0015-notifications-the-server-decides.md)).

## Requirements

1. **RLS membership**: SELECT on couple tables requires `auth.uid()` in `bear_id` or `bunny_id`.
   - Acceptance: A third signed-in user querying by guessed `couple_id` gets zero rows

2. **Write ownership**: INSERT/UPDATE require `user_id` or `sender_id` = `auth.uid()`.
   - Acceptance: Cannot spoof a partner mood row

3. **Photo lock**: Partner photo row unreadable until the reader has uploaded that date.
   - Acceptance: Policy, not only a blur overlay

4. **Tokens**: Pairing tokens stored hashed; raw 6-char code is ephemeral.
   - Acceptance: DB leak of `token_hash` is not the join code

5. **Secrets**: Supabase URL/anon key via dart-define / `.env`; `.env` gitignored.
   - Acceptance: No service-role key in the Flutter app

6. **Push**: The sender comes from the sign-in, and the receiver and the words from the database. The request holds no private text, and the logs hold no names, words or device tokens.
   - Acceptance: Without a valid user token the function answers 401 and looks nothing up; a title, text or receiver in the request changes nothing

7. **Server-only functions**: `claim_push`, `claim_reminders`, `due_reminders`, `send_due_reminders`, `drop_dead_devices`, `generate_daily_questions` and `tidy_notifications` cannot be called by `anon` or `authenticated`.
   - Acceptance: Calling one through the API is refused

## Boundaries

**In scope:** RLS, hashed tokens, private storage, JWT push, no social sharing.

**Out of scope:** E2E encryption beyond TLS + RLS. Moderation tooling.

## Acceptance Criteria

- [ ] Third account cannot join a full couple
- [ ] Third account cannot SELECT the couple’s moods/photos
- [ ] Flutter binary does not embed a service role key
