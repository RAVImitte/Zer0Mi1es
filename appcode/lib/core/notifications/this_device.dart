import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/app_constants.dart';
import '../supabase/missing.dart';

/// Adds this phone to the ones that ring for whoever is signed in. A phone and
/// a tablet can both be on the list.
Future<void> rememberThisDevice(SupabaseClient client, String token) async {
  final uid = client.auth.currentUser?.id;
  if (uid == null) return;
  try {
    await client.rpc('save_push_device', params: {
      'p_token': token,
      'p_platform':
          defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
    });
  } on PostgrestException catch (e) {
    if (!isMissing(e)) rethrow;
    // Before migration 35 there was room for one phone.
    await client.from('profiles').update({'fcm_token': token}).eq('id', uid);
  }
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(CacheKeys.pushToken, token);
}

/// Otherwise a phone keeps ringing for someone who signed out of it.
Future<void> forgetThisDevice(SupabaseClient client) async {
  final uid = client.auth.currentUser?.id;
  if (uid == null) return;
  final prefs = await SharedPreferences.getInstance();
  final token = prefs.getString(CacheKeys.pushToken);
  if (token != null) {
    try {
      await client.rpc('forget_push_device', params: {'p_token': token});
      return;
    } on PostgrestException catch (e) {
      if (!isMissing(e)) rethrow;
    }
  }
  await client.from('profiles').update({'fcm_token': null}).eq('id', uid);
}
