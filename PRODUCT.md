# Product

<!-- impeccable:product-schema 1 -->

<!-- Drawn from docs/prd, docs/adr and docs/specs on 2026-12-30. The owner asked for a from-scratch rethink that keeps the core idea and core features, and delegated the rest. Items marked (inferred) were not confirmed by the owner. -->

## Platform

adaptive

## Users

Two people in a long-distance relationship. They live in different places, often in different time zones, and open the app many times a day for a few seconds, plus one longer visit for the day's rituals. Each has their own phone. (Usage rhythm is inferred.)

## Product Purpose

A private place for exactly two people that keeps them present in each other's day. Success means each partner can tell how the other is right now, and both take part in the day's small exchange.

## Positioning

Two people only. There is no feed, friends list or audience. Daily exchanges are give-to-get: you see your partner's answer or photo only after you share your own, and the database enforces it.

## Operating Context

- Partners are frequently awake at different hours. One person's evening can be the other's morning.
- Much of the use is one-handed, brief, and in low light. (inferred)
- Notifications bring people in; an Android home-screen widget shows the partner at a glance.

## Capabilities and Constraints

- Email and password accounts, a display name, and automatic time zone sync.
- Pairing by a 6-character code that lasts 24 hours. The creator has the internal role `bear`, the joiner `bunny`.
- Mood: Happy, Excited, Tired, Sad, Angry, Devastated. A stored `Overwhelmed` reads as Angry.
- Sleep: Good night and Good morning, persistent across restarts.
- Love drops: Kiss, Hug, Sorry, and a Note with an emoji. Notes stay visible for 8 hours.
- Talk requests: text, call or video. Replies: Okay (15 min), In a bit (1 h), Tonight (until 6am), Not now (2 h). The app signals intent; it does not place calls.
- Daily question, daily photo with caption and reaction, daily outfit as top and bottom colours.
- Voice notes up to 15 seconds, readable for 24 hours.
- One shared drawing that both partners edit.
- The Android widget shows both people, their moods, times and clothes, and can send a kiss or a hug. It never shows anything received, such as kisses, notes or talk requests.
- Flutter, Riverpod, GoRouter and Supabase. The redesign keeps the backend contract unchanged.
- Unpaired people can still reach Home.

## Brand Commitments

- Name: Zero Miles.
- The app is private and is never framed as a social network.

## Evidence on Hand

No testimonials, user numbers or press exist. Do not invent them.

## Product Principles

1. Presence first: how my partner is comes before anything I can do.
2. Give to get: sharing opens what the other person shared.
3. Small gestures count: affection takes one or two taps.
4. Nothing nags: no streak guilt, scores or public pressure. (inferred)
5. Two people, always both visible.

## Accessibility & Inclusion

- Body text contrast at least 4.5:1; touch targets at least 48 by 48.
- Reduced motion respected; meaning never carried by colour alone.
- No assumptions about either partner's gender.
