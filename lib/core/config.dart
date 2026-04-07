/// Timeout for all HTTP requests.
const httpTimeout = Duration(seconds: 15);

// No hardcoded server URLs — all issuers and verifiers are discovered via QR codes.
// The app acts as a pure wallet: scan QR → get credential OR present credential.
