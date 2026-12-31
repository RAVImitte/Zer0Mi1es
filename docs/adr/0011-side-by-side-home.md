---
status: Proposed
---

# ADR-0011 Home shows both people side by side

Merged into `main`.
**Supersedes:** 0004 (couple scene), 0005 (puppets), and the visual parts of 0008

## Decision

Home shows both people standing together, head to toe, each under their own sky.
A white line always divides the two sides, even when both have the same sky.
Moods and clothes are drawn, never written: tapping a person says them in words.
A green light by the partner's name means they have the app open (Realtime
presence, nothing stored).

Below them are six cards held like a hand, overlapping a little, all in sight: Love, Message, Question, Photo,
Outfit and Us. The card under the finger grows, and flicking one up opens it. Holding **Love** or pulling it up splits it into Kiss, Hug,
Sorry and Promise. The first three send the moment you let go; a promise opens
first. **Message** splits into Note, Voice, Draw and Talk, which open first. All
choices are cards of one size. Sliding sideways never sends anything.

Notes, voice notes and missed gestures come up as cards over Home and are swiped
away. Notes and voice notes land in the box, where they can be read and heard
again. Voice notes still expire after 24 hours.

Matching moods or outfits are celebrated once a day each; shared bad days get
closeness instead of confetti. Stickers are counted from saved days and are never
taken away, so missing a day costs nothing.

- Figures are drawn in code from `profiles.figure`. There are no scene images.
- Outfits have a garment type as well as colours. This needs migration
  `33_outfit_shapes.sql`. Without it the app still saves the colours.
- The daily question, photo and outfit use one shared day in **UTC**, matching
  the question cron. Phones in different time zones always agree on "today".
- Promises, the next visit and saved figures need `32_two_way_card.sql`.
- Someone who said good night shows as asleep for 10 hours at most.
- Good night and good morning wait 5 seconds, so they can be undone before the
  partner is notified.

## What we tried first

Home was a double-ended playing card that you turned to reach your own side. In
use, the reason to turn it was not clear, half the actions were hidden, and it
was hard to see what the partner was wearing. Four tiles and two buttons
replaced it for a day, but the sliding cards were missed, so they came back with
six fixed cards instead of eleven that changed. Flipping stayed for the question
only, where it hides the answers until both people have written one. Photos used it
too, but the card back looked like the photo had been replaced by the drawing.
The sliding row then became a fan, because the last cards were out of sight.

## Consequences

- Day boundaries move from local midnight to midnight UTC.
- A kept day needs an answer from both people. One-sided days are not shown.
- Older app versions ignore garment types and keep showing colours.
