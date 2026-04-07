import 'dart:convert';
import 'dart:developer';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;

import '../../core/openid4vci/credential_offer_handler.dart';
import '../../core/config.dart';
import '../claims/claims_screen.dart';

const _logName = 'idonce.credential.email';

final _defaultIssuerUrl = const String.fromEnvironment('IDONCE_ISSUER_URL').isNotEmpty
    ? const String.fromEnvironment('IDONCE_ISSUER_URL')
    : kDebugMode
        ? 'http://localhost:8080'
        : 'https://www.idonce.com';

enum _Phase { email, sendingOtp, otp, verifying, requesting, success, failed }

class EmailVerificationScreen extends ConsumerStatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  ConsumerState<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends ConsumerState<EmailVerificationScreen> {
  _Phase _phase = _Phase.email;
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  String? _accessToken;
  String? _cNonce;
  String? _credentialName;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  bool get _isValidEmail {
    final e = _emailController.text.trim();
    return e.contains('@') && e.contains('.');
  }

  Future<void> _sendOtp() async {
    final email = _emailController.text.trim();
    log('Starting email verification for $email', name: _logName);
    setState(() => _phase = _Phase.sendingOtp);

    try {
      // Step 1: Get credential offer
      log('POST $_defaultIssuerUrl/credential-offer', name: _logName);
      final offerRes = await http.post(
        Uri.parse('$_defaultIssuerUrl/credential-offer'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'credential_id': 'EmailVerification'}),
      ).timeout(httpTimeout);
      log('credential-offer -> ${offerRes.statusCode}', name: _logName);

      if (offerRes.statusCode != 201) {
        throw Exception('Failed to create offer: ${offerRes.statusCode}');
      }
      final offerData = jsonDecode(offerRes.body) as Map<String, dynamic>;
      final offerUri = offerData['offer_uri'] as String;

      // Step 2: Fetch offer
      log('GET $offerUri', name: _logName);
      final fetchRes = await http.get(Uri.parse(offerUri)).timeout(httpTimeout);
      if (fetchRes.statusCode != 200) {
        throw Exception('Failed to fetch offer: ${fetchRes.statusCode}');
      }
      final offer = jsonDecode(fetchRes.body) as Map<String, dynamic>;
      final grants = offer['grants'] as Map<String, dynamic>?;
      final preAuthCode = (grants?['urn:ietf:params:oauth:grant-type:pre-authorized_code']
          as Map<String, dynamic>?)?['pre-authorized_code'] as String?;
      if (preAuthCode == null) throw Exception('No pre-authorized_code');

      // Step 3: Exchange for access token
      final tokenUrl = '$_defaultIssuerUrl/token';
      log('POST $tokenUrl', name: _logName);
      final tokenRes = await http.post(
        Uri.parse(tokenUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'grant_type': 'urn:ietf:params:oauth:grant-type:pre-authorized_code',
          'pre-authorized_code': preAuthCode,
        }),
      ).timeout(httpTimeout);
      log('token -> ${tokenRes.statusCode}', name: _logName);

      if (tokenRes.statusCode != 200) {
        throw Exception('Token exchange failed: ${tokenRes.statusCode}');
      }
      final tokenData = jsonDecode(tokenRes.body) as Map<String, dynamic>;
      _accessToken = tokenData['access_token'] as String?;
      _cNonce = tokenData['c_nonce'] as String?;
      if (_accessToken == null || _cNonce == null) {
        throw Exception('Missing access_token or c_nonce');
      }

      // Step 4: Send OTP
      final verifyUrl = '$_defaultIssuerUrl/email/verify';
      log('POST $verifyUrl', name: _logName);
      final verifyRes = await http.post(
        Uri.parse(verifyUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_accessToken',
        },
        body: jsonEncode({'email': email}),
      ).timeout(httpTimeout);
      log('email/verify -> ${verifyRes.statusCode}', name: _logName);

      if (verifyRes.statusCode != 200) {
        final body = jsonDecode(verifyRes.body) as Map<String, dynamic>;
        throw Exception(body['error_description'] ?? 'Failed to send code');
      }

