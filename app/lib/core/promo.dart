// v0.3.4 promo-रिकॉर्डिंग (निदेशक के अपने खाते के लिए — विज्ञापन-वीडियो: 1080p, username-पट्टी नहीं, ALFA ब्रांडिंग)।
// पहचान: Google ईमेल (lower-case, trim) का SHA-256 एक allowlist में। ऐप में कोई सादा ईमेल नहीं — सिर्फ़ hash।
// दो स्रोत: (a) नीचे का constant, (b) Firestore `config/promo` का `h` (hash-सूची; signed-in पढ़ सकते, client कोई नहीं लिख सकता)।
import 'dart:convert';

import 'package:crypto/crypto.dart';

/// (a) built-in allowlist: निदेशक के दो Google खाते (सिर्फ़ hash)
const promoHashes = {
  '6843c04af5d47eaf089ea82366bbe7ec7036939e35b3df97e931e346f5011302',
  '0fa2a13ecd22ba48941b1bcb6c9d6e8d0e2970ab84fcdffe5fe8c8e39d9de8cc',
};

String emailHash(String email) => sha256.convert(utf8.encode(email.trim().toLowerCase())).toString();

/// [remote] = config/promo.h (null = पढ़ा नहीं / नहीं है)
bool promoAllowed(String? email, {Iterable<String>? remote}) {
  if (email == null || email.trim().isEmpty) return false;
  final h = emailHash(email);
  return promoHashes.contains(h) || (remote?.contains(h) ?? false);
}

/// Firestore doc → hash-सूची (ग़लत आकार = ख़ाली)
List<String> remotePromoHashes(Map<String, dynamic>? doc) {
  final h = doc?['h'];
  if (h is! List) return const [];
  return [for (final x in h) if (x is String && RegExp(r'^[0-9a-f]{64}$').hasMatch(x)) x];
}
