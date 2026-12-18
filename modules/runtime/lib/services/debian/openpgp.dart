// Checks the OpenPGP signature on a clearsigned document, such as Debian's
// `InRelease`, against RSA keys Otter carries (RFC 4880).
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// An RSA public key, or subkey, from an OpenPGP keyring.
class OpenPgpRsaKey {
  const OpenPgpRsaKey(this.modulus, this.exponent, this.fingerprint);

  final BigInt modulus;
  final BigInt exponent;

  /// The version 4 fingerprint: SHA-1 of the key packet.
  final Uint8List fingerprint;

  /// The last 8 bytes of the fingerprint, which signatures also name.
  Uint8List get keyId => Uint8List.sublistView(fingerprint, 12);
}

/// The RSA keys and subkeys in a binary [keyring], without looking at its
/// certifications: the keyring itself is what's trusted.
List<OpenPgpRsaKey> readRsaKeys(List<int> keyring) {
  final keys = <OpenPgpRsaKey>[];
  for (final (tag, body) in _packets(Uint8List.fromList(keyring))) {
    // Public keys and public subkeys, version 4, RSA (sign-only or not).
    if (tag != 6 && tag != 14) continue;
    if (body.length < 6 || body[0] != 4) continue;
    if (body[5] != 1 && body[5] != 3) continue;
    final reader = _Reader(body, 6);
    final modulus = reader.mpi();
    final exponent = reader.mpi();
    if (modulus == null || exponent == null) continue;
    final framed = [0x99, body.length >> 8, body.length & 0xff, ...body];
    keys.add(
      OpenPgpRsaKey(
        modulus,
        exponent,
        Uint8List.fromList(sha1.convert(framed).bytes),
      ),
    );
  }
  return keys;
}

/// Whether one of the signatures on the clearsigned [document] is good and
/// made by one of [keys]. Signatures by other keys, or with algorithms
/// other than RSA over SHA-256 or SHA-512, are passed over.
bool verifyClearsigned(String document, List<OpenPgpRsaKey> keys) {
  final parts = _clearsigned(document);
  if (parts == null) return false;
  final (text, signature) = parts;
  for (final (tag, body) in _packets(signature)) {
    if (tag == 2 && _verify(text, body, keys)) return true;
  }
  return false;
}

const _beginText = '-----BEGIN PGP SIGNED MESSAGE-----';
const _beginSignature = '-----BEGIN PGP SIGNATURE-----';
const _endSignature = '-----END PGP SIGNATURE-----';

/// The canonical signed text (RFC 4880 7.1: dash escapes removed, trailing
/// spaces and tabs cut, lines joined by CR LF) and the signature's bytes.
(Uint8List, Uint8List)? _clearsigned(String document) {
  final lines = const LineSplitter().convert(document);
  var at = lines.indexWhere((line) => line.trimRight() == _beginText);
  if (at < 0) return null;
  // Armor headers, such as "Hash: SHA256", end at the first empty line.
  at++;
  while (at < lines.length && lines[at].trim().isNotEmpty) {
    at++;
  }
  at++;
  final text = <String>[];
  while (at < lines.length && lines[at].trimRight() != _beginSignature) {
    final line = lines[at++];
    final unescaped = line.startsWith('- ') ? line.substring(2) : line;
    text.add(unescaped.replaceFirst(RegExp(r'[ \t]+$'), ''));
  }
  if (at >= lines.length) return null;
  // The signature's own armor headers, then base64 up to the checksum.
  at++;
  while (at < lines.length && lines[at].trim().isNotEmpty) {
    at++;
  }
  final base64Text = StringBuffer();
  for (at++; at < lines.length; at++) {
    final line = lines[at].trim();
    if (line.startsWith('=') || line == _endSignature) break;
    base64Text.write(line);
  }
  try {
    return (
      Uint8List.fromList(utf8.encode(text.join('\r\n'))),
      base64.decode(base64Text.toString()),
    );
  } on FormatException {
    return null;
  }
}

bool _verify(Uint8List text, Uint8List body, List<OpenPgpRsaKey> keys) {
  // Version 4, a signature of canonical text (type 1) or of binary data
  // (type 0), by RSA.
  if (body.length < 6 || body[0] != 4) return false;
  if (body[1] != 0 && body[1] != 1) return false;
  if (body[2] != 1 && body[2] != 3) return false;
  final hash = switch (body[3]) {
    8 => sha256,
    10 => sha512,
    _ => null,
  };
  if (hash == null) return false;
  final hashedLength = body[4] << 8 | body[5];
  final hashedEnd = 6 + hashedLength;
  if (body.length < hashedEnd + 2) return false;
  final hashed = Uint8List.sublistView(body, 6, hashedEnd);
  final unhashedLength = body[hashedEnd] << 8 | body[hashedEnd + 1];
  final unhashedEnd = hashedEnd + 2 + unhashedLength;
  if (body.length < unhashedEnd + 2) return false;
  final unhashed = Uint8List.sublistView(body, hashedEnd + 2, unhashedEnd);

  // Who signed: the issuer's fingerprint, or its key id.
  final issuers = [..._issuers(hashed), ..._issuers(unhashed)];
  final candidates = keys.where(
    (key) => issuers.any(
      (issuer) => _endsWith(key.fingerprint, issuer) && issuer.length >= 8,
    ),
  );
  if (candidates.isEmpty) return false;

  // The digest covers the text, the signature's hashed part, and a
  // trailer giving that part's length.
  final trailerLength = hashedEnd;
  final digest = hash.convert([
    ...text,
    ...Uint8List.sublistView(body, 0, hashedEnd),
    0x04,
    0xff,
    trailerLength >> 24 & 0xff,
    trailerLength >> 16 & 0xff,
    trailerLength >> 8 & 0xff,
    trailerLength & 0xff,
  ]).bytes;
  // The left 16 bits of the digest, stored in the clear.
  final left = unhashedEnd;
  if (body[left] != digest[0] || body[left + 1] != digest[1]) return false;
  final signature = _Reader(body, left + 2).mpi();
  if (signature == null) return false;
  final prefix = hash == sha256 ? _sha256Info : _sha512Info;
  for (final key in candidates) {
    final length = (key.modulus.bitLength + 7) >> 3;
    final expected = _emsa(length, prefix, digest);
    if (expected == null) continue;
    final opened = _bytes(signature.modPow(key.exponent, key.modulus), length);
    if (_same(opened, expected)) return true;
  }
  return false;
}

