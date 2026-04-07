import Flutter
import UIKit
import DeviceCheck
import CryptoKit
import Security
import LocalAuthentication

class CryptoPlugin: NSObject, FlutterPlugin {
    static let channelName = "io.idonce/crypto"
    private static let keyTag = "com.idonce.identity.key"

    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
        let instance = CryptoPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "generateKeypair":
            generateKeypair(result: result)
        case "getPublicKey":
            getPublicKey(result: result)
        case "hasKeypair":
            hasKeypair(result: result)
        case "sign":
            guard let args = call.arguments as? [String: Any],
                  let data = args["data"] as? FlutterStandardTypedData else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing data", details: nil))
                return
            }
            sign(data: data.data, result: result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func generateKeypair(result: @escaping FlutterResult) {
        // Delete existing key if any
        let deleteQuery: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: CryptoPlugin.keyTag.data(using: .utf8)!,
        ]
        SecItemDelete(deleteQuery as CFDictionary)

        // Create access control requiring biometric authentication
        guard let access = SecAccessControlCreateWithFlags(
            kCFAllocatorDefault,
            kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            [.privateKeyUsage, .biometryCurrentSet],
            nil
        ) else {
            result(FlutterError(code: "ACCESS_CONTROL", message: "Failed to create access control", details: nil))
            return
        }

        // Generate key in Secure Enclave
        let attributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeySizeInBits as String: 256,
            kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
            kSecPrivateKeyAttrs as String: [
                kSecAttrIsPermanent as String: true,
                kSecAttrApplicationTag as String: CryptoPlugin.keyTag.data(using: .utf8)!,
                kSecAttrAccessControl as String: access,
            ] as [String: Any],
        ]

        var error: Unmanaged<CFError>?
        guard let privateKey = SecKeyCreateRandomKey(attributes as CFDictionary, &error) else {
            let errMsg = error?.takeRetainedValue().localizedDescription ?? "Unknown error"
            result(FlutterError(code: "KEYGEN_FAILED", message: errMsg, details: nil))
            return
        }

        guard let publicKey = SecKeyCopyPublicKey(privateKey) else {
            result(FlutterError(code: "PUBKEY_FAILED", message: "Failed to get public key", details: nil))
            return
        }

        guard let publicKeyData = SecKeyCopyExternalRepresentation(publicKey, &error) as Data? else {
            result(FlutterError(code: "EXPORT_FAILED", message: "Failed to export public key", details: nil))
            return
        }

        let pem = publicKeyData.base64EncodedString()
        result(["publicKey": pem])
    }

    private func getPublicKey(result: @escaping FlutterResult) {
        guard let privateKey = getPrivateKey() else {
            result(FlutterError(code: "NO_KEY", message: "No keypair found", details: nil))
            return
        }

        guard let publicKey = SecKeyCopyPublicKey(privateKey) else {
            result(FlutterError(code: "PUBKEY_FAILED", message: "Failed to get public key", details: nil))
            return
        }

        var error: Unmanaged<CFError>?
        guard let publicKeyData = SecKeyCopyExternalRepresentation(publicKey, &error) as Data? else {
            result(FlutterError(code: "EXPORT_FAILED", message: "Failed to export public key", details: nil))
            return
        }

        result(publicKeyData.base64EncodedString())
    }

    private func hasKeypair(result: @escaping FlutterResult) {
        result(getPrivateKey() != nil)
    }

    private func sign(data: Data, result: @escaping FlutterResult) {
        guard let privateKey = getPrivateKey() else {
            result(FlutterError(code: "NO_KEY", message: "No keypair found", details: nil))
            return
        }

        var error: Unmanaged<CFError>?
        guard let signature = SecKeyCreateSignature(
            privateKey,
            .ecdsaSignatureMessageX962SHA256,
            data as CFData,
            &error
        ) as Data? else {
            let errMsg = error?.takeRetainedValue().localizedDescription ?? "Signing failed"
            result(FlutterError(code: "SIGN_FAILED", message: errMsg, details: nil))
            return
        }

        result(FlutterStandardTypedData(bytes: signature))
    }

    private func getPrivateKey() -> SecKey? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: CryptoPlugin.keyTag.data(using: .utf8)!,
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecReturnRef as String: true,
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let item = item else { return nil }
        return (item as! SecKey)
    }
}

class AttestationPlugin: NSObject, FlutterPlugin {
    static let channelName = "io.idonce/attestation"

    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
        let instance = AttestationPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "isSupported":
            if #available(iOS 14.0, *) {
                result(DCAppAttestService.shared.isSupported)
            } else {
                result(false)
            }
        case "attestIos":
            guard let args = call.arguments as? [String: Any],
                  let challenge = args["challenge"] as? String else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing challenge", details: nil))
                return
            }
            attestIos(challenge: challenge, result: result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func attestIos(challenge: String, result: @escaping FlutterResult) {
        guard #available(iOS 14.0, *) else {
            result(FlutterError(code: "UNSUPPORTED", message: "Requires iOS 14+", details: nil))
            return
        }

        let service = DCAppAttestService.shared
        guard service.isSupported else {
            result(FlutterError(code: "UNSUPPORTED", message: "App Attest not supported", details: nil))
            return
        }

        service.generateKey { keyId, error in
            guard let keyId = keyId, error == nil else {
                result(FlutterError(code: "KEY_FAILED", message: error?.localizedDescription, details: nil))
                return
            }

            // Hash the challenge for attestation
            let challengeData = Data(challenge.utf8)
            let hash = Data(SHA256.hash(data: challengeData))

            service.attestKey(keyId, clientDataHash: hash) { attestation, error in
                guard let attestation = attestation, error == nil else {
                    result(FlutterError(code: "ATTEST_FAILED", message: error?.localizedDescription, details: nil))
                    return
                }

                result([
                    "keyId": keyId,
                    "attestation": attestation.base64EncodedString(),
                ])
            }
        }
    }
}
