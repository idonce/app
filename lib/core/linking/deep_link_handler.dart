import 'dart:async';
import 'dart:developer';

import 'package:app_links/app_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final deepLinkHandlerProvider = Provider<DeepLinkHandler>((ref) {
  return DeepLinkHandler();
});

class DeepLinkHandler {
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _subscription;

  void listen(GoRouter router) {
    log('listen: starting deep link listener', name: 'idonce.deeplink');
    _subscription = _appLinks.uriLinkStream.listen((uri) {
      _handleUri(uri, router);
    });
  }

  void _handleUri(Uri uri, GoRouter router) {
    final scheme = uri.scheme;
    final host = uri.host;
    log('_handleUri: received URI scheme=$scheme, host=$host, path=${uri.path}', name: 'idonce.deeplink');

    // OpenID4VCI: openid-credential-offer://?credential_offer_uri=...
    if (scheme == 'openid-credential-offer') {
      final offerUri = uri.queryParameters['credential_offer_uri'];
      if (offerUri != null) {
        log('_handleUri: branch=openid-credential-offer, routing to /receive-credential', name: 'idonce.deeplink');
        router.go('/receive-credential?offer_uri=${Uri.encodeComponent(offerUri)}');
        return;
      }
    }

    // OpenID4VP: openid4vp://authorize?request_uri=...
    if (scheme == 'openid4vp' || (scheme == 'idonce' && host == 'vp')) {
      final requestUri = uri.queryParameters['request_uri'];
      if (requestUri != null) {
        log('_handleUri: branch=openid4vp, routing to /vp', name: 'idonce.deeplink');
        router.go('/vp?request_uri=${Uri.encodeComponent(requestUri)}');
        return;
      }
    }

    // Legacy: idonce://verify?nonce=...&platform=...&check_id=...&timestamp=...
    if (host == 'verify' || uri.path == '/verify') {
      final nonce = uri.queryParameters['nonce'];
      final platform = uri.queryParameters['platform'];
      final checkId = uri.queryParameters['check_id'];
      if (nonce != null && platform != null) {
        log('_handleUri: branch=legacy-verify, platform=$platform', name: 'idonce.deeplink');
        final params = 'nonce=$nonce&platform=$platform'
            '&timestamp=${uri.queryParameters['timestamp'] ?? ''}'
            '${checkId != null ? '&check_id=$checkId' : ''}';
        router.go('/verify?$params');
        return;
      }
    }

    log('_handleUri: no branch matched for URI scheme=$scheme, host=$host, path=${uri.path}', name: 'idonce.deeplink');
  }

  void dispose() {
    _subscription?.cancel();
  }
}
