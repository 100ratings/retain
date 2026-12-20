# Retain iOS 1.5.1
Native UIKit / WKWebView host, bundled offline web app, WidgetKit extension and Home Screen shortcuts. Requires iOS 17 or later.

Generate locally on macOS: run `python3 ios/prepare.py`, then `cd ios && xcodegen generate`, open Retain.xcodeproj. Select your signing team for both targets and register the App Group `group.com.demianmax.retain` for both bundle IDs (`com.demianmax.retain` and `com.demianmax.retain.widget`). If signing requires a different group or bundle ID, change the entitlements, Snapshot.swift and project.yml consistently. For sideloading, the signing tool must preserve and provision the extension and matching App Group; unsigned IPA alone cannot install and many free signing workflows cannot provision this capability.

Export the PWA backup before migrating; restore via Configurações in the native app. The original web app is not changed. Widget data is a local names-only snapshot and refresh requests are subject to iOS scheduling. The widget does not mark tricks as presented. Static widgets isolate extension loading from AppIntent configuration. The Atalho Retain widget opens the app without group data. Settings shows whether the app can write the shared snapshot. Widgets may show trick names on the home screen; lock screen only shows the count.

The GitHub Actions workflow compiles both targets and creates an ad hoc signed IPA for re-signing; signing and device testing are separate. No credentials are committed.
