import 'dart:convert';
import 'dart:js_interop';

import 'package:bukutimbang/features/account/data/local_session_store_base.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';

@JS('window.localStorage')
external _WebStorage get _localStorage;

extension type _WebStorage(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
  external void removeItem(String key);
}

/// Browser `localStorage`-backed JSON session store for Flutter Web.
/// Keeps `deviceCode` and `deviceId` intact even across sign-out/sign-in.
class WebLocalSessionStore implements LocalSessionStore {
  static const String _storageKey = 'bukutimbang_session_store_v1';

  const WebLocalSessionStore();

  Map<String, dynamic> _readAll() {
    try {
      final raw = _localStorage.getItem(_storageKey);
      if (raw == null || raw.trim().isEmpty) return <String, dynamic>{};
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  void _writeAll(Map<String, dynamic> data) {
    try {
      _localStorage.setItem(_storageKey, jsonEncode(data));
    } catch (_) {
      // Ignore storage quota / private-browsing exceptions gracefully.
    }
  }

  @override
  Future<String?> readDeviceCode() async =>
      _readAll()['deviceCode'] as String?;

  @override
  Future<void> writeDeviceCode(String code) async {
    final data = _readAll();
    data['deviceCode'] = code;
    _writeAll(data);
  }

  @override
  Future<String?> readDeviceId() async => _readAll()['deviceId'] as String?;

  @override
  Future<void> writeDeviceId(String deviceId) async {
    final data = _readAll();
    data['deviceId'] = deviceId;
    _writeAll(data);
  }

  @override
  Future<UserSession?> readSession() async {
    final sessionMap = _readAll()['session'];
    if (sessionMap is! Map) return null;
    return UserSession.fromJson(Map<String, dynamic>.from(sessionMap));
  }

  @override
  Future<void> writeSession(UserSession session) async {
    final data = _readAll();
    data['session'] = session.toJson();
    _writeAll(data);
  }

  @override
  Future<void> clearSession() async {
    final data = _readAll();
    data.remove('session');
    _writeAll(data);
  }
}

/// Web-compatible fallback for code referencing [FileSessionStore].
class FileSessionStore extends WebLocalSessionStore {
  FileSessionStore({Future<String> Function()? resolveDirectory});
}

/// Returns the browser `localStorage`-backed [LocalSessionStore] on Web.
LocalSessionStore createPlatformSessionStore() => const WebLocalSessionStore();
