import 'dart:typed_data';

import 'stringguard_flutter_platform_interface.dart';

export 'stringguard_flutter_platform_interface.dart' show GuardReport, AttestationResult;
export 'src/session.dart' show StringGuardClient, SessionResult, StringGuardHttpException;

class StringguardFlutter {
  Future<GuardReport> guardReport({bool rootIsSuspicious = false}) =>
      StringguardFlutterPlatform.instance.guardReport(rootIsSuspicious: rootIsSuspicious);

  Future<AttestationResult> attest({required Uint8List nonce, required String tenantId}) =>
      StringguardFlutterPlatform.instance.attest(nonce: nonce, tenantId: tenantId);

  Future<Uint8List?> signRequest({
    required String tenantId,
    required String sessionToken,
    required String method,
    required String path,
    required Uint8List bodySha256,
    required int timestampMs,
    required Uint8List requestNonce,
  }) =>
      StringguardFlutterPlatform.instance.signRequest(
        tenantId: tenantId,
        sessionToken: sessionToken,
        method: method,
        path: path,
        bodySha256: bodySha256,
        timestampMs: timestampMs,
        requestNonce: requestNonce,
      );

  Future<Uint8List?> signDeviceProof({
    required String tenantId,
    required String audience,
    required Uint8List nonce,
  }) =>
      StringguardFlutterPlatform.instance.signDeviceProof(tenantId: tenantId, audience: audience, nonce: nonce);

  Future<void> deleteDeviceKey({required String tenantId}) =>
      StringguardFlutterPlatform.instance.deleteDeviceKey(tenantId: tenantId);
}
