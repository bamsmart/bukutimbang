import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Pure-Dart RFC 8032 Ed25519 signature verification (and test-only signing)
/// using `BigInt` + `package:crypto`'s SHA-512.
///
/// The client app embeds ONLY the 32-byte public key to verify server-signed
/// plot QR payloads completely offline (`UC-16-T1`). The private signing key
/// exists ONLY on the Supabase Edge Function (`terbitkan-kode`).
final BigInt _p = (BigInt.one << 255) - BigInt.from(19);
final BigInt _l =
    (BigInt.one << 252) +
    BigInt.parse('27742317777372353535851937790883648493');
final BigInt _d =
    (BigInt.from(-121665) * _modInverse(BigInt.from(121666), _p)) % _p;
final BigInt _sqrtM1 = BigInt.two.modPow((_p - BigInt.one) >> 2, _p);

// Base point B = (Bx, By) in extended Edwards coordinates (X, Y, Z, T).
final _ExtPoint _basePoint = _buildBasePoint();

class _ExtPoint {
  final BigInt x;
  final BigInt y;
  final BigInt z;
  final BigInt t;

  const _ExtPoint(this.x, this.y, this.z, this.t);

  static final _ExtPoint identity = _ExtPoint(
    BigInt.zero,
    BigInt.one,
    BigInt.one,
    BigInt.zero,
  );
}

BigInt _mod(BigInt v, BigInt m) {
  final r = v % m;
  return r.isNegative ? r + m : r;
}

BigInt _modInverse(BigInt a, BigInt m) => _mod(a, m).modInverse(m);

_ExtPoint _buildBasePoint() {
  final by = _mod(BigInt.from(4) * _modInverse(BigInt.from(5), _p), _p);
  final bx = _recoverX(by, 0)!;
  return _ExtPoint(bx, by, BigInt.one, _mod(bx * by, _p));
}

BigInt? _recoverX(BigInt y, int sign) {
  if (y >= _p) return null;
  final y2 = _mod(y * y, _p);
  final u = _mod(y2 - BigInt.one, _p);
  final v = _mod(_d * y2 + BigInt.one, _p);
  final x2 = _mod(u * _modInverse(v, _p), _p);
  if (x2 == BigInt.zero) {
    return sign == 1 ? null : BigInt.zero;
  }
  var x = x2.modPow((_p + BigInt.from(3)) >> 3, _p);
  if (_mod(x * x - x2, _p) != BigInt.zero) {
    x = _mod(x * _sqrtM1, _p);
  }
  if (_mod(x * x - x2, _p) != BigInt.zero) {
    return null;
  }
  if ((x.isOdd ? 1 : 0) != sign) {
    x = _p - x;
  }
  return x;
}

_ExtPoint _pointAdd(_ExtPoint p1, _ExtPoint p2) {
  final a = _mod((p1.y - p1.x) * (p2.y - p2.x), _p);
  final b = _mod((p1.y + p1.x) * (p2.y + p2.x), _p);
  final c = _mod(BigInt.two * p1.t * p2.t * _d, _p);
  final d = _mod(BigInt.two * p1.z * p2.z, _p);
  final e = _mod(b - a, _p);
  final f = _mod(d - c, _p);
  final g = _mod(d + c, _p);
  final h = _mod(b + a, _p);
  return _ExtPoint(
    _mod(e * f, _p),
    _mod(g * h, _p),
    _mod(f * g, _p),
    _mod(e * h, _p),
  );
}

_ExtPoint _scalarMult(_ExtPoint point, BigInt scalar) {
  var result = _ExtPoint.identity;
  var addend = point;
  var k = scalar;
  while (k > BigInt.zero) {
    if (k.isOdd) {
      result = _pointAdd(result, addend);
    }
    addend = _pointAdd(addend, addend);
    k = k >> 1;
  }
  return result;
}

bool _pointEquals(_ExtPoint a, _ExtPoint b) {
  final xEq = _mod(a.x * b.z - b.x * a.z, _p) == BigInt.zero;
  final yEq = _mod(a.y * b.z - b.y * a.z, _p) == BigInt.zero;
  return xEq && yEq;
}

Uint8List _encodePoint(_ExtPoint pt) {
  final zInv = _modInverse(pt.z, _p);
  final x = _mod(pt.x * zInv, _p);
  final y = _mod(pt.y * zInv, _p);
  final out = _encodeLittleEndian(y, 32);
  if (x.isOdd) {
    out[31] |= 0x80;
  }
  return out;
}

_ExtPoint? _decodePoint(Uint8List bytes) {
  if (bytes.length != 32) return null;
  final copy = Uint8List.fromList(bytes);
  final sign = (copy[31] >> 7) & 1;
  copy[31] &= 0x7F;
  final y = _decodeLittleEndian(copy);
  final x = _recoverX(y, sign);
  if (x == null) return null;
  return _ExtPoint(x, y, BigInt.one, _mod(x * y, _p));
}

