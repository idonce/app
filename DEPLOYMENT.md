# Deployment

Increase the version number in `pubspec.yaml` before building for release. The version format is `x.y.z+buildNumber`, where `x.y.z` is the semantic version and `buildNumber` is an integer that must be incremented with each store upload.

```yaml
# pubspec.yaml
version: 1.0.1+5
```

---

## Android (Google Play Store)

### One-time setup

1. Generate a release keystore:
   ```bash
   keytool -genkey -v \
     -keystore android/app/release.jks \
     -keyalg RSA -keysize 2048 \
     -validity 10000 \
     -alias idonce \
     -dname "CN=idonce, O=Gradient Zero, C=DE"
   ```

2. Create `android/key.properties` (not committed, in `.gitignore`):
   ```properties
   storePassword=YOUR_PASSWORD
   keyPassword=YOUR_PASSWORD
   keyAlias=idonce
   storeFile=release.jks
   ```

3. Keep `release.jks` backed up securely. If lost, you cannot update the app.

### Build

```bash
flutter clean
flutter pub get
flutter build appbundle --release
```

**Output:** `build/app/outputs/bundle/release/app-release.aab`

Upload the `.aab` to the [Google Play Console](https://play.google.com/console/).

---

## iOS (Apple App Store)

### Build

```bash
flutter clean
flutter pub get
flutter build ipa --release
```

**Output:** `build/ios/ipa/idonce.ipa`

Upload the `.ipa` via [Apple Transporter](https://apps.apple.com/app/transporter/id1450874784) or Xcode. Then submit for review in [App Store Connect](https://appstoreconnect.apple.com/).

---

## Web

```bash
flutter build web --release --dart-define=IDONCE_ISSUER_URL=https://www.idonce.com
```

**Output:** `build/web/`
