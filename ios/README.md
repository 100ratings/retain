# Retain iOS 1.5.4
Native UIKit / WKWebView host, bundled offline web app, independently configurable legacy SiriKit WidgetKit list and fixed fallback and Home Screen shortcuts. Requires iOS 17 or later.

Install using a compatible signer, preserving the app extension and bundle IDs. No App Group capability is requested in this build. The manual widget's initial list is the 11 original Testar tricks; long press, choose Edit Widget and enter names separated by semicolon. Each widget instance has its own list, not synchronized with rotation in the main application. The shortcut widget opens the application's current glance.

The app data schema and algorithms are unchanged. Export a backup before updating. Actual extension installation and AppIntent support depend on the signer and device.

Copy a rotation or show from the app and paste it into the widget field as `Title | Magic 1; Magic 2`. Existing name-only values still work.
