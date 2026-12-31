---
status: Accepted
---

# ADR-0014 Days in a row belong to both people

## Context

The app had promised "no streaks", because a streak often makes people feel guilty. The daily cards still needed something that rewards coming back.

## Decision

The Question, Photo and Outfit cards each carry a small flame with a number.

- A day counts only when **both** people did it. One person alone can neither build nor claim a streak.
- The number counts up to yesterday. Today is added, and the flame turns yellow, once both are in.
- Days spent together never break a streak. They are skipped, not added.
- When a streak ends the flame goes away. There is no message, no notification and no "you lost it".
- The day is the UTC day, the same one the question, photo and outfit already use.

## Consequences

- No migration. Each phone reads only the dates of both people's past answers, photos and outfits, for the last 400 days.
- `Streaks` is saved with the rest of Home, so the flames are there when the app opens.
