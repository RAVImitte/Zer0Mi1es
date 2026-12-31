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
- Setup asks how to draw you: Woman, Man or Just me. It is saved in `profiles.figure`, picks a starting look and clothes, puts what suits you first in every menu, and decides she, he or they.
- Pairing by a 6-character code that lasts 24 hours. The creator has the internal role `bear`, the joiner `bunny`.
- Mood: Calm, Happy, Excited, Tired, Sad, Angry, Devastated. A stored `Overwhelmed` reads as Angry. A mood fades 12 hours after it was set. Sad, Angry and Devastated become `Calm` when both hold hands for two seconds, which can be undone. After a kiss, hug or sorry the app asks whether it helped, and only that person decides.
- Sleep: Good night and Good morning, persistent across restarts.
- Love drops: Kiss, Hug, Sorry, and a Note with an emoji. Notes stay visible for 8 hours.
- Talk requests: text, call or video. Replies: Okay (15 min), In a bit (1 h), Tonight (until 6am), Not now (2 h). The app signals intent; it does not place calls.
- Daily question, daily photo with caption and reaction, daily outfit as top and bottom colours.
- Voice notes up to 15 seconds, readable for 24 hours. The person who got one can star it, and it stays for good.
- One shared drawing that both partners edit live, with a daily idea. Finished pages are kept as pictures in `canvas/<couple>/page_<time>.png`.
- A box with every written note, and the voice notes that are new or starred.
- An online light, live only. There is no "last seen".
- Stickers earned together. A sticker is never lost.
- A small flame on the Question, Photo and Outfit cards counts the days in a row both people did it. Days spent together never break it, and when it ends it simply goes away. See `docs/adr/0014-days-in-a-row.md`.
- On Home, tapping yourself brings out your moods, and swiping down on yourself says good night. Tapping your partner names their mood and clothes on the spot. None of these opens a popup.
- Memories are one pile at the bottom of Us, with the last visit on top. Opening it spreads out everything.
- One pet raised together: a dog, a cat or a tree with five stages. What both people do each day makes it grow, and quiet days slowly shrink it. It never dies, and days spent together cost nothing. See `docs/adr/0013-growing-together.md`.
- The day after a visit, the app asks each person for a favourite photo or a few words and keeps the visit in Memories. They can say they are still together, and it asks again the next day.
- Birthdays, the anniversary and other yearly dates live under Us. Home changes only on the day and the day before.
- When both can talk, from their time zones and the hours they set. It shows where someone asks to talk, on the partner's card, and under Hold hands.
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
4. Nothing nags: a streak is shared and ends without a word, no score between the two of you, no public pressure. The pet is the one thing that can go backwards, and it belongs to both.
5. Two people, always both visible.

## Accessibility & Inclusion

- Body text contrast at least 4.5:1; touch targets at least 48 by 48.
- Reduced motion respected; meaning never carried by colour alone.
- Gender is asked in setup. Accounts from before that count as a woman (bunny) or a man (bear) until they choose, "Just me" means "they", and "Just me" is offered everything. Women and men each get their own hair, hats, extras and clothes on top of a shared set (`looks.dart`). Anything already worn stays in the list. Once saved, the choice cannot be changed in the app. A guess is never saved as an answer.
