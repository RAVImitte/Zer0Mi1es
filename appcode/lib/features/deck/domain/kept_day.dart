import 'package:flutter/foundation.dart';

import '../../figure/domain/figure.dart';

@immutable
class KeptDay {
  const KeptDay({
    required this.date,
    required this.question,
    required this.myAnswer,
    required this.partnerAnswer,
    this.myGuess,
    this.partnerGuess,
    this.myPhoto,
    this.partnerPhoto,
    this.myClothes,
    this.partnerClothes,
  });

  final DateTime date;
  final String question;
  final String myAnswer;
  final String partnerAnswer;
  final String? myGuess;
  final String? partnerGuess;

  /// Storage paths, present only when both shared a photo.
  final String? myPhoto;
  final String? partnerPhoto;
  final Clothes? myClothes;
  final Clothes? partnerClothes;

  bool get hasPhotos => myPhoto != null && partnerPhoto != null;
}
