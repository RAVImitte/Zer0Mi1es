---
status: Proposed
---

# ADR-0011 Home shows both people side by side

Applies to branch `UI-experiment` only.
**Supersedes, if merged:** 0004 (couple scene), 0005 (puppets), and the visual parts of 0008

## Decision

Home shows both people standing together, head to toe, each under their own sky.
Below them is a hand of six cards you slide sideways: Love, Message, Question,
Photo, Outfit and Us. Holding **Love** or pulling it up splits it into Kiss, Hug
and Sorry, and sends the one you let go on. **Message** splits into Note, Voice,
Talk and Promise, which open first. Sliding sideways never sends anything.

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
and photo, where it hides an answer until both people have added theirs.

## Consequences

- Day boundaries move from local midnight to midnight UTC.
- A kept day needs an answer from both people. One-sided days are not shown.
- Older app versions ignore garment types and keep showing colours.
