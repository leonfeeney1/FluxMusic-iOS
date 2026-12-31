import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Settings rows for automatic iCloud backup plus manual file/Drive backup.
struct BackupGroup: View {
    @Environment(AppServices.self) private var services
    @Environment(Navigator.self) private var navigator
    @State private var backup: BackupFile?
    @State private var shareURL: URL?
    @State private var isRestoring = false
    @State private var isRestoringDrive = false
    @State private var message: String?
    @State private var clientIDText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
        ConnectedGroup(title: "iCloud", footer: services.iCloudBackup.footer) {
            Toggle("Automatic iCloud Backup", isOn: Binding(
                get: { services.iCloudBackup.isEnabled },
                set: { services.iCloudBackup.setEnabled($0) }
            )).waveToggle()
            ValueRow(title: "Status") {
                Text(services.iCloudBackup.status)
                    .foregroundStyle(Color.waveSecondary)
                    .multilineTextAlignment(.trailing)
            }
            if let last = services.iCloudBackup.lastBackup {
                ValueRow(title: "Last Backup") {
                    Text(last.formatted(date: .abbreviated, time: .shortened)).foregroundStyle(Color.waveSecondary)
                }
            }
            Button { Task { message = await services.iCloudBackup.backupNow() } } label: {
                row("Back Up to iCloud Now", symbol: "icloud.and.arrow.up")
            }
            Button { Task { message = await services.iCloudBackup.restoreNow() } } label: {
                row("Restore from iCloud", symbol: "icloud.and.arrow.down")
            }
        }
        ConnectedGroup(
            title: "Library", footer: "A backup holds your likes, playlists, saved albums and artists, history, Wrapped listening, recent searches, profile and settings. Logins, tokens and addons are left out, so those need signing in again on a new phone. Downloads themselves are not uploaded; their songs stay in your library to download again."
        ) {
            Button { navigator.open(.importing) } label: { row("Import Playlists", symbol: "square.and.arrow.down") }
            Button { Task { backup = await BackupFile.make(services) } } label: { row("Back Up", symbol: "arrow.up.doc") }
            Button { Task { shareURL = await BackupShareFile.write(services) } } label: { row("Share Backup", symbol: "square.and.arrow.up") }
            Button { isRestoring = true } label: { row("Restore", symbol: "arrow.down.doc") }
        }
        ConnectedGroup(title: "Google Drive", footer: services.driveBackup.footer) {
            if services.driveBackup.needsSetup {
                TextField("Google OAuth client ID", text: $clientIDText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button { services.driveBackup.setClientID(clientIDText) } label: {
                    row("Save Client ID", symbol: "key")
                }
                .disabled(clientIDText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if let email = services.driveBackup.accountEmail {
                ValueRow(title: "Account") {
                    Text(email).foregroundStyle(Color.waveSecondary)
                }
            }
            Toggle("Automatic Google Drive Backup", isOn: Binding(
                get: { services.driveBackup.isEnabled },
                set: { services.driveBackup.setEnabled($0) }
            )).waveToggle()
            ValueRow(title: "Status") {
                Text(services.driveBackup.status)
                    .foregroundStyle(Color.waveSecondary)
                    .multilineTextAlignment(.trailing)
            }
            if let last = services.driveBackup.lastBackup {
                ValueRow(title: "Last Backup") {
                    Text(last.formatted(date: .abbreviated, time: .shortened)).foregroundStyle(Color.waveSecondary)
                }
            }
            if services.driveBackup.isSignedIn {
                Button { Task { message = await services.driveBackup.backupNow() } } label: {
                    row("Back Up to Google Drive Now", symbol: "arrow.up.to.line.compact")
                }
                Button { Task { message = await services.driveBackup.restoreNow() } } label: {
                    row("Restore from Google Drive", symbol: "arrow.down.to.line.compact")
                }
                Button { services.driveBackup.signOut() } label: {
                    row("Sign Out of Google Drive", symbol: "person.crop.circle.badge.xmark")
                }
            } else {
                Button { Task { message = await services.driveBackup.signIn() } } label: {
                    row("Sign In with Google", symbol: "person.crop.circle.badge.checkmark")
                }
                .disabled(services.driveBackup.needsSetup)
            }
            Button { Task { shareURL = await BackupShareFile.write(services, drive: true) } } label: {
                row("Share Backup File Instead", symbol: "square.and.arrow.up")
            }
            Button { isRestoringDrive = true } label: { row("Restore from Backup File", symbol: "arrow.down.doc") }
        }
        }
        .buttonStyle(.plain)
        .fileExporter(
            isPresented: Binding { backup != nil } set: { if !$0 { backup = nil } }, document: backup, contentType: .json,
            defaultFilename: "FluxMusic \(Date.now.formatted(.iso8601.year().month().day()))"
        ) { result in
            if case .failure(let error) = result { message = error.localizedDescription }
        }
        .background {
            Color.clear.fileImporter(isPresented: $isRestoringDrive, allowedContentTypes: [.json]) { result in
                Task { message = await restore(result, done: "Your Google Drive backup is back — library, Wrapped, history and settings.") }
            }
        }
        .background {
            Color.clear.fileImporter(isPresented: $isRestoring, allowedContentTypes: [.json]) { result in
                Task { message = await restore(result, done: "Your backup is back — library, Wrapped, history and settings.") }
            }
        }
        .sheet(item: Binding { shareURL.map(ShareItem.init) } set: { if $0 == nil { shareURL = nil } }) { item in
            ShareSheet(url: item.url) { completed in
                if completed, item.url.lastPathComponent.contains("Drive") {
                    services.settings.lastDriveBackup = Date.now.formatted(date: .abbreviated, time: .shortened)
                }
            }
        }
        .alert(message ?? "", isPresented: Binding { message != nil } set: { if !$0 { message = nil } }) {}
    }

    @MainActor
    private func restore(_ result: Result<URL, Error>, done: String) async -> String {
        do {
            let envelope = try BackupEnvelope(contentsOf: result.get())
            await envelope.apply(library: services.library, listens: services.listens)
            services.iCloudBackup.schedulePush()
            services.driveBackup.schedulePush()
            return done
        } catch {
            return error.localizedDescription
        }
    }


    private func row(_ title: String, symbol: String) -> some View {
        ValueRow(title: title) { Image(systemName: symbol).foregroundStyle(Color.waveSecondary).accessibilityHidden(true) }
    }
}

struct BackupFile: FileDocument {
    static let readableContentTypes = [UTType.json]
    let data: Data

