import SwiftUI
import WebKit
import UniformTypeIdentifiers
@main struct NexoraApp: App {
    var body: some Scene { WindowGroup { Home() } }
}
struct Home: View {
    @AppStorage("theme") private var theme = NexoraTheme.discord.rawValue
    @AppStorage("accent") private var accent = NexoraAccent.blurple.rawValue
    @State private var tab = 0
    @StateObject private var updates = Updates()
    @State private var dismissedUpdate = false
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        TabView(selection: $tab) {
            Dashboard(tab: $tab).tabItem { Label("Accueil", systemImage: "house.fill") }.tag(0)
            Projects().tabItem { Label("Projets", systemImage: "folder") }.tag(1)
            GitHubView().tabItem { Label("GitHub", systemImage: "arrow.triangle.branch") }.tag(2)
            NavigationStack { List { Section { NavigationLink { LocalProfile() } label: { HStack { ProfileAvatar(); Text("Mon profil") } }; NavigationLink("Apparence et éditeur") { AppearanceSettings() }; NavigationLink("Mises à jour") { UpdateSettings(updates: updates) } }; Section("À propos") { Text("Nexora Code • " + updates.current) } }.navigationTitle("Réglages") }.tabItem { Label("Profil", systemImage: "person.crop.circle") }.tag(3)
        }.tint((NexoraAccent(rawValue: accent) ?? .blurple).color).preferredColorScheme((NexoraTheme(rawValue: theme) ?? .discord).scheme).task { await updates.check() }.onChange(of: scenePhase) { _, phase in if phase == .active { Task { await updates.check() } } }.alert("Mise à jour disponible", isPresented: Binding(get: { updates.release != nil && !dismissedUpdate }, set: { if !$0 { dismissedUpdate = true } })) { if let release = updates.release { Button("Voir la version") { openURL(release.html_url) } }; Button("Plus tard", role: .cancel) { dismissedUpdate = true } } message: { Text(updates.status) }
    }
}
struct Projects: View {
    @State private var folders: [URL] = []
    @State private var query = ""
    @State private var name = ""
    @State private var creating = false
    @State private var error = ""
    private var root: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Projects", isDirectory: true) }
    func refresh() { do { try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true); folders = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey]).filter { $0.hasDirectoryPath }.sorted { $0.lastPathComponent < $1.lastPathComponent } } catch { self.error = error.localizedDescription } }
    var body: some View {
        NavigationStack { List { if folders.isEmpty { ContentUnavailableView("Aucun projet", systemImage: "folder.badge.plus", description: Text("Crée ton premier projet local.")) }; ForEach(folders.filter { query.isEmpty || $0.lastPathComponent.localizedCaseInsensitiveContains(query) }, id: \.self) { url in NavigationLink { Browser(folder: url) } label: { Label(url.lastPathComponent, systemImage: "folder.fill") } }; if !error.isEmpty { Text(error).foregroundStyle(.red) } }.navigationTitle("Nexora Code").searchable(text: $query).toolbar { Button { creating = true } label: { Image(systemName: "plus") } }.alert("Nouveau projet", isPresented: $creating) { TextField("Nom", text: $name); Button("Créer") { do { let url = try safeChild(root, name); try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false); name = ""; refresh() } catch { self.error = error.localizedDescription } }; Button("Annuler", role: .cancel) {} }.onAppear(perform: refresh) }
    }
}
func safeChild(_ folder: URL, _ raw: String) throws -> URL {
    let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty, name != ".", name != "..", !name.contains("/"), !name.contains("\\"), !name.contains("\0") else { throw CocoaError(.fileWriteInvalidFileName) }
    return folder.appendingPathComponent(name)
}
struct Browser: View {
    let folder: URL
    @State private var items: [URL] = []
    @State private var query = ""
    @State private var target: URL?
    @State private var rename = ""
    @State private var renaming = false
    @State private var deleting = false
    @State private var name = ""
    @State private var adding = false
    @State private var directory = false
    @State private var importing = false
    @State private var error = ""
    func refresh() { do { items = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]).sorted { $0.lastPathComponent < $1.lastPathComponent } } catch { self.error = error.localizedDescription } }
    var body: some View {
        List { ForEach(items.filter { query.isEmpty || $0.lastPathComponent.localizedCaseInsensitiveContains(query) }, id: \.self) { url in NavigationLink { if url.hasDirectoryPath { Browser(folder: url) } else { Editor(file: url) } } label: { Label(url.lastPathComponent, systemImage: url.hasDirectoryPath ? "folder" : "doc.text") }.contextMenu { Button("Renommer", systemImage: "pencil") { target = url; rename = url.lastPathComponent; renaming = true }; Button("Dupliquer", systemImage: "plus.square.on.square") { do { let ext = url.pathExtension; let base = url.deletingPathExtension().lastPathComponent; let copy = base + "-copie-" + String(UUID().uuidString.prefix(6)) + (ext.isEmpty ? "" : "." + ext); try FileManager.default.copyItem(at: url, to: safeChild(folder, copy)); refresh() } catch { self.error = error.localizedDescription } }; ShareLink(item: url); Button("Supprimer", systemImage: "trash", role: .destructive) { target = url; deleting = true } } }; if !error.isEmpty { Text(error).foregroundStyle(.red) } }.navigationTitle(folder.lastPathComponent).searchable(text: $query).alert("Renommer", isPresented: $renaming) { TextField("Nom", text: $rename); Button("Enregistrer") { if let target { do { try FileManager.default.moveItem(at: target, to: safeChild(folder, rename)); refresh() } catch { self.error = error.localizedDescription } } }; Button("Annuler", role: .cancel) {} }.confirmationDialog("Supprimer définitivement ?", isPresented: $deleting, titleVisibility: .visible) { Button("Supprimer", role: .destructive) { if let target { do { try FileManager.default.removeItem(at: target); refresh() } catch { self.error = error.localizedDescription } } }; Button("Annuler", role: .cancel) {} }.toolbar { Menu { Button("Nouveau fichier") { directory = false; adding = true }; Button("Nouveau dossier") { directory = true; adding = true }; Button("Importer un fichier") { importing = true } } label: { Image(systemName: "plus") } }.alert(directory ? "Nouveau dossier" : "Nouveau fichier", isPresented: $adding) { TextField("Nom", text: $name); Button("Créer") { do { let url = try safeChild(folder, name); guard !FileManager.default.fileExists(atPath: url.path) else { throw CocoaError(.fileWriteFileExists) }; if directory { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false) } else { try Data().write(to: url, options: .withoutOverwriting) }; name = ""; refresh() } catch { self.error = error.localizedDescription } }; Button("Annuler", role: .cancel) {} }.fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in do { let url = try result.get(); let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }; try FileManager.default.copyItem(at: url, to: safeChild(folder, url.lastPathComponent)); refresh() } catch { self.error = error.localizedDescription } }.onAppear(perform: refresh)
    }
}
struct Editor: View {
    let file: URL
    @State private var code = ""
    @State private var original = ""
    @State private var loaded = false
    @State private var error = ""
    @State private var preview = false
    @AppStorage("editor.autosave") private var autosave = true
    @State private var saveTask: Task<Void, Never>?
    @State private var find = ""
    @State private var replacement = ""
    @State private var searching = false
    private func save() { guard loaded, code != original else { return }; do { try code.write(to: file, atomically: true, encoding: .utf8); original = code; error = "" } catch { self.error = error.localizedDescription } }
    var body: some View {
        VStack(spacing: 0) { HStack { Text(file.pathExtension.uppercased()).font(.caption.bold()).foregroundStyle(.purple); Spacer(); Text("\(code.components(separatedBy: "\n").count) lignes").font(.caption); if code != original { Text("Modifié").font(.caption).foregroundStyle(.orange) } }.padding(10); if searching { VStack { TextField("Rechercher", text: $find).textFieldStyle(.roundedBorder); TextField("Remplacer par", text: $replacement).textFieldStyle(.roundedBorder); HStack { Text(find.isEmpty ? "0 résultat" : "\(max(0, code.components(separatedBy: find).count - 1)) résultat(s)"); Spacer(); Button("Tout remplacer") { if !find.isEmpty { code = code.replacingOccurrences(of: find, with: replacement) } }.disabled(find.isEmpty || !loaded) } }.padding(8) }; if loaded { HighlightEditor(text: $code) } else { ContentUnavailableView("Fichier indisponible", systemImage: "doc.badge.ellipsis") }; if !error.isEmpty { Text(error).foregroundStyle(.red).padding() } }.navigationTitle(file.lastPathComponent).navigationBarTitleDisplayMode(.inline).toolbar { Button { searching.toggle() } label: { Image(systemName: "magnifyingglass") }; if file.pathExtension.lowercased() == "html" { Button { preview = true } label: { Image(systemName: "eye") }.disabled(!loaded) }; Button("Sauver") { do { try code.write(to: file, atomically: true, encoding: .utf8); original = code; error = "" } catch { self.error = error.localizedDescription } }.disabled(!loaded || code == original) }.onChange(of: code) { _, _ in saveTask?.cancel(); if autosave && loaded { saveTask = Task { try? await Task.sleep(nanoseconds: 600_000_000); if !Task.isCancelled { save() } } } }.onDisappear { saveTask?.cancel(); if autosave { save() } }.sheet(isPresented: $preview) { NavigationStack { HTMLPreview(html: code).navigationTitle("Aperçu HTML").toolbar { Button("Fermer") { preview = false } } } }.task { do { let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0; guard size <= 1_000_000 else { throw CocoaError(.fileReadTooLarge) }; code = try String(contentsOf: file, encoding: .utf8); original = code; loaded = true } catch { self.error = error.localizedDescription } }
    }
}
struct HighlightEditor: UIViewRepresentable {
    @Binding var text: String
    @AppStorage("theme") private var theme = NexoraTheme.discord.rawValue
    @AppStorage("editor.font") private var font = 14.0
    @Environment(\.colorScheme) private var scheme
    var editorBackground: UIColor { (NexoraTheme(rawValue: theme) ?? .discord).background }
    var editorForeground: UIColor { scheme == .light ? .black : .white }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> UITextView { let v = UITextView(); v.backgroundColor = editorBackground; v.autocorrectionType = .no; v.autocapitalizationType = .none; v.smartQuotesType = .no; v.smartDashesType = .no; v.delegate = context.coordinator; v.textContainerInset = UIEdgeInsets(top: 12, left: 8, bottom: 12, right: 8); context.coordinator.paint(v, text); return v }
    func updateUIView(_ v: UITextView, context: Context) { let changed = context.coordinator.parent.font != font || context.coordinator.parent.theme != theme || context.coordinator.parent.scheme != scheme; context.coordinator.parent = self; v.backgroundColor = editorBackground; if v.text != text || changed { context.coordinator.paint(v, text) } }
    class Coordinator: NSObject, UITextViewDelegate {
        var parent: HighlightEditor
        init(_ parent: HighlightEditor) { self.parent = parent }
        func textViewDidChange(_ v: UITextView) { parent.text = v.text; if v.markedTextRange == nil { paint(v, v.text) } }
        func paint(_ v: UITextView, _ text: String) { let selection = v.selectedRange; let result = NSMutableAttributedString(string: text, attributes: [.font: UIFont.monospacedSystemFont(ofSize: CGFloat(parent.font), weight: .regular), .foregroundColor: parent.editorForeground]); let range = NSRange(text.startIndex..., in: text); let patterns: [(String, UIColor)] = [(#"\b(let|var|func|class|struct|import|return|if|else|for|while|const|function|public|private|def|async|await|true|false|null)\b"#, .systemPurple), (#"\b\d+(\.\d+)?\b"#, .systemOrange), (#"</?[A-Za-z][^>]*>"#, .systemTeal), (#"\"[^\"\n]*\"|'[^'\n]*'"#, .systemGreen), (#"//[^\n]*|#[^\n]*"#, .systemGray)]; for (pattern, color) in patterns { if let regex = try? NSRegularExpression(pattern: pattern) { for match in regex.matches(in: text, range: range) { result.addAttribute(.foregroundColor, value: color, range: match.range) } } }; v.attributedText = result; if NSMaxRange(selection) <= result.length { v.selectedRange = selection }; v.typingAttributes = [.font: UIFont.monospacedSystemFont(ofSize: CGFloat(parent.font), weight: .regular), .foregroundColor: parent.editorForeground] }
    }
}
struct HTMLPreview: UIViewRepresentable {
    let html: String
    func makeUIView(context: Context) -> WKWebView { let config = WKWebViewConfiguration(); config.defaultWebpagePreferences.allowsContentJavaScript = false; config.websiteDataStore = .nonPersistent(); let view = WKWebView(frame: .zero, configuration: config); view.navigationDelegate = context.coordinator; return view }
    func makeCoordinator() -> Gate { Gate() }
    func updateUIView(_ view: WKWebView, context: Context) { view.loadHTMLString("<meta http-equiv='Content-Security-Policy' content=\"default-src 'none'; style-src 'unsafe-inline'; img-src data:;\">" + html, baseURL: nil) }
    class Gate: NSObject, WKNavigationDelegate { func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) { decisionHandler(navigationAction.request.url?.scheme == "about" ? .allow : .cancel) } }
}
