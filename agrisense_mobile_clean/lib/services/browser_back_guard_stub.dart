typedef BrowserBackCallback = Future<void> Function();

BrowserBackGuard createBrowserBackGuard() => BrowserBackGuard();

class BrowserBackGuard {
  void attach(BrowserBackCallback onBack) {}

  void ensureBackGuard() {}

  void allowNextBrowserExit() {}

  void exitApp() {}

  void dispose() {}
}
