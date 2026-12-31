import Compression
import Foundation
import Observation
import OSLog
import UIKit

/// Automatic backup to the user's own iCloud, restored on a new phone.
///
/// Two transports, because sideload signing decides what iOS will grant:
/// 1. iCloud Drive document in the app's ubiquity container (full backup,
///    any size) — needs the iCloud container entitlement to survive signing.
/// 2. NSUbiquitousKeyValueStore — settings always, plus the whole backup
///    compressed in chunks while it fits Apple's 1 MB key-value limit.
/// A local snapshot is always kept too. If the signer strips the iCloud
/// entitlements, both transports report unavailable and manual file/Drive
/// backup still works; nothing here can bypass that signing limit.
///
/// Restore is a union-merge (nothing local is deleted), so deletions do not
/// propagate between phones. Settings are last-writer-wins by backup time.
/// Logins, tokens, addons and downloaded audio are never uploaded.
@MainActor
@Observable
final class ICloudBackupStore {
    private(set) var isEnabled: Bool
    private(set) var status = "Checking iCloud…"
    private(set) var lastBackup: Date?
    private(set) var lastRestore: Date?
    private(set) var isSyncing = false

    @ObservationIgnored private let library: any LibraryStoring
    @ObservationIgnored private let listens: any ListenHistoryProviding
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let localFile: URL
    @ObservationIgnored private var started = false
    @ObservationIgnored private var applying = false
    @ObservationIgnored private var debounce: Task<Void, Never>?
    @ObservationIgnored private var defaultsObserver: NSObjectProtocol?
    @ObservationIgnored private var kvObserver: NSObjectProtocol?

    private nonisolated static let log = Logger(subsystem: "me.starford.fluxmusic", category: "icloud-backup")
    nonisolated static let containerID = "iCloud.me.starford.fluxmusic"
    private nonisolated static let fileName = "FluxMusic Backup.json"
    private nonisolated static let kvManifestKey = "flux.backup.manifest"
    private nonisolated static let kvSettingsKey = "flux.backup.settings"
    private nonisolated static let kvSettingsAtKey = "flux.backup.settingsAt"
    private nonisolated static let kvChunkPrefix = "flux.backup.chunk."
    /// Stay safely under Apple's 1 MB total key-value limit.
    private nonisolated static let kvBudget = 850_000

    init(
        library: any LibraryStoring,
        listens: any ListenHistoryProviding,
        defaults: UserDefaults = .standard,
        folder: URL = .applicationSupportDirectory.appending(path: "ICloudBackup")
    ) {
        self.library = library
        self.listens = listens
        self.defaults = defaults
        localFile = folder.appending(path: "latest.json")
        isEnabled = defaults.object(forKey: "iCloudBackupEnabled") as? Bool ?? true
        lastBackup = defaults.object(forKey: "iCloudLastBackupAt") as? Date
        lastRestore = defaults.object(forKey: "iCloudLastRestoreAt") as? Date
        if !isEnabled { status = "Off" }
    }

    var footer: String {
        "Backs up your library, playlists, history, Wrapped listening, recent searches, profile and settings to your iCloud automatically, and restores them when you sign in on a new phone. Logins and addons are not backed up. If this signed build was not granted iCloud access, status says so and manual backup below still works."
    }

    func setEnabled(_ on: Bool) {
        isEnabled = on
        defaults.set(on, forKey: "iCloudBackupEnabled")
        if on {
            status = "Checking iCloud…"
            Task { await sync(restoreFirst: true) }
        } else {
            debounce?.cancel()
            status = "Off"
        }
    }

