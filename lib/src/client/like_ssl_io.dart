import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';

/// Native (mobile/desktop) implementation of SSL configuration.
///
/// Uses [IOHttpClientAdapter] to configure SSL pinning and certificate
/// validation on the underlying [HttpClient].
///
/// [sslCertSha256] accepts a single lowercase/uppercase colon-separated SHA-256
/// leaf DER fingerprint or a comma-separated list of active/backup pins for
/// zero-downtime certificate rotation.
void setupSSL(
  Dio dio, {
  required bool verifySSL,
  required String sslCertSha256,
}) {
  // Pre-parse client-level pins once so handshakes without a Zone override
  // resolve pins in O(1) without re-splitting or allocating a new Set.
  final defaultPins = _parsePins(sslCertSha256);

  (dio.httpClientAdapter as IOHttpClientAdapter).createHttpClient = () {
    // Resolve request-scoped overrides from Zone, falling back to client-level defaults.
    final bool initVerifySSL = Zone.current[#verifySSL] as bool? ?? verifySSL;
    final String? zoneInitSha = Zone.current[#sslCertSha256] as String?;
    final initPins =
        (zoneInitSha == null || zoneInitSha == sslCertSha256)
            ? defaultPins
            : _parsePins(zoneInitSha);

    // When certificate pinning is active, use an empty SecurityContext so
    // badCertificateCallback is ALWAYS invoked — preventing OS/CA-trusted
    // certificates from silently bypassing SHA-256 pin verification (BUG-NET-0003).
    final client = (initVerifySSL && initPins.isNotEmpty)
        ? HttpClient(context: SecurityContext(withTrustedRoots: false))
        : HttpClient();

    client.badCertificateCallback = (cert, host, port) {
      final bool effectiveVerifySSL =
          Zone.current[#verifySSL] as bool? ?? verifySSL;
      if (!effectiveVerifySSL) {
        return true; // SSL verification explicitly disabled
      }

      final String? zoneSha = Zone.current[#sslCertSha256] as String?;
      final pins =
          (zoneSha == null || zoneSha == sslCertSha256)
              ? defaultPins
              : _parsePins(zoneSha);
      // No pin provided: allow in debug, block in release
      if (pins.isEmpty) return kDebugMode;

      // Reject expired or not-yet-valid certificates even when pinned.
      final now = DateTime.now();
      if (now.isBefore(cert.startValidity) || now.isAfter(cert.endValidity)) {
        return false;
      }

      // Enforce hostname / SAN verification even when a pin matches.
      if (!_matchesHostname(cert, host)) {
        return false;
      }

      final certSha256 = _formatColonHex(sha256.convert(cert.der).bytes);
      return pins.contains(certSha256);
    };
    return client;
  };
}

const String _hexDigits = '0123456789abcdef';

String _formatColonHex(List<int> bytes) {
  final buffer = StringBuffer();
  for (var i = 0; i < bytes.length; i++) {
    if (i > 0) buffer.write(':');
    final b = bytes[i];
    buffer.write(_hexDigits[(b >> 4) & 0x0F]);
    buffer.write(_hexDigits[b & 0x0F]);
  }
  return buffer.toString();
}

Set<String> _parsePins(String raw) {
  return raw
      .split(',')
      .map((s) => s.trim().toLowerCase())
      .where((s) => s.isNotEmpty)
      .toSet();
}

final RegExp _cnRegex = RegExp(
  r'(?:^|[/,])\s*CN\s*=\s*([^/,]+)',
  caseSensitive: false,
);

/// Verifies [host] against X.509 SubjectAlternativeName (`2.5.29.17`) entries
/// in [cert.der], falling back to the `CN=` in [cert.subject] when no SAN
/// extension is present (RFC 6125).
bool _matchesHostname(X509Certificate cert, String host) {
  final normalizedHost = host.trim().toLowerCase();
  if (normalizedHost.isEmpty) return false;

  final san = _extractSanNames(cert.der);
  if (san.dnsNames.isNotEmpty || san.ipAddresses.isNotEmpty) {
    final hostIp = InternetAddress.tryParse(normalizedHost);
    if (hostIp != null) {
      return san.ipAddresses.any((ip) => ip == hostIp);
    }
    return san.dnsNames.any(
      (pattern) => _matchDnsPattern(pattern, normalizedHost),
    );
  }

  // Fallback to CN in cert.subject only when no SAN extension is present.
  final cnMatch = _cnRegex.firstMatch(cert.subject);
  final cn = cnMatch?.group(1)?.trim().toLowerCase();
  if (cn == null || cn.isEmpty) return false;

  final hostIp = InternetAddress.tryParse(normalizedHost);
  final cnIp = InternetAddress.tryParse(cn);
  if (hostIp != null && cnIp != null) {
    return hostIp == cnIp;
  }
  return _matchDnsPattern(cn, normalizedHost);
}

bool _matchDnsPattern(String pattern, String host) {
  final p = pattern.trim().toLowerCase();
  if (p == host) return true;
  if (p.startsWith('*.') && !p.substring(2).contains('*')) {
    final suffix = p.substring(1); // '.example.com'
    if (!host.endsWith(suffix)) return false;
    final prefix = host.substring(0, host.length - suffix.length);
    return prefix.isNotEmpty && !prefix.contains('.');
  }
  return false;
}

({List<String> dnsNames, List<InternetAddress> ipAddresses}) _extractSanNames(
  Uint8List der,
) {
  final dnsNames = <String>[];
  final ipAddresses = <InternetAddress>[];
  // OID 2.5.29.17 (id-ce-subjectAltName): 06 03 55 1D 11
  const oidLength = 5;
  final limit = der.length - oidLength;

  for (var i = 0; i <= limit; i++) {
    if (der[i] != 0x06 ||
        der[i + 1] != 0x03 ||
        der[i + 2] != 0x55 ||
        der[i + 3] != 0x1D ||
        der[i + 4] != 0x11) {
      continue;
    }

    var cursor = i + oidLength;
    // Skip optional critical BOOLEAN (01 01 FF/00)
    if (cursor + 2 < der.length && der[cursor] == 0x01) {
      final boolLen = der[cursor + 1];
      cursor += 2 + boolLen;
    }
    // Expect extnValue OCTET STRING (0x04)
    if (cursor >= der.length || der[cursor] != 0x04) continue;
    final outer = _readAsn1Length(der, cursor + 1);
    if (outer == null) continue;
    final seqStart = outer.contentStart;
    final seqEnd = seqStart + outer.length;
    if (seqEnd > der.length || seqStart >= seqEnd || der[seqStart] != 0x30) {
      continue;
    }
    final inner = _readAsn1Length(der, seqStart + 1);
    if (inner == null) continue;

    var pos = inner.contentStart;
    final end = (pos + inner.length).clamp(0, der.length);
    while (pos < end) {
      final tag = der[pos];
      final lenInfo = _readAsn1Length(der, pos + 1);
      if (lenInfo == null) break;
      final valStart = lenInfo.contentStart;
      final valEnd = valStart + lenInfo.length;
      if (valEnd > end) break;

      if (tag == 0x82) {
        // dNSName [2] IA5String
        dnsNames.add(
          ascii.decode(der.sublist(valStart, valEnd), allowInvalid: true),
        );
      } else if (tag == 0x87) {
        // iPAddress [7] OCTET STRING (4 or 16 bytes)
        final rawIp = der.sublist(valStart, valEnd);
        if (rawIp.length == 4 || rawIp.length == 16) {
          try {
            ipAddresses.add(InternetAddress.fromRawAddress(rawIp));
          } catch (_) {}
        }
      }
      pos = valEnd;
    }
    break;
  }

  return (dnsNames: dnsNames, ipAddresses: ipAddresses);
}

({int length, int contentStart})? _readAsn1Length(Uint8List data, int offset) {
  if (offset >= data.length) return null;
  final first = data[offset];
  if ((first & 0x80) == 0) {
    return (length: first, contentStart: offset + 1);
  }
  final numBytes = first & 0x7F;
  if (numBytes == 0 || numBytes > 4 || offset + 1 + numBytes > data.length) {
    return null;
  }
  var len = 0;
  for (var i = 0; i < numBytes; i++) {
    len = (len << 8) | data[offset + 1 + i];
  }
  return (length: len, contentStart: offset + 1 + numBytes);
}
