import 'dart:convert';
import 'dart:io';

import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Persists device-local identity (`kode_hp`, `deviceId`) and active session
/// so the app opens straight into the last mode in airplane mode.
abstract interface class LocalSessionStore {
  Future<String?> readDeviceCode();
  Future<void> writeDeviceCode(String code);

  Future<String?> readDeviceId();
  Future<void> writeDeviceId(String deviceId);

  Future<UserSession?> readSession();
  Future<void> writeSession(UserSession session);
  Future<void> clearSession();
}

/// In-memory session store for unit and widget tests.
class InMemorySessionStore implements LocalSessionStore {
  String? _deviceCode;
  String? _deviceId;
  UserSession? _session;

  InMemorySessionStore({
    String? deviceCode,
    String? deviceId,
    UserSession? session,
  }) : _deviceCode = deviceCode,
       _deviceId = deviceId,
       _session = session;

  @override
  Future<String?> readDeviceCode() async => _deviceCode;

  @override
  Future<void> writeDeviceCode(String code) async {
    _deviceCode = code;
  }

  @override
  Future<String?> readDeviceId() async => _deviceId;

  @override
  Future<void> writeDeviceId(String deviceId) async {
    _deviceId = deviceId;
  }

  @override
  Future<UserSession?> readSession() async => _session;

  @override
  Future<void> writeSession(UserSession session) async {
    _session = session;
  }

  @override
  Future<void> clearSession() async {
    _session = null;
  }
}

/// File-backed JSON session store in the app support directory.
/// Keeps `deviceCode` and `deviceId` intact even across sign-out/sign-in.
class FileSessionStore implements LocalSessionStore {
  final Future<String> Function() _resolveDirectory;

  FileSessionStore({Future<String> Function()? resolveDirectory})
    : _resolveDirectory =
          resolveDirectory ??
          (() async => (await getApplicationSupportDirectory()).path);

  Future<File> _file() async {
    final dir = await _resolveDirectory();
    return File(p.join(dir, 'session_store.json'));
  }

  Future<Map<String, dynamic>> _readAll() async {
    final file = await _file();
    if (!await file.exists()) return <String, dynamic>{};
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) return <String, dynamic>{};
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  Future<void> _writeAll(Map<String, dynamic> data) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(data));
  }

  @override
  Future<String?> readDeviceCode() async {
    final data = await _readAll();
    return data['deviceCode'] as String?;
  }

  @override
  Future<void> writeDeviceCode(String code) async {
    final data = await _readAll();
    data['deviceCode'] = code;
    await _writeAll(data);
  }

  @override
  Future<String?> readDeviceId() async {
    final data = await _readAll();
    return data['deviceId'] as String?;
  }

  @override
  Future<void> writeDeviceId(String deviceId) async {
    final data = await _readAll();
    data['deviceId'] = deviceId;
    await _writeAll(data);
  }

  @override
  Future<UserSession?> readSession() async {
    final data = await _readAll();
    final sessionMap = data['session'];
    if (sessionMap is! Map) return null;
    return UserSession.fromJson(Map<String, dynamic>.from(sessionMap));
  }

  @override
  Future<void> writeSession(UserSession session) async {
    final data = await _readAll();
    data['session'] = session.toJson();
    await _writeAll(data);
  }

  @override
  Future<void> clearSession() async {
    final data = await _readAll();
    data.remove('session');
    await _writeAll(data);
  }
}
