import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:otter_runtime/services/debian/openpgp.dart';

// A throwaway RSA key, made with gpg for these tests only: "Otter test key
// <test@example.invalid>", fingerprint 073F F08F FA71 4365 3FE5  C329 3C83
// 45CE FCFD D02E. Its private part signs fake mirrors' InRelease.

/// The test key's public keyring, as `gpg --export` wrote it.
final testKeys = readRsaKeys(
  base64.decode(
    'mQENBGslAPQBCADGdr8z9qys9Egm2uubLuckyPwC76duQ683Ru6SVnKPfqp6NnBspdh6'
    'K1Qq7sw+dRknoYfSwq1zzQDYUF7iFqm6L6/FHeCOZkynDA72MQUjBm/kQ37Muf0mBME+'
    'XFiQjP+v+tqECTRvWP7VGEkLBfNIKc8BPgacqEt5QyVCD/9OS+SXN69DtCv1du4Pf651'
    'ewq+7dVdret9XKxZSC6hZk6fK3D7sgxDDLSJRqz3aHDWqkQSzwtb4YHYpv4HZwZ3DsK/'
    'o/jHmJgZxzEmTdIYdAye2iYRqsyD+7gAp6WFyR4Dn9sxN3VACVzSaaEIGPBR8X6q+GyX'
    'c+h2AMlpIVu1qlkVABEBAAG0JU90dGVyIHRlc3Qga2V5IDx0ZXN0QGV4YW1wbGUuaW52'
    'YWxpZD6JAU4EEwEKADgWIQQHP/CP+nFDZT/lwyk8g0XO/P3QLgUCayUA9AIbAwULCQgH'
    'AgYVCgkICwIEFgIDAQIeAQIXgAAKCRA8g0XO/P3QLrR/B/9EMX1RA4L/UzWgpLnuA8CQ'
    'NeHvLTI8Ejb17+TP0ytMHhx5mvGoFuEkkWzvQMgAaUo32E4Is9uOpODpwnyuDi+nbSyP'
    'WBrd2Mu/zLZzsjqE/ba3To1dxy7+FjQDrKsYR1+QMcyol4B7nfW4xnBy0xhicxP99K1Y'
    'jLaUWW63soYx0JuqWAnwjHo49j7pNGG4RwsWHSHPhO4e4WEOh1HogD6n0JSAKj/H0q5I'
    '7uke5chNIsqnZI4t7fv2tSIVs0pPBajmxQw7sqUuF6HvN36hU5bjqwmzs4Wj3rIXNvVc'
    '5O9aNeLaFQtPh4BKnYlqkfPi4HDiezJ7kwGSuUpT1hqw2M69',
  ),
);

final _modulus = BigInt.parse(
  'c676bf33f6acacf44826daeb9b2ee724c8fc02efa76e43af3746ee9256728f7eaa7a36'
  '706ca5d87a2b542aeecc3e751927a187d2c2ad73cd00d8505ee216a9ba2fafc51de08e'
  '664ca70c0ef6310523066fe4437eccb9fd2604c13e5c58908cffaffada8409346f58fe'
  'd518490b05f34829cf013e069ca84b794325420fff4e4be49737af43b42bf576ee0f7f'
  'ae757b0abeedd55dadeb7d5cac59482ea1664e9f2b70fbb20c430cb48946acf76870d6'
  'aa4412cf0b5be181d8a6fe076706770ec2bfa3f8c7989819c731264dd218740c9eda26'
  '11aacc83fbb800a7a585c91e039fdb31377540095cd269a10818f051f17eaaf86c9773'
  'e87600c969215bb5aa5915',
  radix: 16,
);
final _private = BigInt.parse(
  '2561ebad058b4bfead72882cf5eb9545540848234d25d360f72808bb0ec68069eb019f'
  '2c79029a2e94e7c3387cc74cf642854618b86bc492ba54847b02da22f93b8f3fb15b81'
  '671a8c2294d4e1b1e6818964f523b6bb57c82800205773a532b1dcbb831a78c3642fde'
  'bc53d93a56d216e72d233e442f90f1ba731fdafc396a4d42cfe1dbe7bbc73b1afb813f'
  'a8c1bea30ec205110a506200766dfe6558d1a7c451a9bb333adc8b6bcb25b55be2979f'
  '74e1f814af7d9322ee74309c671381b8e8e7f9ca700744ecabac7832f1bb4cc71aebb0'
  '8f5769a0cac2f61ed60ca1a7e2d7d6806d29ba3f2bbb0667c2e81acbf2f4ad508f7e85'
  '7cd24c75bc370be8b94e87',
  radix: 16,
);

/// [text] clearsigned with the test key over SHA-256, as gpg does.
String clearsign(String text) {
  final lines = const LineSplitter().convert(text);
  final canonical = utf8.encode(
    lines.map((line) => line.replaceFirst(RegExp(r'[ \t]+$'), '')).join('\r\n'),
  );
  final fingerprint = testKeys.single.fingerprint;
  final hashed = [
    5, 2, 0x6b, 0x25, 0x00, 0xf4, // created 2026-12-18
    22, 33, 4, ...fingerprint, // issuer fingerprint
  ];
  final head = [
    4,
    1,
    1,
    8,
    hashed.length >> 8,
    hashed.length & 0xff,
    ...hashed,
  ];
  final digest = sha256.convert([
    ...canonical,
    ...head,
    0x04,
    0xff,
    0,
    0,
    head.length >> 8,
    head.length & 0xff,
  ]).bytes;
  const info = [
    0x30, 0x31, 0x30, 0x0d, 0x06, 0x09, 0x60, 0x86, 0x48, 0x01, 0x65, //
    0x03, 0x04, 0x02, 0x01, 0x05, 0x00, 0x04, 0x20,
  ];
  const length = 256;
  final encoded = [
    0,
    1,
    for (var i = 0; i < length - info.length - digest.length - 3; i++) 0xff,
    0,
    ...info,
    ...digest,
  ];
  var message = BigInt.zero;
  for (final byte in encoded) {
    message = message << 8 | BigInt.from(byte);
  }
  final signature = message.modPow(_private, _modulus);
  final bits = signature.bitLength;
  final bytes = Uint8List((bits + 7) >> 3);
  var rest = signature;
  for (var i = bytes.length - 1; i >= 0; i--) {
    bytes[i] = (rest & BigInt.from(0xff)).toInt();
    rest >>= 8;
  }
  final body = [
    ...head,
    0,
    0,
    digest[0],
    digest[1],
    bits >> 8,
    bits & 0xff,
    ...bytes,
  ];
  // A new-format signature packet, with a two-byte length.
  final packet = [
    0xc2,
    ((body.length - 192) >> 8) + 192,
    (body.length - 192) & 0xff,
    ...body,
  ];
  final armored = base64.encode(packet);
  return [
    '-----BEGIN PGP SIGNED MESSAGE-----',
    'Hash: SHA256',
    '',
    for (final line in lines) line.startsWith('-') ? '- $line' : line,
    '-----BEGIN PGP SIGNATURE-----',
    '',
    for (var i = 0; i < armored.length; i += 64)
      armored.substring(i, i + 64 > armored.length ? armored.length : i + 64),
    '-----END PGP SIGNATURE-----',
    '',
  ].join('\n');
}
