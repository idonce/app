import 'dart:async';
import 'dart:developer';
import 'dart:html' as html;

import 'biometric_service_base.dart';

class WebBiometricService implements BiometricServiceBase {
  static const _logName = 'idonce.biometrics.web';

  @override
  Future<bool> isAvailable() async {
    log('isAvailable: web biometric simulation always available', name: _logName);
    return true;
  }

  @override
  Future<bool> authenticate({String reason = 'Verify your identity'}) async {
    log('authenticate: showing web confirmation dialog (reason=$reason)', name: _logName);
    // On web, we can't use FaceID/TouchID. Show a confirmation dialog instead.
    final completer = Completer<bool>();

    final overlay = html.DivElement()
      ..style.position = 'fixed'
      ..style.top = '0'
      ..style.left = '0'
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.backgroundColor = 'rgba(0,0,0,0.5)'
      ..style.display = 'flex'
      ..style.alignItems = 'center'
      ..style.justifyContent = 'center'
      ..style.zIndex = '99999';

    final dialog = html.DivElement()
      ..style.background = '#1e1e1e'
      ..style.color = '#fafafa'
      ..style.borderRadius = '16px'
      ..style.padding = '32px'
      ..style.maxWidth = '340px'
      ..style.textAlign = 'center'
      ..style.fontFamily = '-apple-system, BlinkMacSystemFont, sans-serif';

    final icon = html.DivElement()
      ..style.fontSize = '48px'
      ..style.marginBottom = '16px'
      ..text = '\u{1F9D1}'; // person emoji

    final title = html.HeadingElement.h3()
      ..text = 'Confirm Identity'
      ..style.margin = '0 0 8px'
      ..style.fontSize = '18px';

    final desc = html.ParagraphElement()
      ..text = reason
      ..style.color = '#888'
      ..style.fontSize = '14px'
      ..style.margin = '0 0 24px';

    final confirmBtn = html.ButtonElement()
      ..text = 'Confirm'
      ..style.width = '100%'
      ..style.padding = '14px'
      ..style.border = 'none'
      ..style.borderRadius = '10px'
      ..style.backgroundColor = '#8b5cf6'
      ..style.color = 'white'
      ..style.fontSize = '16px'
      ..style.fontWeight = '600'
      ..style.cursor = 'pointer'
      ..style.marginBottom = '8px';

    final cancelBtn = html.ButtonElement()
      ..text = 'Cancel'
      ..style.width = '100%'
      ..style.padding = '14px'
      ..style.border = '1px solid #333'
      ..style.borderRadius = '10px'
      ..style.backgroundColor = 'transparent'
      ..style.color = '#888'
      ..style.fontSize = '14px'
      ..style.cursor = 'pointer';

    confirmBtn.onClick.listen((_) {
      log('authenticate: user confirmed', name: _logName);
      overlay.remove();
      completer.complete(true);
    });

    cancelBtn.onClick.listen((_) {
      log('authenticate: user cancelled', name: _logName);
      overlay.remove();
      completer.complete(false);
    });

    dialog.children.addAll([icon, title, desc, confirmBtn, cancelBtn]);
    overlay.children.add(dialog);
    html.document.body?.children.add(overlay);

    return completer.future;
  }
}

// Alias for conditional import compatibility
typedef BiometricService = WebBiometricService;
