import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mride/features/home/domain/entities/user_entity.dart';

class UserLocalDataSource {
  static const String _userKey = 'cached_user';
  static const String _cacheTimeKey = 'user_cache_time';
  static const Duration _cacheValidDuration = Duration(hours: 24);

  Future<UserEntity?> getCachedUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userJson = prefs.getString(_userKey);
      final cacheTime = prefs.getInt(_cacheTimeKey);

      if (userJson == null || cacheTime == null) return null;

      final cachedAt = DateTime.fromMillisecondsSinceEpoch(cacheTime);
      if (DateTime.now().difference(cachedAt) > _cacheValidDuration) {
        await clearCache();
        return null;
      }

      final userMap = jsonDecode(userJson);
      return UserEntity.fromJson(userMap);
    } catch (e) {
      return null;
    }
  }

  Future<void> cacheUser(UserEntity user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userJson = jsonEncode(user.toJson());
      final currentTime = DateTime.now().millisecondsSinceEpoch;

      await prefs.setString(_userKey, userJson);
      await prefs.setInt(_cacheTimeKey, currentTime);
    } catch (e) {}
  }

  Future<void> clearCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_userKey);
      await prefs.remove(_cacheTimeKey);
    } catch (e) {}
  }
}