    /// Launch: restore/merge whatever iCloud has, then push the merged state.
    func start() {
        guard !started else { return }
        started = true
        trackChanges()
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: defaults, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.schedulePush() }
        }
        kvObserver = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: NSUbiquitousKeyValueStore.default, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isEnabled else { return }
                await self.sync(restoreFirst: true)
            }
        }
        guard isEnabled else { return }
        Task { await sync(restoreFirst: true) }
    }

    func foreground() {
        guard isEnabled else { return }
        Task { await sync(restoreFirst: true) }
    }

    func background() {
        guard isEnabled else { return }
        let task = UIApplication.shared.beginBackgroundTask(withName: "FluxMusic iCloud backup")
        Task {
            await push(force: false)
            if task != .invalid { UIApplication.shared.endBackgroundTask(task) }
        }
    }

    func schedulePush() {
        guard started, isEnabled, !applying else { return }
        debounce?.cancel()
        debounce = Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled else { return }
            await self?.push(force: false)
        }
    }

    func backupNow() async -> String {
        await push(force: true)
        return status
    }

    func restoreNow() async -> String {
        let restored = await pull(forceSettings: true)
        if restored { await push(force: false) }
        return status
    }

    // MARK: Sync

    private func sync(restoreFirst: Bool) async {
        if restoreFirst { _ = await pull(forceSettings: false) }
        await push(force: false)
    }

    /// Returns true when a cloud backup was found and merged.
    @discardableResult
    private func pull(forceSettings: Bool) async -> Bool {
        guard !isSyncing else { return false }
        isSyncing = true
        defer { isSyncing = false }
        let cloud = await Self.readCloud()
        if let envelope = cloud.envelope {
            let local = await BackupEnvelope.make(library: library, listens: listens)
            let cloudAt = envelope.createdAt ?? .distantPast
            let lastApplied = defaults.object(forKey: "iCloudLastAppliedAt") as? Date ?? .distantPast
            let includeSettings = forceSettings || local.isEmpty
                || (cloudAt > lastApplied && cloudAt > (lastBackup ?? .distantPast))
            applying = true
            await envelope.apply(library: library, listens: listens, includeSettings: includeSettings)
            applying = false
            defaults.set(max(cloudAt, lastApplied), forKey: "iCloudLastAppliedAt")
            lastRestore = .now
            defaults.set(lastRestore, forKey: "iCloudLastRestoreAt")
            status = "Restored from iCloud · \(Date.now.formatted(date: .abbreviated, time: .shortened))"
            Self.log.info("Merged iCloud backup from \(cloud.source, privacy: .public)")
            return true
        }
        // Settings-only fallback from the key-value store.
        if let settings = cloud.settings {
            let local = await BackupEnvelope.make(library: library, listens: listens)
            if forceSettings || local.isEmpty {
                applying = true
                SettingsSnapshot.restore(settings)
                applying = false
                status = "Settings restored from iCloud"
                return true
            }
        }
        if !cloud.available {
            status = "iCloud unavailable in this signed build — manual backup still works"
        } else if lastBackup == nil {
            status = "No iCloud backup yet — first backup will upload automatically"
        }
        return false
    }

    private func push(force: Bool) async {
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }
        let envelope = await BackupEnvelope.make(library: library, listens: listens)
        guard let data = try? envelope.encoded() else { return }
        var stable = envelope
        stable.createdAt = nil
        stable.library.createdAt = .distantPast
        let hash = Self.hash((try? stable.encoded()) ?? data)
        if !force, hash == defaults.string(forKey: "iCloudLastHash"), lastBackup != nil {
            if status.hasPrefix("Checking") { status = "Up to date in iCloud" }
            return
        }
        let result = await Self.writeCloud(data: data, envelope: envelope, localFile: localFile)
        if result.drive || result.kv {
            lastBackup = envelope.createdAt ?? .now
            defaults.set(lastBackup, forKey: "iCloudLastBackupAt")
            defaults.set(hash, forKey: "iCloudLastHash")
            defaults.set(lastBackup, forKey: "iCloudLastAppliedAt")
            let where_ = result.drive && result.kv ? "iCloud Drive + key-value" : result.drive ? "iCloud Drive" : "iCloud key-value"
            status = "Backed up to \(where_) · \(Date.now.formatted(date: .abbreviated, time: .shortened))"
        } else {
            status = "iCloud unavailable in this signed build — saved on this phone, manual backup still works"
        }
    }

    private func trackChanges() {
        withObservationTracking {
            _ = library.liked.count
            _ = library.playlists.count
            _ = library.savedAlbums.count
            _ = library.savedArtists.count
            _ = library.history.count
            _ = library.recentSearches.count
            _ = listens.localRevision
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.schedulePush()
                self?.trackChanges()
            }
        }
    }

    // MARK: Transports (off the main thread; container lookup can block)

    private struct CloudRead: Sendable {
        var envelope: BackupEnvelope?
        var settings: [String: String]?
        var source = ""
        var available = false
    }

    private struct CloudWrite: Sendable {
        var drive = false
        var kv = false
    }

    private struct Manifest: Codable, Sendable {
        var chunks: Int
        var bytes: Int
        var createdAt: Date
        var hash: String
    }

    private nonisolated static func containerFile() -> URL? {
        FileManager.default.url(forUbiquityContainerIdentifier: containerID)?
            .appending(path: "Documents").appending(path: fileName)
    }

    private nonisolated static func readCloud() async -> CloudRead {
        await Task.detached(priority: .utility) {
            var read = CloudRead()
            let kv = NSUbiquitousKeyValueStore.default
            let kvSynced = kv.synchronize()
            read.settings = kv.dictionary(forKey: kvSettingsKey) as? [String: String]
            var candidates: [(BackupEnvelope, String)] = []

            if let file = containerFile() {
                read.available = true
                if let data = readUbiquitous(file), let envelope = try? BackupEnvelope(data: data) {
                    candidates.append((envelope, "iCloud Drive"))
                }
            }
            if let data = kvData(kv), let envelope = try? BackupEnvelope(data: data) {
                read.available = true
                candidates.append((envelope, "key-value store"))
            }
            if kvSynced, FileManager.default.ubiquityIdentityToken != nil, read.settings != nil {
                read.available = true
            }
            if let best = candidates.max(by: { ($0.0.createdAt ?? .distantPast) < ($1.0.createdAt ?? .distantPast) }) {
                read.envelope = best.0
                read.source = best.1
            }
            return read
        }.value
    }

    private nonisolated static func writeCloud(data: Data, envelope: BackupEnvelope, localFile: URL) async -> CloudWrite {
        await Task.detached(priority: .utility) {
            var result = CloudWrite()
            // Local snapshot always: included in device backups, and the
            // fallback when signing strips iCloud entitlements.
            try? FileManager.default.createDirectory(
                at: localFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: localFile, options: .atomic)

            if let file = containerFile() {
                result.drive = writeUbiquitous(data, to: file)
            }

            let kv = NSUbiquitousKeyValueStore.default
            if let settings = envelope.settings {
                kv.set(settings, forKey: kvSettingsKey)
                kv.set((envelope.createdAt ?? .now).timeIntervalSince1970, forKey: kvSettingsAtKey)
            }
            if let compressed = compress(data), compressed.count <= kvBudget {
                let chunkSize = 200_000
                let chunks = stride(from: 0, to: compressed.count, by: chunkSize).map {
                    compressed.subdata(in: $0..<min($0 + chunkSize, compressed.count))
                }
                let oldCount = kvManifest(kv)?.chunks ?? 0
                for (index, chunk) in chunks.enumerated() {
                    kv.set(chunk, forKey: kvChunkPrefix + "\(index)")
                }
                let manifest = Manifest(
                    chunks: chunks.count, bytes: data.count,
                    createdAt: envelope.createdAt ?? .now, hash: hash(data))
                if let encoded = try? JSONEncoder().encode(manifest) {
                    kv.set(encoded, forKey: kvManifestKey)
                }
                if oldCount > chunks.count {
                    for index in chunks.count..<oldCount {
                        kv.removeObject(forKey: kvChunkPrefix + "\(index)")
                    }
                }
            } else {
                // Too big for key-value: Drive carries it; drop stale chunks
                // so an old small backup is never mistaken for the latest.
                if let old = kvManifest(kv) {
                    for index in 0..<old.chunks { kv.removeObject(forKey: kvChunkPrefix + "\(index)") }
                    kv.removeObject(forKey: kvManifestKey)
                }
            }
            result.kv = kv.synchronize()
                && FileManager.default.ubiquityIdentityToken != nil
                && (kv.dictionary(forKey: kvSettingsKey) != nil)
            return result
        }.value
    }

    private nonisolated static func kvManifest(_ kv: NSUbiquitousKeyValueStore) -> Manifest? {
        kv.data(forKey: kvManifestKey).flatMap { try? JSONDecoder().decode(Manifest.self, from: $0) }
    }

    private nonisolated static func kvData(_ kv: NSUbiquitousKeyValueStore) -> Data? {
        guard let manifest = kvManifest(kv) else { return nil }
        var compressed = Data()
        for index in 0..<manifest.chunks {
            guard let chunk = kv.data(forKey: kvChunkPrefix + "\(index)") else { return nil }
            compressed += chunk
        }
        guard let data = decompress(compressed, bytes: manifest.bytes), hash(data) == manifest.hash else { return nil }
        return data
    }

    private nonisolated static func readUbiquitous(_ file: URL) -> Data? {
        let manager = FileManager.default
        if !manager.fileExists(atPath: file.path) {
            try? manager.startDownloadingUbiquitousItem(at: file)
        }
        // Give iCloud a chance to materialise the file on a fresh phone.
        for _ in 0..<40 {
            let values = try? file.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey, .fileSizeKey])
            if values?.ubiquitousItemDownloadingStatus == .current || (values?.fileSize ?? 0) > 0 {
                break
            }
            if !manager.fileExists(atPath: file.path) { return nil }
            Thread.sleep(forTimeInterval: 0.5)
        }
        var data: Data?
        var coordinatorError: NSError?
        NSFileCoordinator().coordinate(readingItemAt: file, options: [], error: &coordinatorError) { url in
            data = try? Data(contentsOf: url)
        }
        return data
    }

    private nonisolated static func writeUbiquitous(_ data: Data, to file: URL) -> Bool {
        try? FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        var ok = false
        var coordinatorError: NSError?
        NSFileCoordinator().coordinate(writingItemAt: file, options: .forReplacing, error: &coordinatorError) { url in
            ok = (try? data.write(to: url, options: .atomic)) != nil
        }
        return ok && coordinatorError == nil
    }

    // MARK: Compression + hash

    nonisolated static func compress(_ data: Data) -> Data? {
        let capacity = data.count + 64
        var destination = Data(count: capacity)
        let written = destination.withUnsafeMutableBytes { dst in
            data.withUnsafeBytes { src in
                compression_encode_buffer(
                    dst.bindMemory(to: UInt8.self).baseAddress!, capacity,
                    src.bindMemory(to: UInt8.self).baseAddress!, data.count,
                    nil, COMPRESSION_ZLIB)
            }
        }
        guard written > 0 else { return nil }
        destination.count = written
        return destination
    }

    nonisolated static func decompress(_ data: Data, bytes: Int) -> Data? {
        var destination = Data(count: bytes)
        let written = destination.withUnsafeMutableBytes { dst in
            data.withUnsafeBytes { src in
                compression_decode_buffer(
                    dst.bindMemory(to: UInt8.self).baseAddress!, bytes,
                    src.bindMemory(to: UInt8.self).baseAddress!, data.count,
                    nil, COMPRESSION_ZLIB)
            }
        }
        guard written == bytes else { return nil }
        return destination
    }

    nonisolated static func hash(_ data: Data) -> String {
        var value: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in data {
            value ^= UInt64(byte)
            value &*= 0x0000_0100_0000_01b3
        }
        return String(value, radix: 16)
    }
}
