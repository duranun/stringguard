import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../stringguard_flutter_platform_interface.dart';

class SessionResult {
  final String decision;
  final String? sessionToken;
  final String? tier;
  final List<String> reasons;

  const SessionResult({
    required this.decision,
    this.sessionToken,
    this.tier,
    this.reasons = const [],
  });

  bool get allowed => sessionToken != null && decision != 'DENY';

  @override
  String toString() => 'SessionResult(decision=$decision, tier=$tier, '
      'hasToken=${sessionToken != null}, reasons=$reasons)';
}

class StringGuardHttpException implements Exception {
  final String path;
  final int status;
  final String body;
  StringGuardHttpException(this.path, this.status, this.body);
  @override
  String toString() => 'StringGuard HTTP $status on $path: $body';
}

class StringGuardClient {
  StringGuardClient({
    required this.baseUrl,
    required this.licenseToken,
    required this.tenantId,
    http.Client? httpClient,
    StringguardFlutterPlatform? platform,
  })  : _http = httpClient ?? http.Client(),
        _platform = platform ?? StringguardFlutterPlatform.instance;

  final String baseUrl;
  final String licenseToken;
  final String tenantId;
  final http.Client _http;
  final StringguardFlutterPlatform _platform;
  final _rng = Random.secure();

  Future<SessionResult> establishSession({
    required String deviceId,
    String? platform,
  }) async {
    platform ??= _currentPlatform;
    final nonceB64 = await _challenge(platform);

    final att = await _platform.attest(nonce: base64Decode(nonceB64), tenantId: tenantId);
    final g = await _platform.guardReport();

    return _session(await _postJson('/attest/verify', {
      'licenseToken': licenseToken,
      'platform': platform,
      'nonce': nonceB64,
      'attestationChain': att.derChain.map(base64Encode).toList(),
      if (att.isAppAttest)
        'appleAttestation': {
          'keyId': att.keyId,
          'attestationObject': base64Encode(att.attestationObject!),
        },
      'integrity': _integrity(deviceId, g),
    }));
  }

  Future<SessionResult> refreshSession({
    required String deviceId,
    String? platform,
  }) async {
    platform ??= _currentPlatform;
    final nonceB64 = await _challenge(platform);
    final nonce = base64Decode(nonceB64);

    final proof = await _platform.signDeviceProof(
      tenantId: tenantId,
      audience: _licenceId(),
      nonce: nonce,
    );
    final chain = platform == 'ios' ? const <Uint8List>[] : await _platform.deviceChain(tenantId: tenantId);
    if (proof == null || chain == null || (platform != 'ios' && chain.isEmpty)) {
      return establishSession(deviceId: deviceId, platform: platform);
    }

    final g = await _platform.guardReport();
    final result = _session(await _postJson('/attest/prove', {
      'licenseToken': licenseToken,
      'platform': platform,
      'nonce': nonceB64,
      'attestationChain': chain.map(base64Encode).toList(),
      'proofSignature': platform == 'ios' ? '' : base64Encode(proof),
      if (platform == 'ios') 'appleAssertion': base64Encode(proof),
      'integrity': _integrity(deviceId, g),
    }));
    if (result.decision == 'DENY') return establishSession(deviceId: deviceId, platform: platform);
    return result;
  }

  Future<Map<String, Object?>?> signedRequest({
    required String sessionToken,
    required String method,
    required String path,
    required Uint8List body,
  }) async {
    final bodySha = Uint8List.fromList(sha256.convert(body).bytes);
    final ts = DateTime.now().millisecondsSinceEpoch;
    final nonce = _nonce(16);
    final sig = await _platform.signRequest(
      tenantId: tenantId,
      sessionToken: sessionToken,
      method: method,
      path: path,
      bodySha256: bodySha,
      timestampMs: ts,
      requestNonce: nonce,
    );
    if (sig == null) return null;
    return {
      'sessionToken': sessionToken,
      'method': method,
      'path': path,
      'bodySha256': base64Encode(bodySha),
      'timestamp': ts,
      'requestNonce': base64Encode(nonce),
      'signature': base64Encode(sig),
    };
  }

  void close() => _http.close();

  static String get _currentPlatform => defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

  Future<String> _challenge(String platform) async {
    final ch = await _postJson('/attest/challenge', {
      'licenseToken': licenseToken,
      'platform': platform,
    });
    return ch['nonce'] as String;
  }

  Map<String, Object?> _integrity(String deviceId, GuardReport g) => {
        'packageName': '',
        'deviceId': deviceId,
        'debuggerAttached': g.debuggerAttached,
        'rootDetected': g.rootDetected,
        'hookingDetected': g.hookingDetected,
        'ts': DateTime.now().millisecondsSinceEpoch,
      };

  SessionResult _session(Map<String, Object?> body) => SessionResult(
        decision: body['decision'] as String? ?? 'DENY',
        sessionToken: body['sessionToken'] as String?,
        tier: body['tier'] as String?,
        reasons: ((body['reasons'] as List?) ?? const []).cast<String>(),
      );

  String _licenceId() {
    final payload = licenseToken.split('.').first;
    final fields = utf8.decode(base64Url.decode(base64Url.normalize(payload))).split('|');
    if (fields.length < 2) throw const FormatException('malformed licence token');
    return utf8.decode(base64Url.decode(base64Url.normalize(fields[1])));
  }

  Uint8List _nonce(int n) => Uint8List.fromList(List<int>.generate(n, (_) => _rng.nextInt(256)));

  Future<Map<String, Object?>> _postJson(String path, Map<String, Object?> body) async {
    final resp = await _http.post(
      Uri.parse('$baseUrl$path'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode(body),
    );
    if (resp.statusCode ~/ 100 != 2) {
      throw StringGuardHttpException(path, resp.statusCode, resp.body);
    }
    return jsonDecode(resp.body) as Map<String, Object?>;
  }
}
