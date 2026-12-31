import '../../figure/domain/figure.dart';

abstract class OutfitRepository {
  Future<void> saveOutfit(String coupleId, Clothes clothes);

  Future<bool> hasOutfitForToday(String coupleId);

  Stream<Map<String, dynamic>?> watchPartnerOutfit(String coupleId);

  Stream<Map<String, dynamic>?> watchMyOutfit(String coupleId);
}
