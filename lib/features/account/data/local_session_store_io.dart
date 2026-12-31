import 'dart:convert';
import 'dart:io';

import 'package:bukutimbang/features/account/data/local_session_store_base.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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

/// Returns the native file-backed [LocalSessionStore].
LocalSessionStore createPlatformSessionStore() => FileSessionStore();
