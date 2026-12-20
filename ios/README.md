# Retain iOS 1.5.3
Native UIKit / WKWebView host, bundled offline web app, independently configurable legacy SiriKit WidgetKit list and fixed fallback and Home Screen shortcuts. Requires iOS 17 or later.

Install using a compatible signer, preserving the app extension and bundle IDs. No App Group capability is requested in this build. The manual widget's initial list is the 11 original Testar tricks; long press, choose Edit Widget and enter names separated by semicolon. Each widget instance has its own list, not synchronized with rotation in the main application. The shortcut widget opens the application's current glance.

The app data schema and algorithms are unchanged. Export a backup before updating. Actual extension installation and AppIntent support depend on the signer and device.
