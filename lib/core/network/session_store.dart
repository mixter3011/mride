import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef SessionTokens = ({String accessToken, String? refreshToken});

class SessionStore {
  SessionStore(this._preferences);

  static const key = 'auth_session';
  static const _legacyAccess = 'jwt_token';
  static const _legacyRefresh = 'refresh_token';
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  final SharedPreferences _preferences;

  Future<SessionTokens?> read() async {
    final stored = await _storage.read(key: key);
    if (stored != null) {
      await _removeLegacy();
      return _decode(stored);
    }

    final legacyPair = _preferences.getString(key);
    final legacyAccess = _preferences.getString(_legacyAccess);
    final tokens = legacyPair != null
        ? _decode(legacyPair)
        : legacyAccess == null || legacyAccess.isEmpty
        ? null
        : (
            accessToken: legacyAccess,
            refreshToken: _preferences.getString(_legacyRefresh),
          );
    if (tokens != null) {
      await write(tokens);
    } else {
      await _removeLegacy();
    }
    return tokens;
  }

  Future<void> write(SessionTokens tokens) async {
    await _storage.write(
      key: key,
      value: jsonEncode({
        'access': tokens.accessToken,
        'refresh': tokens.refreshToken,
      }),
    );
    await _removeLegacy();
  }

  Future<void> clear() async {
    // Remove the migration source before deleting the authoritative record.
    await _removeLegacy();
    await _storage.delete(key: key);
  }

  static SessionTokens? _decode(String value) {
    try {
      final data = jsonDecode(value);
      if (data is! Map) return null;
      final access = data['access'];
      final refresh = data['refresh'];
      if (access is! String || access.isEmpty) return null;
      return (
        accessToken: access,
        refreshToken: refresh is String ? refresh : null,
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> _removeLegacy() async {
    for (final key in [SessionStore.key, _legacyAccess, _legacyRefresh]) {
      if (_preferences.containsKey(key) && !await _preferences.remove(key)) {
        throw StateError('Could not remove old session credentials');
      }
    }
  }
}
