# SPEC: Android widget

**Status:** As built on `UI-experiment`
**ADRs:** [0012](../adr/0012-widget-that-does-things.md), [0008](../adr/0008-android-widget-no-talk.md), [0009](../adr/0009-android-ios-only.md)

## Goal

See how your partner is, and send a kiss or a hug, without opening the app.

## Sizes

| Size | Shows |
|---|---|
| Small, and up to 270 dp wide | Partner, their time and a Kiss button. Mood too when tall enough. |
| Wide | Both people under their own skies, with Kiss and Hug at the side |
| Wide and taller | The same, plus moods and days until you meet |
| Large | The same, with Kiss, Hug, Question and Photo in a row |

Android 12 and later switches between them while you resize.

## Requirements

1. **Taps.** Your partner opens their sheet, you opens moods, the days open Next visit, and Question and Photo open their own pages.
2. **Sending.** Kiss and Hug say Sending, then Sent, Not sent or Check app. A second tap while one is sending does nothing.
3. **Your turn.** Question and Photo turn yellow when you have something to do. After midnight UTC both go back to "Your turn" by themselves.
4. **Freshness.** Follows the app while it is open. Otherwise looks every 30 minutes with a connection, and when a notification arrives. Offline, the last known state stays.
5. **Privacy.** Never shows anything received. See ADR-0012 for the full list.
6. **Signing out, deleting the account or unpairing** clears it.
7. **Text** shrinks to fit rather than being cut.

## Where it lives

| Part | File |
|---|---|
| What is shown | `lib/features/home_widget/widget_snapshot.dart` |
| Figure pictures | `lib/features/home_widget/widget_art.dart` |
| While the app is open | `lib/features/home_widget/widget_sync.dart` |
| Without the app | `lib/features/home_widget/widget_background.dart`, `WidgetWorker.kt` |
| Drawing | `WidgetViews.kt`, `res/layout/widget_*.xml` |
| Fixed pictures and app icon | `tool/make_brand_art.dart` |

## Checking the look

Debug builds have a page with every size and made-up people:

```
adb shell am start -n com.example.zer0mi1es/.WidgetPreviewActivity
adb exec-out run-as com.example.zer0mi1es cat files/widget_preview.png > widget.png
```

Add `--es send "Hug\|sent"`, `--ez asleep true`, `--es state unpaired` or `--es zone Asia/Tokyo` for other cases.

## Out of scope

An iOS widget. Sending sorry, notes or talk requests from the widget.