    init(data: Data) { self.data = data }

    @MainActor
    static func make(_ services: AppServices) async -> BackupFile? {
        let envelope = await BackupEnvelope.make(library: services.library, listens: services.listens)
        return (try? envelope.encoded()).map(BackupFile.init(data:))
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
        _ = try BackupEnvelope(data: data)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

extension LibraryBackup {
    @MainActor
    init(_ library: any LibraryStoring) {
        self.init(
            liked: library.liked, playlists: library.playlists, savedAlbums: library.savedAlbums, savedArtists: library.savedArtists,
            history: library.history, recentSearches: library.recentSearches
        )
    }

    init(contentsOf url: URL) throws {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        try self.init(data: Data(contentsOf: url))
    }

    init(data: Data) throws {
        self = try BackupEnvelope(data: data).library
    }
}

private struct ShareItem: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    var onComplete: (Bool) -> Void = { _ in }
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in onComplete(completed) }
        return controller
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// Writes a backup to a temp file for the share sheet (Drive, Files, AirDrop).
enum BackupShareFile {
    @MainActor
    static func write(_ services: AppServices, drive: Bool = false) async -> URL? {
        let name = "FluxMusic \(drive ? "Drive " : "")Backup \(Date.now.formatted(.iso8601.year().month().day())).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        let envelope = await BackupEnvelope.make(library: services.library, listens: services.listens)
        guard let data = try? envelope.encoded(), (try? data.write(to: url)) != nil else { return nil }
        return url
    }
}

/// Everything needed to feel at home on a new phone: library, Wrapped
/// listening, recent searches (inside `library`), profile and settings.
/// Logins, tokens, addons and downloaded audio are deliberately excluded.
/// Old plain LibraryBackup files and v1 envelopes still restore.
struct BackupEnvelope: Codable, Sendable {
    var version: Int? = 2
    var createdAt: Date? = .now
    var library: LibraryBackup
    var settings: [String: String]?
    var preferenceData: [String: Data]?
    var listens: [Listen]?

