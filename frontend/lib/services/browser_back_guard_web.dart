// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:async';
import 'dart:html' as html;

typedef BrowserBackCallback = Future<void> Function();

BrowserBackGuard createBrowserBackGuard() => BrowserBackGuard();

class BrowserBackGuard {
  StreamSubscription<html.PopStateEvent>? _subscription;
  html.EventListener? _browserBackListener;
  BrowserBackCallback? _onBack;
  bool _attached = false;
  bool _handlingPop = false;

  void attach(BrowserBackCallback onBack) {
    _onBack = onBack;
    if (_attached) return;

    _attached = true;
    _pushGuardEntry();
    _browserBackListener = (_) {
      unawaited(_handleBrowserBack());
    };
    html.window.addEventListener(
      'agrisense-browser-back',
      _browserBackListener,
    );
    _subscription = html.window.onPopState.listen((_) async {
      await _handleBrowserBack();
    });
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    final browserBackListener = _browserBackListener;
    if (browserBackListener != null) {
      html.window.removeEventListener(
        'agrisense-browser-back',
        browserBackListener,
      );
    }
    _browserBackListener = null;
    _attached = false;
    _onBack = null;
  }

  void ensureBackGuard() {
    _pushGuardEntry();
  }

  void allowNextBrowserExit() {
    html.window.dispatchEvent(html.Event('agrisense-allow-browser-exit'));
  }

  void exitApp() {
    html.window.dispatchEvent(html.Event('agrisense-exit-app'));
  }

  Future<void> _handleBrowserBack() async {
    if (_handlingPop) return;

    _handlingPop = true;
    _pushGuardEntry();
    try {
      await _onBack?.call();
    } finally {
      _handlingPop = false;
    }
  }

  void _pushGuardEntry() {
    html.window.dispatchEvent(html.Event('agrisense-ensure-back-guard'));
  }
}
