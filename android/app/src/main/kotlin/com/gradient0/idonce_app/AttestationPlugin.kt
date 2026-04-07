package com.gradient0.idonce_app

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.Signature
import java.util.Base64

class CryptoPlugin(flutterEngine: FlutterEngine) : MethodChannel.MethodCallHandler {
    companion object {
        private const val CHANNEL = "io.idonce/crypto"
        private const val KEY_ALIAS = "com.idonce.identity.key"
    }

    init {
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "generateKeypair" -> generateKeypair(result)
            "getPublicKey" -> getPublicKey(result)
            "hasKeypair" -> hasKeypair(result)
            "sign" -> {
                val data = call.argument<ByteArray>("data")
                if (data == null) {
                    result.error("INVALID_ARGS", "Missing data", null)
                    return
                }
                sign(data, result)
            }
            else -> result.notImplemented()
        }
    }

    private fun generateKeypair(result: MethodChannel.Result) {
        try {
            val keyPairGenerator = KeyPairGenerator.getInstance(
                KeyProperties.KEY_ALGORITHM_EC,
                "AndroidKeyStore"
            )

            val parameterSpec = KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY
            ).run {
                setDigests(KeyProperties.DIGEST_SHA256)
                setAlgorithmParameterSpec(java.security.spec.ECGenParameterSpec("secp256r1"))
                setUserAuthenticationRequired(true)
                setInvalidatedByBiometricEnrollment(true)
                // Try StrongBox if available
                try {
                    setIsStrongBoxBacked(true)
                } catch (_: Exception) {
                    // StrongBox not available, fall back to TEE
                }
                build()
            }

            keyPairGenerator.initialize(parameterSpec)
            val keyPair = keyPairGenerator.generateKeyPair()
            val publicKeyEncoded = Base64.getEncoder().encodeToString(keyPair.public.encoded)

            result.success(mapOf("publicKey" to publicKeyEncoded))
        } catch (e: Exception) {
            result.error("KEYGEN_FAILED", e.message, null)
        }
    }

    private fun getPublicKey(result: MethodChannel.Result) {
        try {
            val keyStore = KeyStore.getInstance("AndroidKeyStore")
            keyStore.load(null)
            val entry = keyStore.getEntry(KEY_ALIAS, null)
            if (entry !is KeyStore.PrivateKeyEntry) {
                result.error("NO_KEY", "No keypair found", null)
                return
            }
            val publicKeyEncoded = Base64.getEncoder().encodeToString(entry.certificate.publicKey.encoded)
            result.success(publicKeyEncoded)
        } catch (e: Exception) {
            result.error("NO_KEY", e.message, null)
        }
    }

    private fun hasKeypair(result: MethodChannel.Result) {
        try {
            val keyStore = KeyStore.getInstance("AndroidKeyStore")
            keyStore.load(null)
            result.success(keyStore.containsAlias(KEY_ALIAS))
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun sign(data: ByteArray, result: MethodChannel.Result) {
        try {
            val keyStore = KeyStore.getInstance("AndroidKeyStore")
            keyStore.load(null)
            val rawEntry = keyStore.getEntry(KEY_ALIAS, null)
            if (rawEntry !is KeyStore.PrivateKeyEntry) {
                result.error("NO_KEY", "No keypair found", null)
                return
            }
            val entry = rawEntry

            val signature = Signature.getInstance("SHA256withECDSA")
            signature.initSign(entry.privateKey)
            signature.update(data)
            val signed = signature.sign()

            result.success(signed)
        } catch (e: Exception) {
            result.error("SIGN_FAILED", e.message, null)
        }
    }
}

class AttestationPlugin(flutterEngine: FlutterEngine) : MethodChannel.MethodCallHandler {
    companion object {
        private const val CHANNEL = "io.idonce/attestation"
    }

    init {
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isSupported" -> result.success(true) // Play Integrity generally available
            "attestAndroid" -> {
                val challenge = call.argument<String>("challenge")
                if (challenge == null) {
                    result.error("INVALID_ARGS", "Missing challenge", null)
                    return
                }
                attestAndroid(challenge, result)
            }
            else -> result.notImplemented()
        }
    }

    private fun attestAndroid(challenge: String, result: MethodChannel.Result) {
        // Play Integrity API integration
        // In production, use com.google.android.play:integrity
        // For now, return a placeholder that indicates the integration point
        try {
            // val integrityManager = IntegrityManagerFactory.create(context)
            // val request = IntegrityTokenRequest.builder()
            //     .setNonce(challenge)
            //     .build()
            // val tokenResponse = integrityManager.requestIntegrityToken(request).await()
            // result.success(mapOf("token" to tokenResponse.token()))

            result.success(mapOf(
                "token" to "play-integrity-token-placeholder",
                "note" to "Integrate com.google.android.play:integrity for production"
            ))
        } catch (e: Exception) {
            result.error("ATTEST_FAILED", e.message, null)
        }
    }
}
