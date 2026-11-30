import Flutter
import StringGuard
import UIKit

public class StringguardFlutterPlugin: NSObject, FlutterPlugin {
  private static let keyIdPrefix = "com.stringguard.appattest.keyId."

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "stringguard_flutter", binaryMessenger: registrar.messenger())
    let instance = StringguardFlutterPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  private func args(_ call: FlutterMethodCall) -> [String: Any] {
    call.arguments as? [String: Any] ?? [:]
  }

  private func data(_ value: Any?) -> Data? {
    if let typed = value as? FlutterStandardTypedData { return typed.data }
    if let bytes = value as? [UInt8] { return Data(bytes) }
    return nil
  }

  private func storedKeyId(_ tenantId: String) -> String? {
    UserDefaults.standard.string(forKey: Self.keyIdPrefix + tenantId)
  }

  private func storeKeyId(_ keyId: String, for tenantId: String) {
    UserDefaults.standard.set(keyId, forKey: Self.keyIdPrefix + tenantId)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "guardReport":
      handleGuardReport(call, result)
    case "attest":
      handleAttest(call, result)
    case "signDeviceProof":
      handleSignDeviceProof(call, result)

    case "signRequest":
      result(nil)

    case "deviceChain":
      result(nil)

    case "deleteDeviceKey":
      if let tenantId = args(call)["tenantId"] as? String {
        UserDefaults.standard.removeObject(forKey: Self.keyIdPrefix + tenantId)
      }
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func handleGuardReport(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    if let rootIsSuspicious = args(call)["rootIsSuspicious"] as? Bool {
      Guard.shared.rootIsSuspicious = rootIsSuspicious
    }
    let report = Guard.shared.report()
    result([
      "debuggerAttached": report.debuggerAttached,
      "rootDetected": report.rootDetected,
      "hookingDetected": report.hookingDetected,
      "suspicious": report.suspicious,
    ])
  }

  private func handleAttest(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let a = args(call)
    guard let nonce = data(a["nonce"]), let tenantId = a["tenantId"] as? String else {
      result(FlutterError(code: "bad_args", message: "attest needs nonce and tenantId", details: nil))
      return
    }

    Task {
      let statement: AttestationStatement
      do {
        statement = try await StringGuardKit.shared.attest(nonce: nonce)
      } catch {
        result(["supported": false, "reason": "App Attest failed: \(error.localizedDescription)"])
        return
      }

      let outcome = statement.outcome
      if let unsupported = outcome as? AttestationOutcomeUnsupported {
        result(["supported": false, "reason": unsupported.reason])
        return
      }
      guard let keyId = StringGuardKit.shared.keyId(outcome: outcome),
            let attestationObject = StringGuardKit.shared.attestationObject(outcome: outcome)
      else {
        result(["supported": false, "reason": "unexpected attestation outcome"])
        return
      }

      self.storeKeyId(keyId, for: tenantId)

      result([
        "supported": true,
        "keyId": keyId,
        "attestationObject": FlutterStandardTypedData(bytes: attestationObject),
      ])
    }
  }

  private func handleSignDeviceProof(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let a = args(call)
    guard let audience = a["audience"] as? String,
          let nonce = data(a["nonce"]),
          let tenantId = a["tenantId"] as? String
    else {
      result(FlutterError(
        code: "bad_args", message: "signDeviceProof needs tenantId, audience and nonce",
        details: nil))
      return
    }

    guard let keyId = storedKeyId(tenantId) else {
      result(nil)
      return
    }

    Task {
      do {
        let assertion = try await StringGuardKit.shared.assertion(
          keyId: keyId, audience: audience, nonce: nonce)
        result(assertion.map { FlutterStandardTypedData(bytes: $0) })
      } catch {
        result(nil)
      }
    }
  }
}