/// Issuer key ids (subpacket 16) and fingerprints (subpacket 33).
Iterable<Uint8List> _issuers(Uint8List subpackets) sync* {
  var at = 0;
  while (at < subpackets.length) {
    final first = subpackets[at];
    int length;
    if (first < 192) {
      length = first;
      at += 1;
    } else if (first < 255) {
      if (at + 1 >= subpackets.length) return;
      length = ((first - 192) << 8) + subpackets[at + 1] + 192;
      at += 2;
    } else {
      if (at + 4 >= subpackets.length) return;
      length = ByteData.sublistView(subpackets, at + 1, at + 5).getUint32(0);
      at += 5;
    }
    if (length == 0 || at + length > subpackets.length) return;
    final type = subpackets[at] & 0x7f;
    final data = Uint8List.sublistView(subpackets, at + 1, at + length);
    if (type == 16 && data.length == 8) yield data;
    // A version 4 fingerprint follows its version byte.
    if (type == 33 && data.length == 21 && data[0] == 4) {
      yield Uint8List.sublistView(data, 1);
    }
    at += length;
  }
}

/// EMSA-PKCS1-v1_5 (RFC 8017 9.2) for a [length]-byte modulus.
Uint8List? _emsa(int length, List<int> prefix, List<int> digest) {
  final info = [...prefix, ...digest];
  final padding = length - info.length - 3;
  if (padding < 8) return null;
  return Uint8List.fromList([
    0,
    1,
    for (var i = 0; i < padding; i++) 0xff,
    0,
    ...info,
  ]);
}

const _sha256Info = [
  0x30, 0x31, 0x30, 0x0d, 0x06, 0x09, 0x60, 0x86, 0x48, 0x01, 0x65, //
  0x03, 0x04, 0x02, 0x01, 0x05, 0x00, 0x04, 0x20,
];
const _sha512Info = [
  0x30, 0x51, 0x30, 0x0d, 0x06, 0x09, 0x60, 0x86, 0x48, 0x01, 0x65, //
  0x03, 0x04, 0x02, 0x03, 0x05, 0x00, 0x04, 0x40,
];

/// [value] as [length] big-endian bytes.
Uint8List _bytes(BigInt value, int length) {
  final out = Uint8List(length);
  var rest = value;
  final byte = BigInt.from(0xff);
  for (var i = length - 1; i >= 0 && rest > BigInt.zero; i--) {
    out[i] = (rest & byte).toInt();
    rest = rest >> 8;
  }
  return out;
}

bool _same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a[i] ^ b[i];
  }
  return difference == 0;
}

bool _endsWith(List<int> whole, List<int> end) {
  if (end.length > whole.length) return false;
  final start = whole.length - end.length;
  for (var i = 0; i < end.length; i++) {
    if (whole[start + i] != end[i]) return false;
  }
  return true;
}

/// The packets in [data], as (tag, body), old and new format alike;
/// stops at anything malformed.
Iterable<(int, Uint8List)> _packets(Uint8List data) sync* {
  var at = 0;
  while (at < data.length) {
    final header = data[at++];
    if (header & 0x80 == 0) return;
    int tag;
    int length;
    if (header & 0x40 != 0) {
      tag = header & 0x3f;
      if (at >= data.length) return;
      final first = data[at++];
      if (first < 192) {
        length = first;
      } else if (first < 224) {
        if (at >= data.length) return;
        length = ((first - 192) << 8) + data[at++] + 192;
      } else if (first == 255) {
        if (at + 4 > data.length) return;
        length = ByteData.sublistView(data, at, at + 4).getUint32(0);
        at += 4;
      } else {
        // Partial lengths are for streamed data, not keys or signatures.
        return;
      }
    } else {
      tag = header >> 2 & 0x0f;
      final size = switch (header & 3) {
        0 => 1,
        1 => 2,
        2 => 4,
        _ => 0,
      };
      if (size == 0 || at + size > data.length) return;
      length = 0;
      for (var i = 0; i < size; i++) {
        length = length << 8 | data[at++];
      }
    }
    if (at + length > data.length) return;
    yield (tag, Uint8List.sublistView(data, at, at + length));
    at += length;
  }
}

/// Reads multiprecision integers from a packet.
class _Reader {
  _Reader(this.data, this.at);
  final Uint8List data;
  int at;

  BigInt? mpi() {
    if (at + 2 > data.length) return null;
    final bits = data[at] << 8 | data[at + 1];
    final length = (bits + 7) >> 3;
    at += 2;
    if (at + length > data.length) return null;
    var value = BigInt.zero;
    for (var i = 0; i < length; i++) {
      value = value << 8 | BigInt.from(data[at + i]);
    }
    at += length;
    return value;
  }
}
