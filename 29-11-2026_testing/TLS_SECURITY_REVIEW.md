# TLS SECURITY REVIEW & TRUST MODEL DECISION RECORD

**Package:** `like` v2.6.1 (`69b5f77` + Phase 4–6)  
**Scope:** [like_ssl_io.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/client/like_ssl_io.dart) & [like_ssl_stub.dart](file:///home/ja5p3r/Projects/packages/like/lib/src/client/like_ssl_stub.dart)  
**Updated:** `2026-11-29` (`EXEC-NET-0015`)

---

## 1. Ten-Point Independent TLS Security Assessment

| # | Security Question | Finding | Verification / Status |
|---|---|---|---|
| 1 | **Hostname / SAN validation when pin matches** | Enforced via `_matchesHostname(cert, host)` parsing X.509 DER SubjectAlternativeName (`2.5.29.17` `dNSName` & `iPAddress`, including RFC 6125 single-label wildcard) with `CN=` fallback when no SAN extension exists. Matching SHA-256 on wrong host (`localhost` vs `IP:127.0.0.1`) is rejected. | **VERIFIED** (`TC-NET-0047`) |
| 2 | **Certificate validity dates** | Explicitly checks `now.isBefore(cert.startValidity) \|\| now.isAfter(cert.endValidity)` and rejects expired certs (tested with `2020-01-01..2020-01-02` expired cert even when pin matches). | **VERIFIED** (`TC-NET-0047`) |
| 3 | **Chain validation vs pin validation** | `SecurityContext(withTrustedRoots: false)` ensures `badCertificateCallback` runs for every TLS handshake so OS/rogue CAs cannot bypass `sslCertSha256` pinning (`BUG-NET-0003`). | **VERIFIED (INTENDED TRUST MODEL)** |
| 4 | **Intermediate CA vs leaf certificates** | `badCertificateCallback` receives only the leaf `X509Certificate`; intermediate CA pinning is unsupported (leaf DER SHA-256 pinning only). | **DOCUMENTED LIMITATION** |
| 5 | **Mismatched fingerprint rejection** | Any cert whose lowercase colon-separated SHA-256 DER digest is not in `_parsePins(effectiveSha)` returns `false` (`HandshakeException`). | **VERIFIED** (`TC-NET-0047`) |
| 6 | **Missing / malformed / empty fingerprints** | Malformed pins fail closed (`false`). Empty pin (`''`) with `verifySSL: true` uses OS trust store and returns `kDebugMode` for untrusted certs (blocks in release). | **VERIFIED** (`TC-NET-0047`) |
| 7 | **`verifySSL: false` behavior** | Uses default `HttpClient()` and returns `true` in `badCertificateCallback` (debug/local dev only). | **VERIFIED** (`TC-NET-0047`) |
| 8 | **Cross-platform consistency** | IO platforms enforce `like_ssl_io.dart`; Web uses `like_ssl_stub.dart` (no-op; browser enforces CA TLS). | **VERIFIED** (`TC-NET-0049`) |
| 9 | **Certificate rotation / backup pins** | `sslCertSha256` supports comma-separated active/backup pins (`pin1, pin2`) for zero-downtime rotation, backward-compatible with single-pin `String`. | **VERIFIED** (`TC-NET-0047`) |
| 10 | **Zone override trust boundary** | `Zone.current[#verifySSL]` and `Zone.current[#sslCertSha256]` can override client defaults within a Dart `Zone`; untrusted code must not control parent Zone values. | **DOCUMENTED TRUST BOUNDARY** |
