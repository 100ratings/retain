import UIKit
import WebKit

@main final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    private let controller = RetainController()
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = controller
        window.backgroundColor = RetainController.dark
        self.window = window
        window.makeKeyAndVisible()
        if let shortcut = options?[.shortcutItem] as? UIApplicationShortcutItem {
            controller.route(shortcut.type)
            return false
        }
        return true
    }
    func application(_ application: UIApplication, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        controller.route(shortcutItem.type)
        completionHandler(true)
    }
    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        guard url.scheme == "retain", url.host == "open",
              let source = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "source" })?.value else { return false }
        controller.route(source)
        return true
    }
    func applicationDidBecomeActive(_ application: UIApplication) {
        controller.refresh()
    }
}
final class RetainController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    static let dark = UIColor(red: 17/255, green: 19/255, blue: 24/255, alpha: 1)
    private var web: WKWebView!
    private var pending: String?
    private var ready = false
    private var light = false
    private let key = "retain.native.backup"
    private lazy var drive = DriveBackup(host: self, read: { [weak self] in
        guard let self else { return nil }
        return UserDefaults.standard.string(forKey: self.key)
    }, apply: { [weak self] value in
        guard let self else { return }
        self.web.evaluateJavaScript("window.retainDriveRestore && window.retainDriveRestore(\(self.jsString(value)))", completionHandler: { _, error in
            if let _ = error { self.showAlert("Não foi possível restaurar o backup") {} }
        })
    }, report: { [weak self] value in
        guard let self, self.ready else { return }
        self.web.evaluateJavaScript("window.retainDriveStatus && window.retainDriveStatus(\(self.jsString(value)))", completionHandler: nil)
    })
    override var preferredStatusBarStyle: UIStatusBarStyle { light ? .darkContent : .lightContent }
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Self.dark
        let config = WKWebViewConfiguration()
        let content = config.userContentController
        content.add(self, name: "retain")
        let backup = UserDefaults.standard.string(forKey: key) ?? ""
        let source = """
        (() => {
          let data = \(jsString(backup));
          window.retainNativeStorage = {
            getItem(key) { return key === 'retain.data' ? data || null : null },
            setItem(key, value) {
              if (key !== 'retain.data') return;
              data = String(value);
              window.webkit.messageHandlers.retain.postMessage({type:'storage',value:data});
            }
          };
        })();
        """
        content.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self
        web.uiDelegate = self
        web.isOpaque = false
        web.backgroundColor = Self.dark
        web.scrollView.backgroundColor = Self.dark
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: view.topAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        if let root = Bundle.main.url(forResource: "Web", withExtension: nil) {
            web.loadFileURL(root.appendingPathComponent("index.html"), allowingReadAccessTo: root)
        }
    }
    private func jsString(_ s: String) -> String {
        let bytes = try! JSONEncoder().encode(s)
        return String(decoding: bytes, as: UTF8.self)
    }
    func route(_ source: String) {
        guard ["home", "glance", "rotation", "mission", "add", "repertoire"].contains(source) || source.hasPrefix("show:") || (source.hasPrefix("manual:") && source.count <= 16000) else { return }
        pending = source
        deliver()
    }
    func refresh() {
        if ready { web.evaluateJavaScript("window.retainRefresh && window.retainRefresh()", completionHandler: nil); drive.refresh() }
    }
    private func deliver() {
        guard ready, let source = pending else { return }
        pending = nil
        web.evaluateJavaScript("window.retainOpen(\(jsString(source)))", completionHandler: nil)
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "storage":
            guard let value = body["value"] as? String,
                  let data = value.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  object["tricks"] is [Any], object["shows"] is [Any] else { return }
            UserDefaults.standard.set(value, forKey: key)
            drive.changed()
        case "snapshot":
            guard let value = body["value"] as? String, let data = value.data(using: .utf8),
                  let next = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
            light = next.theme == "light"
            let color = light ? UIColor(red: 244/255, green: 245/255, blue: 248/255, alpha: 1) : Self.dark
            view.backgroundColor = color; web.backgroundColor = color; web.scrollView.backgroundColor = color
            setNeedsStatusBarAppearanceUpdate()
            let status = "Widget independente: edite sua lista na tela inicial"
            web.evaluateJavaScript("window.retainWidgetStatus && window.retainWidgetStatus(\(jsString(status)))", completionHandler: nil)
        case "ready": ready = true; deliver(); drive.refresh()
        case "driveMenu": drive.menu()
        case "copy":
            guard let value = body["value"] as? String else { return }
            UIPasteboard.general.string = value
            web.evaluateJavaScript("window.retainListCopied && window.retainListCopied()", completionHandler: nil)
        case "export":
            guard let value = body["value"] as? String else { return }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("retain-backup.json")
            do {
                try Data(value.utf8).write(to: url, options: .atomic)
                let share = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                share.popoverPresentationController?.sourceView = view
                present(share, animated: true)
            } catch { showAlert("Não foi possível exportar o backup") {} }
        default: break
        }
    }
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        if url.isFileURL || url.scheme == "about" { decisionHandler(.allow); return }
        if ["https", "http"].contains(url.scheme ?? "") { UIApplication.shared.open(url) }
        decisionHandler(.cancel)
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url, ["http", "https"].contains(url.scheme ?? "") { UIApplication.shared.open(url) }
        return nil
    }
    private func showAlert(_ text: String, completion: @escaping () -> Void) {
        let a = UIAlertController(title: "Retain", message: text, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completion() })
        present(a, animated: true)
    }
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        showAlert(message, completion: completionHandler)
    }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let a = UIAlertController(title: "Retain", message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel) { _ in completionHandler(false) })
        a.addAction(UIAlertAction(title: "Confirmar", style: .default) { _ in completionHandler(true) })
        present(a, animated: true)
    }
}
