# Zero Miles design system

A small, sweet place for two people who live apart. Recorded from the code.
Tokens live in `appcode/lib/core/theme/`.

## Principles

1. **The two of you come first.** Home shows both people side by side, head to
   toe, each under their own sky.
2. **Show it, don't list it.** Mood is a pose and a face, outfits are real
   clothes, and a kiss is something you watch happen.
3. **Six cards, always in the same order.** Slide to browse, tap to open, hold to
   split. Sliding never sends anything.
4. **Flip only to reveal.** Only the daily question and photo turn over, and only
   when both people have added theirs.
5. **Never a contest.** Nothing sets one of you against the other. The flames on
   the cards count days you both did, light up when today is in, and leave
   quietly when they end. The pet grows on what you do together and never says who did less.
6. **Home stays calm.** Birthdays, visits and dates live under Us, and reach Home
   only on the day itself or the day next to it.

## Colour (`app_colors.dart`)

| Token | Hex | Use |
|---|---|---|
| `table` | `#FFD6E3` | Background of every screen |
| `stock` / `stockShade` | `#FFFBFD` / `#F8E4ED` | Cards and sheets / dividers, quiet fills |
| `ink` / `inkSoft` | `#3B1B3F` / `#6B4870` | Outlines and text / secondary text |
| `red` | `#D62B5B` | Love, hidden cards, delete |
| `sun` | `#FFCB45` | The main action, "Your turn", selection |
| `peach` | `#FF9F6B` | A card that is ready to open |
| `dawn` `morning` `afternoon` `evening` `night` | `#FFD0BE` `#CBEBFF` `#ABDDFF` `#7C57AB` `#322F69` | Sky behind a person, by their local hour |

Text on `evening`, `night` and `red` is white. Everywhere else it is `ink`. Text
needs at least 4.5:1 contrast; `test/widget_test.dart` checks the pairs.

### Daily cards

Question, Photo and Outfit change with the day (`CardStage`, `stage_art.dart`).
Colour, picture, edge and words all change together. The widget uses the same
colours.

| Stage | Colour | Picture |
|---|---|---|
| Your turn | `sun` | Something empty to fill in |
| Unlock it | `evening` | Theirs behind a heart lock |
| Waiting, Picked | `morning`, dashed edge | Yours, beside an empty place |
| Open it | `peach` with rays | Theirs, wrapped |
| Done, Both set | `mint` | Both, with a tick |

## Type

Gabarito only: Medium 500, Bold 700, Black 900. No small labels above headings
and no all-caps.

## Shape and depth

Radii: field 16, hand card 22, control 26, card 28, sheet 34. Cards have a soft
plum offset shadow. People and objects use a flat fill with a plum outline.

## Motion (`app_motion.dart`)

- **At rest:** each mood has its own gentle movement (`moodPose`).
- **Gestures:** Kiss, Hug, Sorry, Promise and Note play between the two people.
  A send plays at once, but "sent" appears only after it has been sent.
- **The hand:** cards tilt towards the edges, and the one in front grows and
  clicks. A sent card flies to the couple, and comes back if sending failed.
- **Reduced motion:** nothing moves at rest and a gesture is one still picture.
- Tests set `AppMotion.idle = false`, or they would never settle.

## Components

| Component | Use |
|---|---|
| `CoupleStage` | Both people, their skies and every gesture |
| `MoodBubbles`, `PartnerTags` | Your moods, and the names for what your partner feels and wears. Both open on the stage |
| `StreakBubble` | Days in a row, over a card. Yellow once both did today |
| `PetPainter`, `PetPose` | The pet, and what it does at a kiss, a hug and the rest |
| `CardHand`, `homeCards` | Love, Message, Question, Photo, Outfit, Us |
| `CountdownCard` | The next visit. They walk closer each day, and hug on it |
| `MemoryHero`, `MemoryTile` | One day large (`highlightOf` picks it), and the rest |
| `MemoryStack`, `PileRoute`, `FromPile` | The pile on Us, and how it spreads into the page |
| `HoldChoices` | What Love and Message split into. Slide and let go, or tap |
| `SheetForm` | A sheet whose button stays on screen, above the keyboard |
| `FigurePainter`, `FigureHead` | One person, still. `crop` shows a part |
| `FlipCard`, `YourTurn` | Hidden pairs, and the side that waits for you |
| `DeckButton` | One `sun` action per screen, others outlined |
| `TablePage`, `showCardSheet`, `StockRow` | Screens, sheets and lists |

Touch targets are at least 48 dp. Every sliding action also works by tapping.
Forms fit one screen on a 360 by 780 phone, and Save is never below the fold.
Names and clothes shrink or wrap; they are never cut with "…".
Home limits text scaling to 1.3 so the people keep their room.

## Logo and widget

The logo is one heart made of two halves that share a smile, under both skies.
It is drawn in `lib/core/widgets/logo.dart`. After changing it, run
`flutter test --no-pub tool/make_brand_art.dart` to export every icon.

The Android widget is Home made small: both people, both skies, white seam, pink
frame. Cards mean the same as in the app, and yellow is still "your turn". It
uses the phone's own font, because widgets cannot load ours. See
`docs/specs/SPEC-android-widget.md`.

## Words

Plain verbs. Buttons name the action: "Send note", "Turn them over". Errors say
what did not happen and what to do next. Never call a screen a deck or a hand.