    /// Explicit memberwise initializer: the custom `init(data:)` /
    /// `init(contentsOf:)` below suppress Swift's synthesized one.
    init(
        version: Int? = 2, createdAt: Date? = .now, library: LibraryBackup,
        settings: [String: String]? = nil, preferenceData: [String: Data]? = nil,
        listens: [Listen]? = nil
    ) {
        self.version = version
        self.createdAt = createdAt
        self.library = library
        self.settings = settings
        self.preferenceData = preferenceData
        self.listens = listens
    }

    @MainActor
    static func make(library: any LibraryStoring, listens: any ListenHistoryProviding) async -> BackupEnvelope {
        let plays = (try? await listens.history(from: .local, since: .distantPast, refresh: false).listens) ?? []
        return BackupEnvelope(
            library: LibraryBackup(library),
            settings: SettingsSnapshot.capture(),
            preferenceData: SettingsSnapshot.captureData(),
            listens: plays
        )
    }

    init(data: Data) throws {
        if let envelope = try? JSONDecoder().decode(BackupEnvelope.self, from: data) {
            guard envelope.library.version == 1 else {
                throw LastWaveError.invalidInput("This backup is from a newer version of FluxMusic.")
            }
            self = envelope
            return
        }
        guard let backup = try? JSONDecoder().decode(LibraryBackup.self, from: data) else {
            throw LastWaveError.invalidInput("This file is not a FluxMusic backup.")
        }
        guard backup.version == 1 else {
            throw LastWaveError.invalidInput("This backup is from a newer version of FluxMusic.")
        }
        self = BackupEnvelope(library: backup, settings: nil, preferenceData: nil, listens: nil)
    }

    init(contentsOf url: URL) throws {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        try self.init(data: Data(contentsOf: url))
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }

    /// Union-merge: restoring never deletes anything already on this phone.
    @MainActor
    func apply(library: any LibraryStoring, listens: any ListenHistoryProviding, includeSettings: Bool = true) async {
        if includeSettings {
            if let settings { SettingsSnapshot.restore(settings) }
            if let preferenceData { SettingsSnapshot.restoreData(preferenceData) }
        }
        library.merge(self.library)
        if let saved = self.listens, !saved.isEmpty { await listens.merge(saved) }
    }

    var isEmpty: Bool {
        library.liked.isEmpty && library.playlists.isEmpty && library.savedAlbums.isEmpty
            && library.savedArtists.isEmpty && library.history.isEmpty && (listens ?? []).isEmpty
    }
}

/// Known preference keys, typed so restore needs no schema migration.
/// Logins, tokens, addons and device-specific bookmarks are never included.
enum SettingsSnapshot {
    static let keys = [
        "appearance", "wifiQuality", "cellularQuality", "downloadQuality", "downloadsOnCellular",
        "smartCacheEnabled", "smartCacheCapMB", "playCacheEnabled", "playCacheCapMB", "autoplay", "transition", "crossfade",
        "matchesBeats", "automixIntensity", "automixLength", "smartArrange", "normalizeLoudness", "loudnessLevel", "showRomanizedLyrics",
        "translatesLyrics", "lyricsLanguage", "showsLyricLine", "showsCanvas", "canvasMotion", "gesturePlayer",
        "stereoWidth", "liveActivities", "headphoneAutoApply",
        "accentIntensity", "iconThemeLinked", "colorTheme", "accentTheme", "artworkCorner", "playerBackground", "playerLayout", "tabBarLabels", "reduceTransparency",
        "framelessPlayer", "hideStatusBarInPlayer",
        "lyricsProviderMode", "lyricsProviderOrder", "lyricsDisabledProviders", "lyricsStyle", "lyricsAlignment",
        "miniLyricFont", "lyricsFont", "appFont", "directSource", "homeSectionOrder", "homeHiddenSections", "showSpeedDial", "hideCategoryChips", "hideRecents", "hideVideosFromHome", "hideTopPicks", "hideFindYourMood", "squareVideoThumbnails", "playNextOnSwipe", "dontRepeatCurrentSession", "hideVolumeBar", "hidePlayerHandle", "keepScreenOn", "hideStatusBar", "showQueueHistory25", "hideSongStatus", "filterNonMusic", "localFolderAutoSync", "appleMusicLibrary", "smartAudioAlignment", "bestPartButton", "statsForNerds", "diagnosticLog", "shareAppUsage", "shareDiagnosticLog", "lyricsTranslationTogether", "contributeLyrics", "saveEnhancedLyricsWithDownloads", "tempo", "parametricEnabled", "parametricPreamp",
        "profileName", "profileSource", "recommendationsProvider", "jamName", "pinnedPlaylistIDs",
    ]
    /// Data-valued preferences: EQ, headphones, Mix recipes, profile photo, Stats source, recognition history.
    static let dataKeys = [
        "equalizer", "headphones", "headphoneSoundProfiles", "parametricFilters", "profilePhoto",
        "playlistMixConfigs", "mixTrackAnalysis", "statsSource", "recognitionHistory",
    ]

