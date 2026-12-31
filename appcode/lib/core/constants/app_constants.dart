abstract final class RegistrationStatus {
  static const signedUp = 'signed_up';
  static const nameEntered = 'name_entered';
  static const allDone = 'all_done';
}

abstract final class CacheKeys {
  static const registrationStatus = 'registration_status_cache';
  static const activeCoupleId = 'active_couple_id_cache';
  static const partnerName = 'partner_name';
  static const myRole = 'my_role_cache';
  static const dismissedVoiceIds = 'dismissed_voice_ids';
  static const boxedVoices = 'boxed_voice_ids';
  static const turnedCards = 'turned_cards';
  static const stickersSeen = 'stickers_seen';
  static const celebrated = 'celebrated_matches';
  static const home = 'home_memory';
  static const howSeen = 'home_guide_v4';
  static String loveNotes(String coupleId) => 'love_notes_$coupleId';
  static String dropsSeen(String coupleId) => 'drops_seen_$coupleId';
  static String nudge(String coupleId) => 'nudge_$coupleId';

  /// Everything tied to a person or couple. Cleared on sign-out.
  static bool isPersonal(String key) =>
      const {
        registrationStatus,
        activeCoupleId,
        partnerName,
        myRole,
        dismissedVoiceIds,
        boxedVoices,
        turnedCards,
        stickersSeen,
        celebrated,
        home,
      }.contains(key) ||
      key.startsWith('love_notes_') ||
      key.startsWith('drops_seen_') ||
      key.startsWith('nudge_');
}

abstract final class NotificationConstants {
  static const channelId = 'zer0mi1es_channel';
  static const channelName = 'Zer0Mi1es Notifications';
}

abstract final class CoupleRole {
  static const bear = 'bear';
  static const bunny = 'bunny';
}
