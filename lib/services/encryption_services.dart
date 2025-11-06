// lib/services/encryption_service.dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:uuid/uuid.dart';

final _uuid = Uuid();

class WrappedKey {
  final String recipientId;
  final String ephemeralPublicKeyBase64;
  final String encryptedKeyBase64;
  final String nonceBase64; // for AES-GCM wrapping

  WrappedKey({
    required this.recipientId,
    required this.ephemeralPublicKeyBase64,
    required this.encryptedKeyBase64,
    required this.nonceBase64,
  });

  Map<String, dynamic> toJson() => {
        'recipientId': recipientId,
        'ephemeral': ephemeralPublicKeyBase64,
        'encryptedKey': encryptedKeyBase64,
        'nonce': nonceBase64,
      };
}

class EncryptionService {
  final algorithmX25519 = X25519();
  final algorithmAesGcm = AesGcm.with256bits();

  /// Generate a random AES-256 key (32 bytes)
  Future<SecretKey> generateAesKey() async {
    final random = algorithmAesGcm.newSecretKey(); // 256-bit
    return random;
  }

  /// Encrypt payload bytes with AES-GCM. Returns base64 ciphertext + nonce
  Future<Map<String, String>> encryptPayload(Uint8List payload, SecretKey aesKey) async {
    final nonce = _randomBytes(12);
    final secretBox = await algorithmAesGcm.encrypt(
      payload,
      secretKey: aesKey,
      nonce: nonce,
      associatedData: utf8.encode('her_safe_space_payload'),
    );

    return {
      'ciphertextBase64': base64Encode(secretBox.cipherText),
      'nonceBase64': base64Encode(nonce),
      'tagBase64': base64Encode(secretBox.mac.bytes),
    };
  }

  /// Wrap AES key for a recipient whose X25519 public key (raw bytes base64) is known.
  /// Returns WrappedKey containing ephemeral public key and AES key ciphertext.
  Future<WrappedKey> wrapAesKeyForRecipient({
    required SecretKey aesKey,
    required String recipientId,
    required String recipientPublicKeyBase64, // raw PK bytes base64
  }) async {
    // decode recipient public key bytes
    final recipientPubBytes = base64Decode(recipientPublicKeyBase64);

    // Create ephemeral key pair
    final ephemeralKeyPair = await algorithmX25519.newKeyPair();
    final ephemeralPublicKey = await ephemeralKeyPair.extractPublicKey();
    final ephemeralPubBytes = ephemeralPublicKey.bytes;

    // Perform ECDH: ephemeral private key + recipient public key -> shared secret
    final sharedSecret = await algorithmX25519.sharedSecretKey(
      keyPair: ephemeralKeyPair,
      remotePublicKey: SimplePublicKey(recipientPubBytes, type: KeyPairType.x25519),
    );

    // Derive a symmetric key from shared secret using HKDF
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final derivedKey = await hkdf.deriveKey(
      secretKey: sharedSecret,
      info: utf8.encode('her_safe_space_key_wrap'),
      salt: Uint8List.fromList([0, 1, 2, 3]), // optional salt; in real system use meaningful salt
    );

    // Now export AES key (raw bytes) and encrypt it with derivedKey via AES-GCM
    final aesKeyBytes = await aesKey.extractBytes();
    final nonce = _randomBytes(12);
    final aesGcm = AesGcm.with256bits();
    final secretBox = await aesGcm.encrypt(
      aesKeyBytes,
      secretKey: derivedKey,
      nonce: nonce,
    );

    return WrappedKey(
      recipientId: recipientId,
      ephemeralPublicKeyBase64: base64Encode(ephemeralPubBytes),
      encryptedKeyBase64: base64Encode(secretBox.cipherText),
      nonceBase64: base64Encode(nonce),
    );
  }

  /// Helper random bytes
  Uint8List _randomBytes(int len) {
    final rnd = Cryptography.instance.newRandom();
    // Cryptography random is asynchronous; but the package provides helper
    // For simplicity, use SecureRandom via Dart's Random.secure wrapped here:
    final bytes = Uint8List(len);
    final r = SecureRandom(len);
    return r.bytes;
  }
}

/// Simple helper class for random bytes (fallback)
class SecureRandom {
  final int length;
  SecureRandom(this.length);

  Uint8List get bytes {
    final rnd = _random;
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = rnd.nextInt(256);
    }
    return out;
  }

  // Dart's Random.secure may be platform-dependent; this is a best-effort.
  // For production, use platform-secure RNG.
  static final _random = (SecureRandom._randFactory())();

  SecureRandom._internal(this.length);

  static Random _randFactory() {
    try {
      return Random.secure();
    } catch (_) {
      return Random();
    }
  }
}
