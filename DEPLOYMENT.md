# Deployment

Increase the version number in `pubspec.yaml` before building for release. The version format is `x.y.z+buildNumber`, where `x.y.z` is the semantic version and `buildNumber` is an integer that can be incremented with each build.

```bash
# verion: 1.0.1+1
# buildNumber: 1
pubspec.yaml
```

## Deployment to Apple App Store

```bash
flutter clean
flutter pub get
flutter build ipa --release
```

Open "Apple Transporter" app and upload the generated IPA from `build/ios/ipa`. Then use App Store Connect to submit for review.