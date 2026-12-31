---
status: Accepted
---

# ADR-0013 A pet that grows and shrinks, visits worth keeping, and a star on voice notes

Needs migration `34_growing_together.sql`. Until a database has it, the app hides all of this.

## Context

The app had nothing that carried over from one day to the next, forgot a visit as soon as it was over, and lost every voice note after 24 hours.

## Decision

**One pet per couple, worked out by the server.** `couple_pet()` reads what both people did and returns the pet's stage, points and today's bowl. Points are never stored or sent by the app, so both phones always agree and nobody can edit them.

- The question and the photo give 2 hearts each. An outfit, love, a voice note and good night give 1. Each counts once a day per person, and once more when both did it. A day holds at most 12.
- A finished day uses 4. The rest makes it grow, and a shortfall makes it shrink. It starts at 10 points and holds at most 240.
- The five stages start at 0, 20, 60, 120 and 200 points. A stage is only lost 8 points below its start, so it never flips back and forth.
- Days spent together use nothing. Being with each other must never cost anything.
- It never dies, never leaves, and never says who did less. The page shows both people's hearts so they can help each other, not compare.

**A visit is asked about the day after.** Each person keeps one photo, a few words, or both. "Still together, ask tomorrow" moves the question for both phones, as often as needed. "We didn't meet" clears it without fuss.

**Special dates live under Us.** Home changes only on the day and the day before. The hat and the balloon are drawn for that day and never saved to anyone's figure. Ages are never shown.

**Hours are optional.** Without them the app assumes 8 am to 11 pm and says "awake". It says "free" only when both people set theirs.

**A star instead of a word.** Only the person who received a voice note can star it. Taking the star off a note older than a day deletes it, after asking.

## Consequences

- "Nothing is ever lost" now covers memories and stickers, not the pet.
- A pet costs one small database call when something changes, and every 45 seconds while the app is open.
- Voice files are still not cleaned up after 24 hours. Any clean-up must skip starred notes.
