import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Extracts the SQL `data:` queries inside a named bucket from
/// `powersync/sync-rules.yaml`.
List<String> _bucketQueries(String yaml, String bucketName) {
  final lines = yaml.split('\n');
  final queries = <String>[];
  var inBucket = false;
  var inData = false;

  for (final line in lines) {
    if (line.startsWith('  $bucketName:')) {
      inBucket = true;
      inData = false;
      continue;
    }
    if (inBucket && RegExp(r'^  [a-z_]+:').hasMatch(line)) {
      break;
    }
    if (!inBucket) continue;

    if (line.trim() == 'data:') {
      inData = true;
      continue;
    }
    if (inData && line.trimLeft().startsWith('- SELECT ')) {
      queries.add(line.trimLeft().substring(2));
    }
  }
  return queries;
}

Set<String> _tablesInQueries(List<String> queries) {
  final regex = RegExp(r'\bFROM\s+([a-z_]+)\b');
  return {
    for (final q in queries) ?regex.firstMatch(q)?.group(1),
  };
}

void main() {
  test('UC-02-T5: sync rules isolate collector, plot owner, and worker data', () {
    final yaml = File('powersync/sync-rules.yaml').readAsStringSync();

    final collectorQueries = _bucketQueries(yaml, 'business_owner');
    final ownerQueries = _bucketQueries(yaml, 'plot_owner');
    final workerQueries = _bucketQueries(yaml, 'plot_worker');

    final collectorTables = _tablesInQueries(collectorQueries);
    final ownerTables = _tablesInQueries(ownerQueries);
    final workerTables = _tablesInQueries(workerQueries);

    // 1. Collector receives weighing & collector cash ledger tables.
    expect(
      collectorTables,
      containsAll(['bisnis', 'nota', 'timbangan', 'buku_kas']),
    );

    // 2. Plot owner NEVER receives collector `nota`, `timbangan`,
    // `potongan_timbangan`, `tautan_nota`, `tanggapan_nota`, or collector
    // `buku_kas`/`kasbon`.
    expect(ownerTables, contains('nota_lahan'));
    expect(ownerTables, isNot(contains('nota')));
    expect(ownerTables, isNot(contains('timbangan')));
    expect(ownerTables, isNot(contains('potongan_timbangan')));
    expect(ownerTables, isNot(contains('tautan_nota')));
    expect(ownerTables, isNot(contains('tanggapan_nota')));

    final ownerLedgerQuery = ownerQueries.singleWhere(
      (q) => q.contains('FROM buku_kas'),
    );
    expect(ownerLedgerQuery, contains("buku = 'penggarap_pemilik'"));
    expect(ownerLedgerQuery, isNot(contains('pengepul_anggota')));

    final ownerKasbonQuery = ownerQueries.singleWhere(
      (q) => q.contains('FROM kasbon'),
    );
    expect(ownerKasbonQuery, contains("pihak = 'pemilik_lahan'"));

    // 3. Plot worker NEVER receives owner-only `acuan_harga` or `cek_lapangan`,
    // nor collector `nota`/`timbangan`.
    expect(workerTables, contains('nota_lahan'));
    expect(workerTables, isNot(contains('acuan_harga')));
    expect(workerTables, isNot(contains('cek_lapangan')));
    expect(workerTables, isNot(contains('nota')));
    expect(workerTables, isNot(contains('timbangan')));

    // 4. UC-15-T6: Plot owner receives worker invitations scoped to their own
    // plots; worker receives all of their own tenancies (`penggarap_akun_id`).
    // Sync rules cannot join tables, so invitations follow their creator.
    expect(
      _bucketQueries(yaml, 'user_account'),
      contains('SELECT * FROM undangan WHERE dibuat_oleh = bucket.user_id'),
    );
    expect(ownerQueries.where((q) => q.contains('undangan')), isEmpty);
    expect(workerQueries.where((q) => q.contains('undangan')), isEmpty);
    expect(
      yaml,
      contains('WHERE pemilik_akun_id = request.user_id()'),
    );
    expect(
      yaml,
      contains('WHERE penggarap_akun_id = request.user_id()'),
    );
  });
}
