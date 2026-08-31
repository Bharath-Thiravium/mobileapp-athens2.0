import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/domain_models.dart';

class SessionStorage {
  const SessionStorage();
  static const _storage = FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true));
  static const _access = 'athens_access';
  static const _refresh = 'athens_refresh';
  static const _user = 'athens_user';
  static const _project = 'athens_project';

  // In-memory cache so web never loses the token between async reads
  static String? _cachedAccess;
  static String? _cachedRefresh;

  Future<void> saveTokens(String access, String refresh) async {
    _cachedAccess  = access;
    _cachedRefresh = refresh;
    await _storage.write(key: _access, value: access);
    await _storage.write(key: _refresh, value: refresh);
  }

  Future<String?> get accessToken async {
    if (_cachedAccess != null) return _cachedAccess;
    _cachedAccess = await _storage.read(key: _access);
    // On web, flutter_secure_storage uses localStorage — prime the cache now
    // so subsequent synchronous-style reads never return null mid-session.
    _cachedRefresh ??= await _storage.read(key: _refresh);
    return _cachedAccess;
  }
  Future<String?> get refreshToken async =>
      _cachedRefresh ??= await _storage.read(key: _refresh);
  Future<void> saveUser(AppUser user) =>
      _storage.write(key: _user, value: jsonEncode(user.toJson()));
  Future<AppUser?> get user async {
    final raw = await _storage.read(key: _user);
    return raw == null ? null : AppUser.fromJson(jsonDecode(raw));
  }

  Future<void> saveProjectId(String id) =>
      _storage.write(key: _project, value: id);
  Future<String?> get projectId => _storage.read(key: _project);
  Future<void> clear() async {
    _cachedAccess  = null;
    _cachedRefresh = null;
    await _storage.deleteAll();
  }
}
