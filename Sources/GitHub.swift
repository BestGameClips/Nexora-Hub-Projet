import SwiftUI
import Security
struct Repo: Decodable, Identifiable { let id: Int; let full_name: String; let html_url: URL; let description: String? }
enum TokenStore {
    static let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "net.nexora.code.mobile", kSecAttrAccount as String: "github"]
    static func read() -> String { var q = query; q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne; var result: CFTypeRef?; guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return "" }; return String(data: data, encoding: .utf8) ?? "" }
    static func save(_ token: String) throws { let data = Data(token.utf8); let status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary); if status == errSecItemNotFound { var q = query; q[kSecValueData as String] = data; q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly; guard SecItemAdd(q as CFDictionary, nil) == errSecSuccess else { throw CocoaError(.fileWriteUnknown) } } else if status != errSecSuccess { throw CocoaError(.fileWriteUnknown) } }
    static func clear() { SecItemDelete(query as CFDictionary) }
}
struct GitHubView: View {
    @State private var token = ""
    @State private var repos: [Repo] = []
    @State private var error = ""
    @State private var busy = false
    @State private var connected = false
    var body: some View { NavigationStack { List { Section("Connexion GitHub") { SecureField("Jeton personnel GitHub", text: $token).textInputAutocapitalization(.never).autocorrectionDisabled(); Button("Enregistrer et connecter") { Task { do { try TokenStore.save(token.trimmingCharacters(in: .whitespacesAndNewlines)); token = ""; await load() } catch { self.error = error.localizedDescription } } }.disabled(token.isEmpty || busy); if connected { Button("Déconnecter", role: .destructive) { TokenStore.clear(); repos = []; connected = false } }; Link("Créer un jeton à permissions limitées", destination: URL(string: "https://github.com/settings/personal-access-tokens")!) }; Section("Dépôts accessibles") { if busy { ProgressView() }; ForEach(repos) { repo in Link(destination: repo.html_url) { VStack(alignment: .leading) { Text(repo.full_name).font(.headline); if let desc = repo.description { Text(desc).font(.caption).foregroundStyle(.secondary) } } } }; if !error.isEmpty { Text(error).foregroundStyle(.red) } } }.navigationTitle("GitHub").refreshable { await load() }.task { if !TokenStore.read().isEmpty { await load() } } } }
    @MainActor func load() async { guard !busy else { return }; busy = true; defer { busy = false }; error = ""; do { var req = URLRequest(url: URL(string: "https://api.github.com/user/repos?per_page=100&sort=updated")!); req.setValue("Bearer \(TokenStore.read())", forHTTPHeaderField: "Authorization"); req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept"); let (data, response) = try await URLSession.shared.data(for: req); guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { error = "Connexion refusée ou API indisponible."; return }; repos = try JSONDecoder().decode([Repo].self, from: data); connected = true } catch { self.error = error.localizedDescription } }
}