BigInt _decodeLittleEndian(Uint8List bytes) {
  var value = BigInt.zero;
  for (var i = bytes.length - 1; i >= 0; i--) {
    value = (value << 8) | BigInt.from(bytes[i]);
  }
  return value;
}

Uint8List _encodeLittleEndian(BigInt value, int length) {
  final out = Uint8List(length);
  var v = value;
  for (var i = 0; i < length; i++) {
    out[i] = (v & BigInt.from(0xFF)).toInt();
    v = v >> 8;
  }
  return out;
}

Uint8List _sha512Bytes(List<List<int>> chunks) {
  final combined = BytesBuilder(copy: false);
  for (final chunk in chunks) {
    combined.add(chunk);
  }
  return Uint8List.fromList(sha512.convert(combined.toBytes()).bytes);
}

/// Verifies an Ed25519 [signature] (64 bytes) on [message] using 32-byte
/// [publicKey] strictly per RFC 8032 §5.1.7.
bool ed25519Verify({
  required Uint8List publicKey,
  required Uint8List message,
  required Uint8List signature,
}) {
  if (publicKey.length != 32 || signature.length != 64) {
    return false;
  }
  final pointA = _decodePoint(publicKey);
  if (pointA == null) return false;

  final rBytes = Uint8List.sublistView(signature, 0, 32);
  final sBytes = Uint8List.sublistView(signature, 32, 64);

  final pointR = _decodePoint(rBytes);
  if (pointR == null) return false;

  final s = _decodeLittleEndian(sBytes);
  if (s >= _l) return false;

  final kHash = _sha512Bytes([rBytes, publicKey, message]);
  final k = _mod(_decodeLittleEndian(kHash), _l);

  final lhs = _scalarMult(_basePoint, s);
  final rhs = _pointAdd(pointR, _scalarMult(pointA, k));
  return _pointEquals(lhs, rhs);
}

/// Derives the 32-byte Ed25519 public key from a 32-byte private seed
/// (used in unit tests to simulate the server signer).
Uint8List ed25519PublicKeyFromSeed(Uint8List seed) {
  if (seed.length != 32) {
    throw ArgumentError.value(seed.length, 'seed', 'Seed must be 32 bytes');
  }
  final h = _sha512Bytes([seed]);
  final aBytes = Uint8List.fromList(h.sublist(0, 32));
  aBytes[0] &= 248;
  aBytes[31] &= 127;
  aBytes[31] |= 64;
  final a = _decodeLittleEndian(aBytes);
  return _encodePoint(_scalarMult(_basePoint, a));
}

/// Signs [message] with a 32-byte Ed25519 [seed] per RFC 8032 §5.1.6
/// (for unit tests simulating server-side signing; never ship private seeds in app).
Uint8List ed25519Sign({
  required Uint8List seed,
  required Uint8List message,
}) {
  if (seed.length != 32) {
    throw ArgumentError.value(seed.length, 'seed', 'Seed must be 32 bytes');
  }
  final h = _sha512Bytes([seed]);
  final aBytes = Uint8List.fromList(h.sublist(0, 32));
  aBytes[0] &= 248;
  aBytes[31] &= 127;
  aBytes[31] |= 64;
  final a = _decodeLittleEndian(aBytes);
  final prefix = h.sublist(32, 64);

  final publicKey = _encodePoint(_scalarMult(_basePoint, a));
  final rHash = _sha512Bytes([prefix, message]);
  final r = _mod(_decodeLittleEndian(rHash), _l);
  final rBytes = _encodePoint(_scalarMult(_basePoint, r));

  final kHash = _sha512Bytes([rBytes, publicKey, message]);
  final k = _mod(_decodeLittleEndian(kHash), _l);
  final s = _mod(r + k * a, _l);
  final sBytes = _encodeLittleEndian(s, 32);

  final sig = Uint8List(64);
  sig.setRange(0, 32, rBytes);
  sig.setRange(32, 64, sBytes);
  return sig;
}

/// Parses a hex string into bytes (returns `null` if malformed).
Uint8List? hexToBytes(String hex) {
  final clean = hex.trim();
  if (clean.isEmpty || clean.length.isOdd) return null;
  if (!RegExp(r'^[0-9a-fA-F]+$').hasMatch(clean)) return null;
  final out = Uint8List(clean.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

/// Encodes bytes as lowercase hexadecimal.
String bytesToHex(Uint8List bytes) {
  final buf = StringBuffer();
  for (final b in bytes) {
    buf.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return buf.toString();
}
