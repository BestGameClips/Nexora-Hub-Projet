import SwiftUI
import Foundation

struct NexoraRelease: Decodable {
    let tag_name: String
    let html_url: URL
    let body: String?
    let assets: [Asset]
    struct Asset: Decodable { let name: String; let browser_download_url: URL }
}
@MainActor final class Updates: ObservableObject {
    @Published var release: NexoraRelease?
    @Published var status = "Vérification en attente"
    @Published var busy = false
    var current: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.1" }
    func check() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            var request = URLRequest(url: URL(string: "https://api.github.com/repos/BestGameClips/Nexora-Hub-Projet/releases/latest")!)
            request.timeoutInterval = 15
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
            if http.statusCode == 404 { status = "Aucune version publiée"; return }
            guard http.statusCode == 200 else { throw URLError(.badServerResponse) }
            let candidate = try JSONDecoder().decode(NexoraRelease.self, from: data)
            let version = candidate.tag_name.hasPrefix("v") ? String(candidate.tag_name.dropFirst()) : candidate.tag_name
            guard version.split(separator: ".").count == 3, version.split(separator: ".").allSatisfy({ Int($0) != nil }) else { status = "Version non reconnue"; return }
            if version.compare(current, options: .numeric) == .orderedDescending, candidate.assets.contains(where: { $0.name == "NexoraCode-unsigned.ipa" }) {
                release = candidate
                status = "Mise à jour disponible : " + version
            } else { release = nil; status = "Application à jour" }
        } catch { status = "Vérification impossible. Réessaie plus tard." }
    }
}
struct UpdateSettings: View {
    @ObservedObject var updates: Updates
    var body: some View {
        Form {
            Section("Nexora Code") { Text("Version " + updates.current); Text("Les jetons GitHub sont conservés dans le trousseau iOS.") }
            Section("Mises à jour") {
                Text(updates.status)
                Button("Rechercher une mise à jour") { Task { await updates.check() } }.disabled(updates.busy)
                if updates.busy { ProgressView() }
                if let release = updates.release {
                    if let notes = release.body { Text(notes).font(.caption) }
                    Link("Ouvrir la release GitHub", destination: release.html_url)
                    Text("Télécharge l’IPA puis importe-le dans AltStore Classic pour signer et installer la mise à jour. Ne supprime pas l’application existante.").font(.caption)
                }
            }
        }.navigationTitle("Réglages")
    }
}
