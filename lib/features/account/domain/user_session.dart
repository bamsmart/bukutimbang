/// User-facing operating mode stored on device.
enum AppMode {
  collector('pengepul'),
  owner('pemilik_lahan'),
  worker('penggarap');

  final String storageValue;
  const AppMode(this.storageValue);

  static AppMode? fromStorageValue(String? value) {
    if (value == null || value.isEmpty) return null;
    for (final mode in AppMode.values) {
      if (mode.storageValue == value) return mode;
    }
    return null;
  }
}

/// Active signed-in user session persisted locally for offline startup.
class UserSession {
  final String accountId;
  final String name;
  final String deviceId;
  final String deviceCode;
  final AppMode? activeMode;
  final String signedInAt;
  final String? backupGoogleEmail;
  final String? consentVersion;
  final String? consentAcceptedAt;
  final bool isDeviceRevoked;

  const UserSession({
    required this.accountId,
    required this.name,
    required this.deviceId,
    required this.deviceCode,
    required this.signedInAt,
    this.activeMode,
    this.backupGoogleEmail,
    this.consentVersion,
    this.consentAcceptedAt,
    this.isDeviceRevoked = false,
  });

  /// Returns true when the user has not yet accepted [requiredVersion].
  bool needsConsent(String requiredVersion) {
    return consentVersion != requiredVersion;
  }

  /// Returns true after 7 days of usage when no backup Google account is linked.
  bool shouldRemindBackupAccount(DateTime nowUtc) {
    if (backupGoogleEmail != null && backupGoogleEmail!.isNotEmpty) {
      return false;
    }
    final signedIn = DateTime.tryParse(signedInAt)?.toUtc();
    if (signedIn == null) return false;
    return nowUtc.toUtc().difference(signedIn) >= const Duration(days: 7);
  }

  UserSession copyWith({
    String? accountId,
    String? name,
    String? deviceId,
    String? deviceCode,
    AppMode? activeMode,
    bool clearActiveMode = false,
    String? signedInAt,
    String? backupGoogleEmail,
    String? consentVersion,
    String? consentAcceptedAt,
    bool? isDeviceRevoked,
  }) {
    return UserSession(
      accountId: accountId ?? this.accountId,
      name: name ?? this.name,
      deviceId: deviceId ?? this.deviceId,
      deviceCode: deviceCode ?? this.deviceCode,
      activeMode: clearActiveMode ? null : (activeMode ?? this.activeMode),
      signedInAt: signedInAt ?? this.signedInAt,
      backupGoogleEmail: backupGoogleEmail ?? this.backupGoogleEmail,
      consentVersion: consentVersion ?? this.consentVersion,
      consentAcceptedAt: consentAcceptedAt ?? this.consentAcceptedAt,
      isDeviceRevoked: isDeviceRevoked ?? this.isDeviceRevoked,
    );
  }

  Map<String, dynamic> toJson() => {
    'accountId': accountId,
    'name': name,
    'deviceId': deviceId,
    'deviceCode': deviceCode,
    'activeMode': activeMode?.storageValue,
    'signedInAt': signedInAt,
    'backupGoogleEmail': backupGoogleEmail,
    'consentVersion': consentVersion,
    'consentAcceptedAt': consentAcceptedAt,
    'isDeviceRevoked': isDeviceRevoked,
  };

  factory UserSession.fromJson(Map<String, dynamic> json) {
    return UserSession(
      accountId: json['accountId'] as String,
      name: json['name'] as String,
      deviceId: json['deviceId'] as String,
      deviceCode: json['deviceCode'] as String,
      activeMode: AppMode.fromStorageValue(json['activeMode'] as String?),
      signedInAt: json['signedInAt'] as String,
      backupGoogleEmail: json['backupGoogleEmail'] as String?,
      consentVersion: json['consentVersion'] as String?,
      consentAcceptedAt: json['consentAcceptedAt'] as String?,
      isDeviceRevoked: (json['isDeviceRevoked'] as bool?) ?? false,
    );
  }
}

/// Device entry stored in the `perangkat` table.
class DeviceRecord {
  final String id;
  final String accountId;
  final String deviceCode;
  final String? deviceName;
  final String? lastConnectedAt;
  final String? revokedAt;

  const DeviceRecord({
    required this.id,
    required this.accountId,
    required this.deviceCode,
    this.deviceName,
    this.lastConnectedAt,
    this.revokedAt,
  });

  bool get isRevoked => revokedAt != null && revokedAt!.isNotEmpty;
}

/// Result of attempting Google sign-in.
sealed class AuthSignInResult {
  const AuthSignInResult();
}

class AuthSignInSuccess extends AuthSignInResult {
  final String accountId;
  final String name;
  final String? email;
  final String? backupGoogleEmail;

  const AuthSignInSuccess({
    required this.accountId,
    required this.name,
    this.email,
    this.backupGoogleEmail,
  });
}

class AuthSignInCancelled extends AuthSignInResult {
  const AuthSignInCancelled();
}

class AuthSignInFailure extends AuthSignInResult {
  final String message;
  const AuthSignInFailure(this.message);
}

/// Result of attempting to link a backup Google account.
sealed class BackupLinkResult {
  const BackupLinkResult();
}

class BackupLinkSuccess extends BackupLinkResult {
  final String backupEmail;
  const BackupLinkSuccess(this.backupEmail);
}

class BackupLinkRejectedHasData extends BackupLinkResult {
  const BackupLinkRejectedHasData();
}

class BackupLinkCancelled extends BackupLinkResult {
  const BackupLinkCancelled();
}

class BackupLinkFailure extends BackupLinkResult {
  final String message;
  const BackupLinkFailure(this.message);
}

/// Thrown when sign-out is attempted while unsynced records still exist.
class UnsyncedChangesException implements Exception {
  final int pendingCount;
  const UnsyncedChangesException(this.pendingCount);

  @override
  String toString() =>
      'UnsyncedChangesException(pendingCount: $pendingCount)';
}
