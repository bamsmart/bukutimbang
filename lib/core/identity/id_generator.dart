import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// Injectable UUID generator for device-side primary keys.
abstract interface class IdGenerator {
  String nextId();
}

/// Production UUID v4 generator.
class UuidIdGenerator implements IdGenerator {
  final Uuid _uuid;

  const UuidIdGenerator([this._uuid = const Uuid()]);

  @override
  String nextId() => _uuid.v4();
}

/// Deterministic ID generator for tests.
class SequenceIdGenerator implements IdGenerator {
  final String prefix;
  int _counter = 0;

  SequenceIdGenerator({this.prefix = '00000000-0000-4000-8000-'});

  @override
  String nextId() {
    _counter++;
    return '$prefix${_counter.toString().padLeft(12, '0')}';
  }
}

final idGeneratorProvider = Provider<IdGenerator>(
  (ref) => const UuidIdGenerator(),
);
