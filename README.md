# idonce App

Mobile wallet for the idonce Human Verification system. Receives, stores, and presents eIDAS 2.0 compatible SD-JWT-VC credentials.

## What it does

- Generates a **device-bound EC P-256 keypair** in the Secure Enclave (iOS) / Hardware Keystore (Android)
- Authenticates the user via **biometrics** (FaceID, TouchID, Fingerprint)
- Receives credentials from any issuer via **OpenID4VCI** (QR scan or deep link)
- Presents credentials to any verifier via **OpenID4VP** with selective disclosure
- Builds **Key Binding JWTs** proving possession of the holder key
- Stores credentials securely in **FlutterSecureStorage** (Keychain / EncryptedSharedPreferences)

## Supported QR Code Formats

| Format | Action |
|---|---|
| `openid-credential-offer://?credential_offer_uri=...` | Receive a credential from an issuer |
| `openid4vp://authorize?request_uri=...` | Present a credential to a verifier |
| `{"nonce":"...","platform":"...","timestamp":...}` | Legacy verification (backward compat) |

## Screens

| Screen | Purpose |
|---|---|
| Onboarding | 4-page intro explaining idonce |
| Setup | Generate keypair with biometric protection |
| Initial Credential | Auto-request HumanVerification from default issuer |
| Home | Identity status, verification count, recent activity |
| Scan | QR scanner (camera on native, text input on web) |
| VP Presentation | Consent screen for credential sharing (OpenID4VP) |
| Receive Credential | Process credential offer from any issuer |
| History | Verification audit log |
| Permissions | Manage granted permissions, revoke access |
| Settings | Device info, server health, identity revocation, backup/restore |

## Architecture

```
lib/
├── core/
│   ├── biometrics/          FaceID / Fingerprint (native + web fallback)
│   ├── claims/              Claim type definitions
│   ├── credentials/         SD-JWT-VC credential storage
│   ├── crypto/              Keypair (Secure Enclave), JWT builder, attestation
│   ├── linking/             Deep link handler (idonce://, openid4vp://, openid-credential-offer://)
│   ├── openid4vci/          Credential offer handler (issuance)
│   ├── openid4vp/           VP handler (presentation)
│   ├── permissions/         Permission model
│   ├── qr/                  QR parser (3 formats)
│   ├── recovery/            Encrypted backup/restore
│   └── storage/             Identity storage (persisted)
├── features/                Screen implementations
└── shared/                  Theme, widgets
```

## Run

```bash
# Web (development)
flutter run -d chrome

# iOS
flutter run -d <iphone-device-id>

# Android
flutter run -d <android-device-id>

# With custom issuer (for local development)
flutter run --dart-define=IDONCE_ISSUER_URL=http://localhost:8080
```

## Configuration

| Dart Define | Default (Debug) | Default (Release) | Description |
|---|---|---|---|
| `IDONCE_ISSUER_URL` | `http://localhost:8080` | `https://www.idonce.com` | Default issuer for initial credential |

## Deep Link Schemes

Registered in both iOS (`Info.plist`) and Android (`AndroidManifest.xml`):

- `idonce://` — Legacy verification links
- `openid4vp://` — OpenID4VP authorization requests
- `openid-credential-offer://` — OpenID4VCI credential offers

## Platform Requirements

| Platform | Minimum | Key Features Used |
|---|---|---|
| iOS | 14.0 | Secure Enclave, App Attest, FaceID/TouchID |
| Android | API 29 (10) | Hardware Keystore, Play Integrity, BiometricPrompt |
| Web | Modern browsers | PointyCastle (software crypto), localStorage |

## Build for Release

See [DEPLOYMENT.md](DEPLOYMENT.md) for full instructions including signing setup.

```bash
# Android (AAB) → build/app/outputs/bundle/release/app-release.aab
flutter build appbundle --release

# iOS (IPA) → build/ios/ipa/idonce.ipa
flutter build ipa --release

# Web → build/web/
flutter build web --release --dart-define=IDONCE_ISSUER_URL=https://www.idonce.com
```

## App Icon

Generate from SVG:
```bash
# 1. Open assets/icon/generate_icon.html in browser, download PNG
# 2. Place as assets/icon/idonce_icon_1024.png
flutter pub get
dart run flutter_launcher_icons
```

## Tech

- Flutter/Dart, SDK ^3.11.0
- State management: Riverpod
- Routing: GoRouter
- Crypto: PointyCastle (web), Secure Enclave (iOS), Hardware Keystore (Android)
- Storage: FlutterSecureStorage
- Scanner: mobile_scanner
- Zero backend dependencies — all server URLs come from QR codes
