import UIKit
import AuthenticationServices
import Security
import CryptoKit

@MainActor final class DriveBackup: NSObject, ASWebAuthenticationPresentationContextProviding {
    private let client = "917246801959-hmsopdm4dn524vjkdln79roc6pg0df0j.apps.googleusercontent.com"
    private let scheme = "com.googleusercontent.apps.917246801959-hmsopdm4dn524vjkdln79roc6pg0df0j"
    private let scope = "https://www.googleapis.com/auth/drive.appdata"
    private let defaults = UserDefaults.standard
    private weak var host: UIViewController?
    private let read: () -> String?
    private let apply: (String) -> Void
    private let report: (String) -> Void
    private var auth: ASWebAuthenticationSession?
    private var task: Task<Void, Never>?
    private var busy = false
    private var pending = false
    private var access: String?
    private var expiry = Date.distantPast
    private var notice = ""
    private var enabled: Bool {
        get { defaults.bool(forKey: "retain.drive.enabled") }
        set { defaults.set(newValue, forKey: "retain.drive.enabled") }
    }
    private struct Problem: LocalizedError { let msg: String; var errorDescription: String? { msg } }
    private struct Token: Decodable { let access_token: String; let expires_in: Int; let refresh_token: String? }
    private struct Copy: Decodable { let id: String; let name: String; let modifiedTime: String? }
    private struct Listing: Decodable { let files: [Copy]; let nextPageToken: String? }
    init(host: UIViewController, read: @escaping () -> String?, apply: @escaping (String) -> Void, report: @escaping (String) -> Void) {
        self.host = host; self.read = read; self.apply = apply; self.report = report
        super.init()
    }
    private var query: [String: Any] { [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.demianmax.retain.drive", kSecAttrAccount as String: "refresh"] }
    private func refreshToken() -> String? {
        var q = query; q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var ref: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &ref) == errSecSuccess, let data = ref as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
    private func saveToken(_ token: String) throws {
        let data = Data(token.utf8)
        let result = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if result == errSecSuccess { return }
        guard result == errSecItemNotFound else { throw Problem(msg: "Chaveiro inacessível") }
        var q = query; q[kSecValueData as String] = data; q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        guard SecItemAdd(q as CFDictionary, nil) == errSecSuccess else { throw Problem(msg: "Não foi possível guardar a autorização no Chaveiro, confira a assinatura da IPA") }
    }
    private func publish(_ text: String? = nil) {
        if let text { notice = text }
        let state = refreshToken() == nil ? "Google Drive desconectado" : enabled ? "Backup automático ativo" : "Backup automático pausado"
        let last = (defaults.object(forKey: "retain.drive.last") as? Date).map { "Último backup: " + DateFormatter.localizedString(from: $0, dateStyle: .short, timeStyle: .short) }
        report([state, last ?? "", notice].filter { !$0.isEmpty }.joined(separator: " · "))
    }
    func refresh() { publish(); changed() }
    func changed() {
        guard enabled, refreshToken() != nil else { return }
        if busy { pending = true; return }
        task?.cancel()
        task = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled, let self else { return }
            self.task = nil
            await self.backup(false)
        }
    }
    private func done() {
        busy = false
        if pending { pending = false; changed() }
    }
    private func show(_ title: String, _ text: String, _ actions: [UIAlertAction] = []) {
        guard let host, host.presentedViewController == nil else { return }
        let a = UIAlertController(title: title, message: text, preferredStyle: .alert)
        if actions.isEmpty { a.addAction(UIAlertAction(title: "OK", style: .default)) } else { actions.forEach { a.addAction($0) } }
        host.present(a, animated: true)
    }
    private func fail(_ error: Error, _ manual: Bool) {
        publish(error.localizedDescription)
        if manual { show("Google Drive", error.localizedDescription) }
    }
    func menu() {
        publish()
        guard !busy else { show("Google Drive", "Aguarde a operação em andamento"); return }
        var buttons: [UIAlertAction] = []
        if refreshToken() == nil {
            buttons.append(UIAlertAction(title: "Conectar Google Drive", style: .default) { [weak self] _ in Task { await self?.connect() } })
        } else {
            buttons.append(UIAlertAction(title: "Fazer backup agora", style: .default) { [weak self] _ in Task { await self?.backup(true) } })
            buttons.append(UIAlertAction(title: "Restaurar backup", style: .default) { [weak self] _ in Task { await self?.chooseRestore() } })
            buttons.append(UIAlertAction(title: enabled ? "Pausar backup automático" : "Ativar backup automático", style: .default) { [weak self] _ in
                guard let self else { return }; self.enabled.toggle(); self.publish(""); self.changed()
            })
            buttons.append(UIAlertAction(title: "Reconectar conta", style: .default) { [weak self] _ in Task { await self?.connect() } })
            buttons.append(UIAlertAction(title: "Desconectar", style: .destructive) { [weak self] _ in
                guard let self else { return }; self.enabled = false; self.task?.cancel(); self.access = nil
                let r = SecItemDelete(self.query as CFDictionary)
                self.publish(r == errSecSuccess || r == errSecItemNotFound ? "Autorização local removida" : "Não foi possível remover autorização")
            })
        }
        if defaults.string(forKey: "retain.drive.undo") != nil {
            buttons.append(UIAlertAction(title: "Desfazer restauração", style: .default) { [weak self] _ in
                Task { try? await Task.sleep(nanoseconds: 400_000_000); self?.undo() }
            })
        }
        buttons.append(UIAlertAction(title: "Fechar", style: .cancel))
        show("Backup Google Drive", "Cópias privadas. Backup automático após alterações com o app aberto e ao abrir em outro dia. Configurações independentes do widget não são incluídas.", buttons)
    }
    private func b64(_ data: Data) -> String { data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
    private func random() throws -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        let count = bytes.count
        guard SecRandomCopyBytes(kSecRandomDefault, count, &bytes) == errSecSuccess else { throw Problem(msg: "Falha de segurança") }
        return b64(Data(bytes))
    }
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor { host?.view.window ?? ASPresentationAnchor() }
    private func login() async throws -> Token {
        let verifier = try random(), state = try random(), redirect = scheme + ":/oauth2redirect"
        var c = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        c.queryItems = [
            .init(name: "client_id", value: client), .init(name: "redirect_uri", value: redirect),
            .init(name: "response_type", value: "code"), .init(name: "scope", value: scope),
            .init(name: "code_challenge", value: b64(Data(SHA256.hash(data: Data(verifier.utf8))))),
            .init(name: "code_challenge_method", value: "S256"), .init(name: "state", value: state),
            .init(name: "access_type", value: "offline"), .init(name: "prompt", value: "consent select_account")
        ]
        let url: URL = try await withCheckedThrowingContinuation { continuation in
            let s = ASWebAuthenticationSession(url: c.url!, callbackURLScheme: scheme) { url, error in
                if let url { continuation.resume(returning: url) }
                else { continuation.resume(throwing: error ?? Problem(msg: "Login cancelado")) }
            }
            auth = s; s.presentationContextProvider = self
            if !s.start() { continuation.resume(throwing: Problem(msg: "Não foi possível abrir o login Google")) }
        }
        auth = nil
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard url.scheme == scheme, url.path == "/oauth2redirect", items.first(where: { $0.name == "state" })?.value == state,
              let code = items.first(where: { $0.name == "code" })?.value else { throw Problem(msg: "Autorização Google recusada ou inválida") }
        return try await token(["client_id": client, "redirect_uri": redirect, "grant_type": "authorization_code", "code": code, "code_verifier": verifier])
    }
    private func token(_ params: [String: String]) async throws -> Token {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        let form = params.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")" }.joined(separator: "&")
        var req = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        req.httpMethod = "POST"; req.httpBody = Data(form.utf8)
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { throw Problem(msg: "Autorização expirada ou inválida, use Reconectar conta") }
        return try JSONDecoder().decode(Token.self, from: data)
    }
    private func bearer() async throws -> String {
        if let access, expiry > Date().addingTimeInterval(60) { return access }
        guard let refresh = refreshToken() else { throw Problem(msg: "Conecte sua conta Google primeiro") }
        let t = try await token(["client_id": client, "grant_type": "refresh_token", "refresh_token": refresh])
        if let r = t.refresh_token { try saveToken(r) }
        access = t.access_token; expiry = Date().addingTimeInterval(Double(t.expires_in))
        return t.access_token
    }
    private func request(_ url: URL, method: String = "GET", type: String? = nil, body: Data? = nil) async throws -> Data {
        for attempt in 0...1 {
            var r = URLRequest(url: url); r.httpMethod = method; r.httpBody = body; r.timeoutInterval = 30
            r.setValue("Bearer " + (try await bearer()), forHTTPHeaderField: "Authorization")
            if let type { r.setValue(type, forHTTPHeaderField: "Content-Type") }
            let (data, response) = try await URLSession.shared.data(for: r)
            guard let http = response as? HTTPURLResponse else { throw Problem(msg: "Resposta inválida do Drive") }
            if (200..<300).contains(http.statusCode) { return data }
            if http.statusCode == 401 && attempt == 0 { access = nil; continue }
            throw Problem(msg: "Google Drive: erro \(http.statusCode). Tente novamente ou reconecte")
        }
        throw Problem(msg: "Google Drive indisponível")
    }
    private func list() async throws -> [Copy] {
        var all: [Copy] = [], page: String?
        repeat {
            var c = URLComponents(string: "https://www.googleapis.com/drive/v3/files")!
            c.queryItems = [.init(name: "spaces", value: "appDataFolder"), .init(name: "q", value: "name contains 'Retain-'"), .init(name: "fields", value: "nextPageToken,files(id,name,modifiedTime)"), .init(name: "orderBy", value: "modifiedTime desc"), .init(name: "pageSize", value: "100")]
            if let page { c.queryItems?.append(.init(name: "pageToken", value: page)) }
            let result = try JSONDecoder().decode(Listing.self, from: try await request(c.url!))
            all += result.files; page = result.nextPageToken
        } while page != nil
        return all.filter { $0.name.hasPrefix("Retain-") && $0.name.hasSuffix(".json") }
    }
    private func connect() async {
        guard !busy else { return }; busy = true; enabled = false; task?.cancel(); publish("Conectando…")
        defer { auth = nil; done() }
        do {
            let t = try await login()
            guard let refresh = t.refresh_token else { throw Problem(msg: "Google não forneceu autorização permanente; reconecte sua conta") }
            try saveToken(refresh)
            access = t.access_token; expiry = Date().addingTimeInterval(Double(t.expires_in))
            defaults.removeObject(forKey: "retain.drive.hash"); defaults.removeObject(forKey: "retain.drive.last")
            let existing = try await list()
            if existing.isEmpty { enabled = true; pending = true; publish("Conta conectada") }
            else {
                publish("Backups encontrados. Escolha restaurar ou ativar")
                show("Backups encontrados", "Nenhum backup existente será substituído sem sua decisão.", [
                    UIAlertAction(title: "Restaurar backup", style: .default) { [weak self] _ in Task { await self?.chooseRestore() } },
                    UIAlertAction(title: "Usar dados deste iPhone", style: .default) { [weak self] _ in self?.enabled = true; self?.changed() },
                    UIAlertAction(title: "Agora não", style: .cancel)
                ])
            }
        } catch { fail(error, true) }
    }
    private func valid(_ value: String) -> Bool {
        guard let x = (try? JSONSerialization.jsonObject(with: Data(value.utf8))) as? [String: Any],
              let tricks = x["tricks"] as? [[String: Any]], let shows = x["shows"] as? [[String: Any]] else { return false }
        return tricks.allSatisfy { $0["id"] is String && $0["name"] is String } && shows.allSatisfy { $0["name"] is String && $0["ids"] is [Any] && $0["done"] is [Any] }
    }
    private func backup(_ manual: Bool) async {
        guard !busy, (manual || enabled), let value = read(), valid(value) else { return }
        busy = true; defer { done() }
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        let today = f.string(from: Date())
        let device = defaults.string(forKey: "retain.drive.device") ?? UUID().uuidString.lowercased()
        defaults.set(device, forKey: "retain.drive.device")
        let name = "Retain-" + today + "-" + device + ".json", data = Data(value.utf8)
        let hash = today + b64(Data(SHA256.hash(data: data)))
        if !manual, defaults.string(forKey: "retain.drive.hash") == hash { return }
        publish("Salvando…")
        do {
            let copies = try await list()
            if let existing = copies.first(where: { $0.name == name }) {
                _ = try await request(URL(string: "https://www.googleapis.com/upload/drive/v3/files/\(existing.id)?uploadType=media")!, method: "PATCH", type: "application/json", body: data)
            } else {
                let boundary = "retain_" + UUID().uuidString
                let metadata = try JSONSerialization.data(withJSONObject: ["name": name, "parents": ["appDataFolder"], "mimeType": "application/json"])
                var body = Data("--\(boundary)\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n".utf8)
                body.append(metadata); body.append(Data("\r\n--\(boundary)\r\nContent-Type: application/json\r\n\r\n".utf8))
                body.append(data); body.append(Data("\r\n--\(boundary)--\r\n".utf8))
                _ = try await request(URL(string: "https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart")!, method: "POST", type: "multipart/related; boundary=\(boundary)", body: body)
            }
            defaults.set(hash, forKey: "retain.drive.hash"); defaults.set(Date(), forKey: "retain.drive.last"); publish("Backup salvo")
            if manual { show("Backup salvo", "Seus dados foram enviados ao Google Drive") }
        } catch { fail(error, manual) }
    }
    private func chooseRestore() async {
        guard !busy else { return }; busy = true; defer { done() }
        do {
            let files = try await list()
            if files.isEmpty { show("Restaurar backup", "Nenhum backup encontrado"); return }
            var actions: [UIAlertAction] = files.prefix(30).map { file in
                let label = file.modifiedTime.flatMap { ISO8601DateFormatter().date(from: $0) }.map { DateFormatter.localizedString(from: $0, dateStyle: .short, timeStyle: .short) } ?? String(file.name.dropFirst(7).prefix(10))
                return UIAlertAction(title: label, style: .default) { [weak self] _ in
                    Task { try? await Task.sleep(nanoseconds: 400_000_000); self?.confirm(file) }
                }
            }
            actions.append(UIAlertAction(title: "Cancelar", style: .cancel))
            show("Restaurar backup", "Escolha uma das 30 cópias mais recentes", actions)
        } catch { fail(error, true) }
    }
    private func confirm(_ file: Copy) {
        show("Substituir dados locais?", "Uma cópia local anterior será guardada para desfazer.", [
            UIAlertAction(title: "Restaurar", style: .destructive) { [weak self] _ in Task { await self?.restore(file) } },
            UIAlertAction(title: "Cancelar", style: .cancel)
        ])
    }
    private func restore(_ file: Copy) async {
        guard !busy else { return }; busy = true; defer { done() }
        do {
            let bytes = try await request(URL(string: "https://www.googleapis.com/drive/v3/files/\(file.id)?alt=media")!)
            guard let value = String(data: bytes, encoding: .utf8), valid(value) else { throw Problem(msg: "Backup inválido, dados locais preservados") }
            enabled = false; task?.cancel()
            if let old = read() { defaults.set(old, forKey: "retain.drive.undo") }
            apply(value); publish("Restauração solicitada, confira os dados e reative o backup")
        } catch { fail(error, true) }
    }
    private func undo() {
        guard let value = defaults.string(forKey: "retain.drive.undo"), valid(value) else { return }
        show("Desfazer restauração?", "Substituir os dados atuais pela cópia local anterior?", [
            UIAlertAction(title: "Desfazer", style: .destructive) { [weak self] _ in
                guard let self else { return }; self.enabled = false; self.task?.cancel(); self.apply(value); self.publish("Cópia local recuperada")
            }, UIAlertAction(title: "Cancelar", style: .cancel)
        ])
    }
}
