import SwiftUI
import PhotosUI
import UIKit

enum NexoraTheme: String, CaseIterable, Identifiable {
    case discord = "Discord", midnight = "Midnight", amoled = "AMOLED", light = "Clair", system = "Système"
    var id: String { rawValue }
    var scheme: ColorScheme? { self == .system ? nil : self == .light ? .light : .dark }
    var background: UIColor {
        switch self {
        case .discord: return UIColor(red: 0.19, green: 0.20, blue: 0.22, alpha: 1)
        case .midnight: return UIColor(red: 0.07, green: 0.08, blue: 0.12, alpha: 1)
        case .amoled: return .black
        case .light: return .white
        case .system: return .systemBackground
        }
    }
    var surface: Color { Color(uiColor: background) }
}
enum NexoraAccent: String, CaseIterable, Identifiable {
    case blurple = "Blurple", violet = "Violet", blue = "Bleu", mint = "Menthe", orange = "Orange", pink = "Rose", red = "Rouge"
    var id: String { rawValue }
    var color: Color {
        switch self {
        case .blurple: return Color(red: 0.345, green: 0.396, blue: 0.949)
        case .violet: return .purple
        case .blue: return .blue
        case .mint: return .mint
        case .orange: return .orange
        case .pink: return .pink
        case .red: return .red
        }
    }
}
struct ProfileAvatar: View {
    @AppStorage("profile.name") private var name = "Développeur"
    @AppStorage("profile.avatar") private var avatar = Data()
    var size: CGFloat = 56
    var body: some View {
        Group {
            if let image = UIImage(data: avatar) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack { Circle().fill(Color.accentColor); Text(String(name.prefix(2)).uppercased()).font(.system(size: size * 0.32, weight: .bold)).foregroundStyle(.white) }
            }
        }.frame(width: size, height: size).clipShape(Circle())
    }
}
struct LocalProfile: View {
    @AppStorage("profile.name") private var name = "Développeur"
    @AppStorage("profile.bio") private var bio = ""
    @AppStorage("profile.status") private var status = "En ligne"
    @AppStorage("profile.avatar") private var avatar = Data()
    @State private var photo: PhotosPickerItem?
    @State private var error = ""
    var body: some View {
        Form {
            Section {
                HStack { ProfileAvatar(size: 76); VStack(alignment: .leading) { Text(name).font(.title2.bold()); Text(status).foregroundStyle(.secondary); Text("Profil local").font(.caption) } }
                PhotosPicker("Modifier la photo", selection: $photo, matching: .images)
                if !avatar.isEmpty { Button("Retirer la photo", role: .destructive) { avatar = Data() } }
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
            }
            Section("Identité") {
                TextField("Pseudo", text: $name)
                TextField("Bio", text: $bio, axis: .vertical).lineLimit(2...5)
                Picker("Statut", selection: $status) { ForEach(["En ligne", "Absent", "Ne pas déranger", "Invisible"], id: \.self) { Text($0) } }
                Text("Ces informations restent sur ton appareil. Aucun compte externe requis.").font(.caption).foregroundStyle(.secondary)
            }
        }.navigationTitle("Mon profil").onChange(of: photo) { _, item in
            Task {
                guard let item else { return }
                do {
                    guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else { throw CocoaError(.fileReadCorruptFile) }
                    let ratio = min(1, 256 / max(image.size.width, image.size.height))
                    let format = UIGraphicsImageRendererFormat(); format.scale = 1
                    let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
                    let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
                    avatar = resized.jpegData(compressionQuality: 0.8) ?? Data(); error = ""
                } catch { self.error = "Impossible de charger cette image." }
            }
        }
    }
}
struct AppearanceSettings: View {
    @AppStorage("theme") private var theme = NexoraTheme.discord.rawValue
    @AppStorage("accent") private var accent = NexoraAccent.blurple.rawValue
    @AppStorage("editor.font") private var font = 14.0
    @AppStorage("editor.autosave") private var autosave = true
    var body: some View {
        Form {
            Section("Apparence") {
                Picker("Thème", selection: $theme) { ForEach(NexoraTheme.allCases) { Text($0.rawValue).tag($0.rawValue) } }
                Picker("Couleur principale", selection: $accent) { ForEach(NexoraAccent.allCases) { item in Label { Text(item.rawValue) } icon: { Image(systemName: "circle.fill").foregroundStyle(item.color) }.tag(item.rawValue) } }
                HStack { ProfileAvatar(); VStack(alignment: .leading) { Text("Nexora Code").font(.headline); Text("Aperçu du thème").foregroundStyle(.secondary) }; Spacer(); Image(systemName: "sparkles").foregroundStyle(Color.accentColor) }.padding(8)
            }
            Section("Éditeur") {
                Stepper("Taille du texte : \(Int(font)) pt", value: $font, in: 10...24)
                Toggle("Sauvegarde automatique", isOn: $autosave)
            }
        }.navigationTitle("Apparence")
    }
}
struct Dashboard: View {
    @AppStorage("profile.name") private var name = "Développeur"
    @Binding var tab: Int
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack { ProfileAvatar(size: 64); VStack(alignment: .leading) { Text("Bonjour,").foregroundStyle(.secondary); Text(name).font(.title.bold()) }; Spacer() }
                    Text("ESPACE DE TRAVAIL").font(.caption.bold()).foregroundStyle(.secondary)
                    tile("Projets", "Fichiers et éditeur de code", "folder.fill", 1)
                    tile("GitHub", "Dépôts et intégrations", "arrow.triangle.branch", 2)
                    tile("Réglages", "Profil, thèmes et mises à jour", "gearshape.fill", 3)
                    Text("Nexora Hub • Developer Edition").font(.caption).foregroundStyle(.secondary)
                }.padding()
            }.navigationTitle("Nexora")
        }
    }
    func tile(_ title: String, _ detail: String, _ icon: String, _ destination: Int) -> some View {
        Button { tab = destination } label: {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.title2).frame(width: 48, height: 48).background(Color.accentColor.opacity(0.18), in: RoundedRectangle(cornerRadius: 16))
                VStack(alignment: .leading) { Text(title).font(.headline).foregroundStyle(.primary); Text(detail).font(.subheadline).foregroundStyle(.secondary) }
                Spacer(); Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }.padding(14).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain)
    }
}
