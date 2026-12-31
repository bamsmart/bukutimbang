import 'package:bukutimbang/features/account/domain/user_session.dart';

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
