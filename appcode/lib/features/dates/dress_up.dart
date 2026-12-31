import '../figure/domain/figure.dart';
import 'special_date.dart';

/// What someone wears and holds on a special day, on Home only. Their saved
/// figure stays as it is.
Figure dressUp(Figure figure, SpecialDate? date, {required bool mine}) {
  if (date == null) return figure;
  final birthday = date.kind == DateKind.birthday;
  final theirDay = !birthday || date.mine == mine;
  return figure.copyWith(
    headwear: theirDay ? Headwear.party : null,
    // The one who isn't having the birthday brings the balloon.
    held: (birthday && !theirDay) || date.kind == DateKind.anniversary
        ? HeldThing.balloon
        : null,
  );
}
