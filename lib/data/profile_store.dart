import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class ProfileStore {
  static const storageKey = 'user_profile';

  Future<String?> loadUsername() async {
    final preferences = await SharedPreferences.getInstance();
    final encodedProfile = preferences.getString(storageKey);
    if (encodedProfile == null) return null;

    final profile = jsonDecode(encodedProfile);
    if (profile is! Map<String, dynamic> || profile['username'] is! String) {
      throw const FormatException('The saved profile name is invalid.');
    }

    final username = (profile['username'] as String).trim();
    return username.isEmpty ? null : username;
  }
}
