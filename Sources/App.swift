import SwiftUI
import WebKit
import UniformTypeIdentifiers
@main struct NexoraApp: App {
    var body: some Scene { WindowGroup { Home().preferredColorScheme(.dark) } }
}
struct Home: View {
    @StateObject private var updates = Updates()
    @State private var dismissedUpdate = false
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        TabView {
            Projects().tabItem { Label("Projets", systemImage: "folder") }
            GitHubView().tabItem { Label("GitHub", systemImage: "arrow.triangle.branch") }
            NavigationStack { UpdateSettings(updates: updates) }.tabItem { Label("Réglages", systemImage: "gear") }
        }.tint(.purple).task { await updates.check() }.onChange(of: scenePhase) { _, phase in if phase == .active { Task { await updates.check() } } }.alert("Mise à jour disponible", isPresented: Binding(get: { updates.release != nil && !dismissedUpdate }, set: { if !$0 { dismissedUpdate = true } })) { if let release = updates.release { Button("Voir la version") { openURL(release.html_url) } }; Button("Plus tard", role: .cancel) { dismissedUpdate = true } } message: { Text(updates.status) }
    }
}
struct Projects: View {
    @State private var folders: [URL] = []
    @State private var name = ""
    @State private var creating = false
    @State private var error = ""
    private var root: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Projects", isDirectory: true) }
    func refresh() { do { try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true); folders = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey]).filter { $0.hasDirectoryPath }.sorted { $0.lastPathComponent < $1.lastPathComponent } } catch { self.error = error.localizedDescription } }
    var body: some View {
        NavigationStack { List { if folders.isEmpty { ContentUnavailableView("Aucun projet", systemImage: "folder.badge.plus", description: Text("Crée ton premier projet local.")) }; ForEach(folders, id: \.self) { url in NavigationLink { Browser(folder: url) } label: { Label(url.lastPathComponent, systemImage: "folder.fill") } }; if !error.isEmpty { Text(error).foregroundStyle(.red) } }.navigationTitle("Nexora Code").toolbar { Button { creating = true } label: { Image(systemName: "plus") } }.alert("Nouveau projet", isPresented: $creating) { TextField("Nom", text: $name); Button("Créer") { do { let url = try safeChild(root, name); try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false); name = ""; refresh() } catch { self.error = error.localizedDescription } }; Button("Annuler", role: .cancel) {} }.onAppear(perform: refresh) }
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
    @State private var name = ""
    @State private var adding = false
    @State private var directory = false
    @State private var importing = false
    @State private var error = ""
    func refresh() { do { items = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]).sorted { $0.lastPathComponent < $1.lastPathComponent } } catch { self.error = error.localizedDescription } }
    var body: some View {
        List { ForEach(items, id: \.self) { url in NavigationLink { if url.hasDirectoryPath { Browser(folder: url) } else { Editor(file: url) } } label: { Label(url.lastPathComponent, systemImage: url.hasDirectoryPath ? "folder" : "doc.text") } }; if !error.isEmpty { Text(error).foregroundStyle(.red) } }.navigationTitle(folder.lastPathComponent).toolbar { Menu { Button("Nouveau fichier") { directory = false; adding = true }; Button("Nouveau dossier") { directory = true; adding = true }; Button("Importer un fichier") { importing = true } } label: { Image(systemName: "plus") } }.alert(directory ? "Nouveau dossier" : "Nouveau fichier", isPresented: $adding) { TextField("Nom", text: $name); Button("Créer") { do { let url = try safeChild(folder, name); guard !FileManager.default.fileExists(atPath: url.path) else { throw CocoaError(.fileWriteFileExists) }; if directory { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false) } else { try Data().write(to: url, options: .withoutOverwriting) }; name = ""; refresh() } catch { self.error = error.localizedDescription } }; Button("Annuler", role: .cancel) {} }.fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in do { let url = try result.get(); let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }; try FileManager.default.copyItem(at: url, to: safeChild(folder, url.lastPathComponent)); refresh() } catch { self.error = error.localizedDescription } }.onAppear(perform: refresh)
    }
}
struct Editor: View {
    let file: URL
    @State private var code = ""
    @State private var original = ""
    @State private var loaded = false
    @State private var error = ""
    @State private var preview = false
    var body: some View {
        VStack(spacing: 0) { HStack { Text(file.pathExtension.uppercased()).font(.caption.bold()).foregroundStyle(.purple); Spacer(); Text("\(code.components(separatedBy: "\n").count) lignes").font(.caption); if code != original { Text("Modifié").font(.caption).foregroundStyle(.orange) } }.padding(10); if loaded { HighlightEditor(text: $code) } else { ContentUnavailableView("Fichier indisponible", systemImage: "doc.badge.ellipsis") }; if !error.isEmpty { Text(error).foregroundStyle(.red).padding() } }.navigationTitle(file.lastPathComponent).navigationBarTitleDisplayMode(.inline).toolbar { if file.pathExtension.lowercased() == "html" { Button { preview = true } label: { Image(systemName: "eye") }.disabled(!loaded) }; Button("Sauver") { do { try code.write(to: file, atomically: true, encoding: .utf8); original = code; error = "" } catch { self.error = error.localizedDescription } }.disabled(!loaded || code == original) }.sheet(isPresented: $preview) { NavigationStack { HTMLPreview(html: code).navigationTitle("Aperçu HTML").toolbar { Button("Fermer") { preview = false } } } }.task { do { let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0; guard size <= 1_000_000 else { throw CocoaError(.fileReadTooLarge) }; code = try String(contentsOf: file, encoding: .utf8); original = code; loaded = true } catch { self.error = error.localizedDescription } }
    }
}
struct HighlightEditor: UIViewRepresentable {
    @Binding var text: String
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> UITextView { let v = UITextView(); v.backgroundColor = UIColor(red: 0.07, green: 0.08, blue: 0.12, alpha: 1); v.autocorrectionType = .no; v.autocapitalizationType = .none; v.smartQuotesType = .no; v.smartDashesType = .no; v.delegate = context.coordinator; v.textContainerInset = UIEdgeInsets(top: 12, left: 8, bottom: 12, right: 8); context.coordinator.paint(v, text); return v }
    func updateUIView(_ v: UITextView, context: Context) { context.coordinator.parent = self; if v.text != text { context.coordinator.paint(v, text) } }
    class Coordinator: NSObject, UITextViewDelegate {
        var parent: HighlightEditor
        init(_ parent: HighlightEditor) { self.parent = parent }
        func textViewDidChange(_ v: UITextView) { parent.text = v.text; if v.markedTextRange == nil { paint(v, v.text) } }
        func paint(_ v: UITextView, _ text: String) { let selection = v.selectedRange; let result = NSMutableAttributedString(string: text, attributes: [.font: UIFont.monospacedSystemFont(ofSize: 14, weight: .regular), .foregroundColor: UIColor.white]); let range = NSRange(text.startIndex..., in: text); let patterns: [(String, UIColor)] = [(#"\b(let|var|func|class|struct|import|return|if|else|for|while|const|function|public|private|def|async|await|true|false|null)\b"#, .systemPurple), (#"\b\d+(\.\d+)?\b"#, .systemOrange), (#"</?[A-Za-z][^>]*>"#, .systemTeal), (#"\"[^\"\n]*\"|'[^'\n]*'"#, .systemGreen), (#"//[^\n]*|#[^\n]*"#, .systemGray)]; for (pattern, color) in patterns { if let regex = try? NSRegularExpression(pattern: pattern) { for match in regex.matches(in: text, range: range) { result.addAttribute(.foregroundColor, value: color, range: match.range) } } }; v.attributedText = result; if NSMaxRange(selection) <= result.length { v.selectedRange = selection }; v.typingAttributes = [.font: UIFont.monospacedSystemFont(ofSize: 14, weight: .regular), .foregroundColor: UIColor.white] }
    }
}
struct HTMLPreview: UIViewRepresentable {
    let html: String
    func makeUIView(context: Context) -> WKWebView { let config = WKWebViewConfiguration(); config.defaultWebpagePreferences.allowsContentJavaScript = false; config.websiteDataStore = .nonPersistent(); let view = WKWebView(frame: .zero, configuration: config); view.navigationDelegate = context.coordinator; return view }
    func makeCoordinator() -> Gate { Gate() }
    func updateUIView(_ view: WKWebView, context: Context) { view.loadHTMLString("<meta http-equiv='Content-Security-Policy' content=\"default-src 'none'; style-src 'unsafe-inline'; img-src data:;\">" + html, baseURL: nil) }
    class Gate: NSObject, WKNavigationDelegate { func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) { decisionHandler(navigationAction.request.url?.scheme == "about" ? .allow : .cancel) } }
}