      if (!mounted) return;
      log('OTP sent to $email', name: _logName);
      setState(() => _phase = _Phase.otp);
    } catch (e, st) {
      log('Send OTP failed: $e', name: _logName, level: 1000, error: e, stackTrace: st);
      if (!mounted) return;
      setState(() {
        _phase = _Phase.failed;
        _error = 'Could not send verification code. Please try again.';
      });
    }
  }

  Future<void> _verifyCode() async {
    final code = _codeController.text.trim();
    log('Verifying OTP code', name: _logName);
    setState(() => _phase = _Phase.verifying);

    try {
      // Step 5: Confirm OTP
      final confirmUrl = '$_defaultIssuerUrl/email/confirm';
      log('POST $confirmUrl', name: _logName);
      final confirmRes = await http.post(
        Uri.parse(confirmUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_accessToken',
        },
        body: jsonEncode({'code': code}),
      ).timeout(httpTimeout);
      log('email/confirm -> ${confirmRes.statusCode}', name: _logName);

      if (confirmRes.statusCode != 200) {
        final body = jsonDecode(confirmRes.body) as Map<String, dynamic>;
        final desc = body['error_description'] as String? ?? 'Invalid code';
        if (!mounted) return;
        // Go back to OTP phase with error
        setState(() {
          _phase = _Phase.otp;
          _error = desc;
        });
        return;
      }

      log('Email verified, requesting credential', name: _logName);
      if (!mounted) return;
      setState(() => _phase = _Phase.requesting);

      // Step 6: Request credential
      final handler = ref.read(credentialOfferHandlerProvider);
      final name = await handler.requestCredentialWithToken(
        issuerUrl: _defaultIssuerUrl,
        accessToken: _accessToken!,
        cNonce: _cNonce!,
        credConfigId: 'EmailVerification',
      );

      if (!mounted) return;
      if (name != null) {
        ref.invalidate(claimsProvider);
        log('Credential received: $name', name: _logName);
        setState(() {
          _phase = _Phase.success;
          _credentialName = name;
        });
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) context.go('/home');
      } else {
        setState(() {
          _phase = _Phase.failed;
          _error = 'Email was verified but credential could not be issued.';
        });
      }
    } catch (e, st) {
      log('Verify/credential failed: $e', name: _logName, level: 1000, error: e, stackTrace: st);
      if (!mounted) return;
      setState(() {
        _phase = _Phase.failed;
        _error = 'Verification failed. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: SizedBox.expand(
            child: switch (_phase) {
              _Phase.email => _buildEmailInput(theme),
              _Phase.sendingOtp => _buildLoading(theme, 'Sending verification code...', _emailController.text.trim()),
              _Phase.otp => _buildOtpInput(theme),
              _Phase.verifying => _buildLoading(theme, 'Verifying code...', null),
              _Phase.requesting => _buildLoading(theme, 'Requesting credential...', null),
              _Phase.success => _buildSuccess(theme),
              _Phase.failed => _buildFailed(theme),
            },
          ),
        ),
      ),
    );
  }

  Widget _buildEmailInput(ThemeData theme) {
    return Column(
      children: [
        const Spacer(),
        Container(
          width: 100, height: 100,
          decoration: BoxDecoration(
            color: const Color(0xFF3b82f6).withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.mark_email_read_outlined, size: 48, color: Color(0xFF3b82f6)),
        ),
        const SizedBox(height: 28),
        Text('Verify Your Email', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Text(
          'We\'ll send a 6-digit code to your email address to verify it. '
          'Your verified email will be stored as a credential on your device.',
          style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.5),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 28),
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: 'Email address',
            hintText: 'you@example.com',
            prefixIcon: const Icon(Icons.email_outlined),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) { if (_isValidEmail) _sendOtp(); },
        ),
        const Spacer(),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _isValidEmail ? _sendOtp : null,
          icon: const Icon(Icons.send),
          label: const Text('Send Verification Code'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => context.pop(),
          child: Text('Cancel', style: TextStyle(color: theme.colorScheme.outline)),
        ),
      ],
    );
  }

  Widget _buildOtpInput(ThemeData theme) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 80, height: 80,
          decoration: BoxDecoration(
            color: const Color(0xFF3b82f6).withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.pin_outlined, size: 40, color: Color(0xFF3b82f6)),
        ),
        const SizedBox(height: 28),
        Text('Enter Verification Code', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Text(
          'We sent a 6-digit code to ${_emailController.text.trim()}',
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 28),
        if (_error != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(children: [
              Icon(Icons.error_outline, size: 18, color: theme.colorScheme.error),
              const SizedBox(width: 8),
              Expanded(child: Text(_error!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onErrorContainer))),
            ]),
          ),
          const SizedBox(height: 16),
        ],
        SizedBox(
          width: 200,
          child: TextField(
            controller: _codeController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(letterSpacing: 8, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              counterText: '',
              hintText: '000000',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onChanged: (_) => setState(() { _error = null; }),
            onSubmitted: (_) { if (_codeController.text.trim().length == 6) _verifyCode(); },
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _codeController.text.trim().length == 6 ? _verifyCode : null,
          child: const Text('Verify'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () {
            _codeController.clear();
            _error = null;
            _sendOtp();
          },
          child: const Text('Resend Code'),
        ),
      ],
    );
  }

  Widget _buildLoading(ThemeData theme, String message, String? subtitle) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 28),
        Text(message, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        if (subtitle != null) ...[
          const SizedBox(height: 12),
          Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
        ],
      ],
    );
  }

  Widget _buildSuccess(ThemeData theme) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 100, height: 100,
          decoration: BoxDecoration(color: Colors.green.shade50, shape: BoxShape.circle),
          child: Icon(Icons.check_circle, size: 56, color: Colors.green.shade600),
        ),
        const SizedBox(height: 28),
        Text('Email Verified', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Card(child: ListTile(
          leading: Icon(Icons.badge, color: Colors.green.shade600),
          title: Text(_credentialName ?? 'Email Verification'),
          subtitle: Text(
            '${_emailController.text.trim()}\nStored on your device only',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
          ),
        )),
      ],
    );
  }

  Widget _buildFailed(ThemeData theme) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 100, height: 100,
          decoration: BoxDecoration(color: theme.colorScheme.errorContainer, shape: BoxShape.circle),
          child: Icon(Icons.cloud_off, size: 48, color: theme.colorScheme.error),
        ),
        const SizedBox(height: 28),
        Text('Verification Failed', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Text(
          _error ?? 'Something went wrong.',
          style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: () => setState(() {
            _phase = _Phase.email;
            _error = null;
            _codeController.clear();
          }),
          child: const Text('Try Again'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => context.go('/home'),
          child: Text('Go Home', style: TextStyle(color: theme.colorScheme.outline)),
        ),
      ],
    );
  }
}
