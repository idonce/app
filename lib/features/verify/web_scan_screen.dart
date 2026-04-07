import 'dart:convert';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/qr/qr_scanner.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _generateTestChallenge() {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final nonce = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final challenge = jsonEncode({
      'nonce': nonce,
      'platform': 'test.example.com',
      'timestamp': now,
    });
    _controller.text = challenge;
    setState(() => _error = null);
  }

  void _submitChallenge() {
    final raw = _controller.text.trim();
    log('Raw input length: ${raw.length}', name: 'idonce.scan.web');
    if (raw.isEmpty) {
      setState(() => _error = 'Please paste a challenge or OpenID4VP URI.');
      return;
    }

    final result = QrParser.parse(raw);
    log('Parsed type: ${result.type}', name: 'idonce.scan.web');

    switch (result.type) {
      case QrResultType.credentialOffer:
        setState(() => _error = null);
        final offerUri = Uri.encodeComponent(result.offerRequest!.credentialOfferUri);
        log('Routing to /receive-credential', name: 'idonce.scan.web');
        context.push('/receive-credential?offer_uri=$offerUri');
        break;

      case QrResultType.openid4vp:
        setState(() => _error = null);
        final requestUri = Uri.encodeComponent(result.vpRequest!.requestUri);
        log('Routing to /vp with requestUri', name: 'idonce.scan.web');
        context.push('/vp?request_uri=$requestUri');
        break;

      case QrResultType.challenge:
        final challenge = result.challengeData!;
        if (challenge.isExpired) {
          log('Challenge expired', name: 'idonce.scan.web');
          setState(() => _error = 'This challenge has expired. Generate a new one.');
          return;
        }
        setState(() => _error = null);
        log('Routing to /consent with challenge', name: 'idonce.scan.web');
        context.push('/consent', extra: challenge.toJson());
        break;

      case QrResultType.unknown:
        log('Invalid format: ${raw.substring(0, raw.length.clamp(0, 80))}', name: 'idonce.scan.web');
        setState(() => _error = 'Invalid format. Paste an openid4vp:// URI or a challenge JSON.');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Scan Challenge')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.qr_code_scanner,
              size: 80,
              color: theme.colorScheme.primary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'Web Mode',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Camera scanning is not available in the browser. '
              'Paste an OpenID4VP URI or challenge JSON below.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.outline,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _controller,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: 'OpenID4VP URI or Challenge JSON',
                hintText: 'openid4vp://authorize?request_uri=...',
                border: const OutlineInputBorder(),
                errorText: _error,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _generateTestChallenge,
              icon: const Icon(Icons.science),
              label: const Text('Generate Test Challenge'),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _submitChallenge,
              icon: const Icon(Icons.send),
              label: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
  }
}