    static func capture(store: UserDefaults = .standard) -> [String: String] {
        var out: [String: String] = [:]
        for key in keys {
            guard let value = store.object(forKey: key) else { continue }
            if CFGetTypeID(value as AnyObject) == CFBooleanGetTypeID() {
                out[key] = "bool:\(store.bool(forKey: key))"
            } else if let list = store.stringArray(forKey: key) {
                out[key] = "array:" + list.joined(separator: "\u{1f}")
            } else if let number = value as? NSNumber {
                let type = String(cString: number.objCType)
                out[key] = ["f", "d"].contains(type) ? "double:\(number.doubleValue)" : "int:\(number.intValue)"
            } else if let string = value as? String {
                out[key] = "string:\(string)"
            }
        }
        return out
    }

    static func captureData(store: UserDefaults = .standard) -> [String: Data] {
        Dictionary(uniqueKeysWithValues: dataKeys.compactMap { key in store.data(forKey: key).map { (key, $0) } })
    }

    static func restore(_ snapshot: [String: String], store: UserDefaults = .standard) {
        for (key, value) in snapshot where keys.contains(key) {
            if value.hasPrefix("bool:") { store.set(Bool(String(value.dropFirst(5))) ?? false, forKey: key) }
            else if value.hasPrefix("int:") { store.set(Int(String(value.dropFirst(4))) ?? 0, forKey: key) }
            else if value.hasPrefix("double:") { store.set(Double(String(value.dropFirst(7))) ?? 0, forKey: key) }
            else if value.hasPrefix("array:") {
                let body = value.dropFirst(6)
                store.set(body.isEmpty ? [] : body.split(separator: "\u{1f}").map(String.init), forKey: key)
            }
            else if value.hasPrefix("string:") { store.set(String(value.dropFirst(7)), forKey: key) }
            // Legacy untyped snapshots.
            else if let bool = Bool(value) { store.set(bool, forKey: key) }
            else if let int = Int(value), ["smartCacheCapMB", "playCacheCapMB"].contains(key) { store.set(int, forKey: key) }
            else if let double = Double(value), ["crossfade", "stereoWidth", "tempo", "parametricPreamp", "automixLength"].contains(key) { store.set(double, forKey: key) }
            else if ["lyricsProviderOrder", "lyricsDisabledProviders", "homeSectionOrder", "homeHiddenSections"].contains(key) {
                store.set(value.isEmpty ? [] : value.split(separator: ",").map(String.init), forKey: key)
            }
            else { store.set(value, forKey: key) }
        }
        WaveTheme.reload()
    }

    static func restoreData(_ snapshot: [String: Data], store: UserDefaults = .standard) {
        for (key, value) in snapshot where dataKeys.contains(key) { store.set(value, forKey: key) }
    }
}
