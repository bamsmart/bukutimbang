import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Invokes remote account anonymization and closure (`hapus-akun`).
abstract interface class AccountDeletionService {
  Future<AccountDeletionResult> deleteAccount({
    required String accountId,
    required String deletedAtIsoUtc,
  });
}

/// Local SQLite implementation used in debug demo mode and unit tests to
/// verify K2: personal data in `akun` and phone numbers in `anggota` are
/// cleared while collector `nota` rows remain intact.
class LocalAccountDeletionService implements AccountDeletionService {
  final PowerSyncDatabase _db;

  const LocalAccountDeletionService(this._db);

  @override
  Future<AccountDeletionResult> deleteAccount({
    required String accountId,
    required String deletedAtIsoUtc,
  }) async {
    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE akun
        SET nama = 'Akun dihapus',
            nomor_wa = NULL,
            kontak_pemulihan = NULL,
            dihapus_pada = ?
        WHERE id = ?
        ''',
        [deletedAtIsoUtc, accountId],
      );

      // Keep anggota & nota readable for the collector, but remove phone number
      // and unlink the deleted account (K2).
      await tx.execute(
        '''
        UPDATE anggota
        SET nomor_wa = NULL,
            akun_id = NULL
        WHERE akun_id = ?
        ''',
        [accountId],
      );

      await tx.execute(
        '''
        UPDATE perangkat
        SET dikeluarkan_pada = ?
        WHERE akun_id = ? AND dikeluarkan_pada IS NULL
        ''',
        [deletedAtIsoUtc, accountId],
      );
    });

    return const AccountDeletionSuccess();
  }
}

/// Calls the Supabase `hapus-akun` Edge Function with the signed-in user's JWT.
class SupabaseAccountDeletionService implements AccountDeletionService {
  final SupabaseClient _client;

  const SupabaseAccountDeletionService(this._client);

  @override
  Future<AccountDeletionResult> deleteAccount({
    required String accountId,
    required String deletedAtIsoUtc,
  }) async {
    try {
      final response = await _client.functions.invoke('hapus-akun');
      if (response.status >= 200 && response.status < 300) {
        return const AccountDeletionSuccess();
      }
      return AccountDeletionFailure(
        'Gagal menghapus akun (kode ${response.status}).',
      );
    } on Object catch (e) {
      return AccountDeletionFailure(e.toString());
    }
  }
}
