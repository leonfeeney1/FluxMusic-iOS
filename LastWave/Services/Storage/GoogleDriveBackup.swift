import AuthenticationServices
import CryptoKit
import Foundation
import Observation
import OSLog
import UIKit

/// Automatic backup to the user's own Google Drive (hidden app-data folder),
/// restored on a new phone. This is the working replacement for iCloud when
/// sideload signing strips the iCloud entitlement: Drive needs no Apple
/// entitlement, only Google OAuth.
///
/// Honest setup requirement: Google requires an OAuth client ID registered
/// in Google Cloud Console (iOS client, bundle ID me.starford.fluxmusic,
/// Drive API enabled). There is no shared/public client ID FluxMusic can
/// borrow. The ID is read from Info.plist `GoogleDriveClientID` when baked
/// into a build, or pasted once in Settings → Backup → Google Drive; until
/// then status says setup is needed and sign-in is disabled. No client
/// secret is used (iOS clients use PKCE).
///
/// Scope is `drive.appdata` only: FluxMusic can see just its own hidden
/// backup file, never the rest of the user's Drive. Tokens live in the
/// Keychain. Restore is a union-merge; settings last-writer-wins.
/// Logins, tokens, addons and downloaded audio are never uploaded.
@MainActor
@Observable
final class GoogleDriveBackupStore: NSObject {
    private(set) var isEnabled: Bool
    private(set) var status = "Not signed in"
    private(set) var accountEmail: String?
    private(set) var lastBackup: Date?
    private(set) var isSyncing = false
    private(set) var clientID: String

    @ObservationIgnored private let library: any LibraryStoring
    @ObservationIgnored private let listens: any ListenHistoryProviding
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let secrets: SecretStorage
    @ObservationIgnored private var tokens: Tokens?
    @ObservationIgnored private var started = false
    @ObservationIgnored private var applying = false
    @ObservationIgnored private var debounce: Task<Void, Never>?
    @ObservationIgnored private var defaultsObserver: NSObjectProtocol?
    @ObservationIgnored private var authSession: ASWebAuthenticationSession?

    private nonisolated static let log = Logger(subsystem: "me.starford.fluxmusic", category: "drive-backup")
    nonisolated static let fileName = "FluxMusic Backup.json"
    nonisolated static let scope = "openid email https://www.googleapis.com/auth/drive.appdata"

    private struct Tokens: Codable, Sendable {
        var accessToken: String
        var refreshToken: String?
        var expiresAt: Date
        var email: String?
    }

    init(
        library: any LibraryStoring,
        listens: any ListenHistoryProviding,
        defaults: UserDefaults = .standard,
        secrets: SecretStorage = .keychain(service: "me.starford.fluxmusic.google-drive")
    ) {
        self.library = library
        self.listens = listens
        self.defaults = defaults
        self.secrets = secrets
        isEnabled = defaults.object(forKey: "googleDriveBackupEnabled") as? Bool ?? true
        lastBackup = defaults.object(forKey: "googleDriveLastBackupAt") as? Date
        let pasted = defaults.string(forKey: "googleDriveClientID") ?? ""
        let baked = Bundle.main.object(forInfoDictionaryKey: "GoogleDriveClientID") as? String ?? ""
        clientID = pasted.isEmpty ? baked : pasted
        super.init()
        loadTokens()
        refreshStatus()
    }

    var needsSetup: Bool { clientID.isEmpty }
    var isSignedIn: Bool { tokens?.refreshToken != nil || tokens != nil }

    var footer: String {
        if needsSetup {
            return "One-time setup needed: Google requires FluxMusic to have its own OAuth client ID before Drive sign-in can work. In Google Cloud Console, enable the Drive API and create an iOS OAuth client for bundle ID me.starford.fluxmusic, then paste its client ID above. After that, sign in once and backup is automatic. Manual share-sheet backup below works without setup."
        }
        return "Backs up your library, playlists, history, Wrapped listening, recent searches, profile and settings to a hidden app folder in your Google Drive automatically, and restores them on a new phone after you sign in. FluxMusic can only see its own backup file, not the rest of your Drive. Logins and addons are not backed up."
    }

    func setClientID(_ value: String) {
        clientID = value.trimmingCharacters(in: .whitespacesAndNewlines)
        defaults.set(clientID, forKey: "googleDriveClientID")
        refreshStatus()
    }

    func setEnabled(_ on: Bool) {
        isEnabled = on
        defaults.set(on, forKey: "googleDriveBackupEnabled")
        if on {
            Task { await sync(restoreFirst: true) }
        } else {
            debounce?.cancel()
            refreshStatus()
        }
    }

    func start() {
        guard !started else { return }
        started = true
        trackChanges()
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: defaults, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.schedulePush() }
        }
        guard isEnabled, isSignedIn else { return }
        Task { await sync(restoreFirst: true) }
    }

    func foreground() {
        guard isEnabled, isSignedIn else { return }
        Task { await sync(restoreFirst: true) }
    }

    func background() {
        guard isEnabled, isSignedIn else { return }
        let task = UIApplication.shared.beginBackgroundTask(withName: "FluxMusic Drive backup")
        Task {
            await push(force: false)
            if task != .invalid { UIApplication.shared.endBackgroundTask(task) }
        }
    }

    func schedulePush() {
        guard started, isEnabled, isSignedIn, !applying else { return }
        debounce?.cancel()
        debounce = Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled else { return }
            await self?.push(force: false)
        }
    }

    /// The nudge: back up right now, whatever the schedule says.
    func backupNow() async -> String {
        guard isSignedIn else { return status }
        await push(force: true)
        return status
    }

    func restoreNow() async -> String {
        guard isSignedIn else { return status }
        if await pull(forceSettings: true) { await push(force: false) }
        return status
    }

    func signOut() {
        tokens = nil
        accountEmail = nil
        try? secrets.save(Data())
        refreshStatus()
    }

    // MARK: OAuth (PKCE, no client secret)

    func signIn() async -> String {
        guard !needsSetup else {
            status = "Setup needed — paste a Google OAuth client ID first"
            return status
        }
        do {
            let verifier = Self.randomURLSafe(64)
            let state = Self.randomURLSafe(32)
            let scheme = Self.reversedScheme(clientID: clientID)
            var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
            components.queryItems = [
                .init(name: "client_id", value: clientID),
                .init(name: "redirect_uri", value: "\(scheme):/oauth2redirect"),
                .init(name: "response_type", value: "code"),
                .init(name: "scope", value: Self.scope),
                .init(name: "code_challenge", value: Self.pkceChallenge(verifier: verifier)),
                .init(name: "code_challenge_method", value: "S256"),
                .init(name: "state", value: state),
                .init(name: "access_type", value: "offline"),
                .init(name: "prompt", value: "consent"),
            ]
            let callback = try await webAuth(url: components.url!, scheme: scheme)
            let query = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ name: String) -> String? { query.first { $0.name == name }?.value }
            guard value("state") == state, let code = value("code") else {
                throw LastWaveError.invalidInput(value("error") ?? "Google sign-in did not finish.")
            }
            let answer = try await Self.tokenRequest(fields: [
                "client_id": clientID, "code": code, "code_verifier": verifier,
                "grant_type": "authorization_code",
                "redirect_uri": "\(scheme):/oauth2redirect",
            ])
            var fresh = Tokens(
                accessToken: answer.accessToken,
                refreshToken: answer.refreshToken ?? tokens?.refreshToken,
                expiresAt: .now.addingTimeInterval(answer.expiresIn ?? 3600),
                email: nil
            )
            fresh.email = try? await Self.fetchEmail(accessToken: fresh.accessToken)
            tokens = fresh
            accountEmail = fresh.email
            saveTokens()
            status = "Signed in — backing up…"
            await sync(restoreFirst: true)
            return status
        } catch {
            status = "Google sign-in failed — \(error.localizedDescription)"
            return status
        }
    }

    private func webAuth(url: URL, scheme: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme) { callback, error in
                if let callback { continuation.resume(returning: callback) }
                else { continuation.resume(throwing: error ?? LastWaveError.invalidInput("Google sign-in was cancelled.")) }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            authSession = session
            if !session.start() {
                continuation.resume(throwing: LastWaveError.invalidInput("Could not open Google sign-in."))
            }
        }
    }

    private func validAccessToken() async throws -> String {
        guard var current = tokens else { throw LastWaveError.invalidInput("Not signed in to Google Drive.") }
        if current.expiresAt > .now.addingTimeInterval(60) { return current.accessToken }
        guard let refresh = current.refreshToken else {
            throw LastWaveError.invalidInput("Google session expired — sign in again.")
        }
        let answer = try await Self.tokenRequest(fields: [
            "client_id": clientID, "refresh_token": refresh, "grant_type": "refresh_token",
        ])
        current.accessToken = answer.accessToken
        current.refreshToken = answer.refreshToken ?? refresh
        current.expiresAt = .now.addingTimeInterval(answer.expiresIn ?? 3600)
        tokens = current
        saveTokens()
        return current.accessToken
    }

    private struct TokenAnswer: Decodable {
        var accessToken: String
        var refreshToken: String?
        var expiresIn: TimeInterval?
        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case refreshToken = "refresh_token"
            case expiresIn = "expires_in"
        }
    }

    private nonisolated static func tokenRequest(fields: [String: String]) async throws -> TokenAnswer {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = fields.map { "\(escape($0.key))=\(escape($0.value))" }.joined(separator: "&").data(using: .utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw LastWaveError.badResponse("Google refused the sign-in token. Check the client ID is an iOS client for me.starford.fluxmusic.")
        }
        return try JSONDecoder().decode(TokenAnswer.self, from: data)
    }

    private nonisolated static func fetchEmail(accessToken: String) async throws -> String? {
        var request = URLRequest(url: URL(string: "https://openidconnect.googleapis.com/v1/userinfo")!)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let (data, _) = try await URLSession.shared.data(for: request)
        struct Info: Decodable { var email: String? }
        return try JSONDecoder().decode(Info.self, from: data).email
    }

    // MARK: Sync

    private func sync(restoreFirst: Bool) async {
        if restoreFirst { _ = await pull(forceSettings: false) }
        await push(force: false)
    }

    @discardableResult
    private func pull(forceSettings: Bool) async -> Bool {
        guard !isSyncing, isSignedIn else { return false }
        isSyncing = true
        defer { isSyncing = false }
        do {
            let token = try await validAccessToken()
            guard let file = try await Self.findFile(accessToken: token) else {
                if lastBackup == nil { status = "No Drive backup yet — first backup will upload automatically" }
                return false
            }
            let data = try await Self.download(fileID: file.id, accessToken: token)
            let envelope = try BackupEnvelope(data: data)
            let local = await BackupEnvelope.make(library: library, listens: listens)
            let cloudAt = envelope.createdAt ?? .distantPast
            let lastApplied = defaults.object(forKey: "googleDriveLastAppliedAt") as? Date ?? .distantPast
            let includeSettings = forceSettings || local.isEmpty
                || (cloudAt > lastApplied && cloudAt > (lastBackup ?? .distantPast))
            applying = true
            await envelope.apply(library: library, listens: listens, includeSettings: includeSettings)
            applying = false
            defaults.set(max(cloudAt, lastApplied), forKey: "googleDriveLastAppliedAt")
            status = "Restored from Google Drive · \(Date.now.formatted(date: .abbreviated, time: .shortened))"
            Self.log.info("Merged Drive backup")
            return true
        } catch {
            status = "Drive restore failed — \(error.localizedDescription)"
            return false
        }
    }

    private func push(force: Bool) async {
        guard !isSyncing, isSignedIn else { return }
        isSyncing = true
        defer { isSyncing = false }
        let envelope = await BackupEnvelope.make(library: library, listens: listens)
        guard let data = try? envelope.encoded() else { return }
        var stable = envelope
        stable.createdAt = nil
        stable.library.createdAt = .distantPast
        let hash = ICloudBackupStore.hash((try? stable.encoded()) ?? data)
        if !force, hash == defaults.string(forKey: "googleDriveLastHash"), lastBackup != nil {
            if status.hasPrefix("Signed in") || status.hasPrefix("Restored") == false {
                status = "Up to date in Google Drive"
            }
            return
        }
        do {
            let token = try await validAccessToken()
            if let file = try await Self.findFile(accessToken: token) {
                try await Self.upload(data: data, fileID: file.id, accessToken: token)
            } else {
                try await Self.upload(data: data, fileID: nil, accessToken: token)
            }
            lastBackup = envelope.createdAt ?? .now
            defaults.set(lastBackup, forKey: "googleDriveLastBackupAt")
            defaults.set(hash, forKey: "googleDriveLastHash")
            defaults.set(lastBackup, forKey: "googleDriveLastAppliedAt")
            status = "Backed up to Google Drive · \(Date.now.formatted(date: .abbreviated, time: .shortened))"
        } catch {
            status = "Drive backup failed — \(error.localizedDescription)"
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

    // MARK: Drive API (appDataFolder only)

    private struct DriveFile: Decodable, Sendable { var id: String }

    private nonisolated static func findFile(accessToken: String) async throws -> DriveFile? {
        var components = URLComponents(string: "https://www.googleapis.com/drive/v3/files")!
        components.queryItems = [
            .init(name: "spaces", value: "appDataFolder"),
            .init(name: "q", value: "name = '\(fileName)' and trashed = false"),
            .init(name: "fields", value: "files(id,name,modifiedTime)"),
            .init(name: "pageSize", value: "1"),
        ]
        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw LastWaveError.badResponse("Google Drive refused the backup lookup.")
        }
        struct List: Decodable { var files: [DriveFile] }
        return try JSONDecoder().decode(List.self, from: data).files.first
    }

    private nonisolated static func download(fileID: String, accessToken: String) async throws -> Data {
        var request = URLRequest(url: URL(string: "https://www.googleapis.com/drive/v3/files/\(fileID)?alt=media")!)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw LastWaveError.badResponse("Google Drive refused the backup download.")
        }
        return data
    }

    private nonisolated static func upload(data: Data, fileID: String?, accessToken: String) async throws {
        let boundary = "fluxmusic-\(UUID().uuidString)"
        let metadata: [String: Any] = fileID == nil
            ? ["name": fileName, "parents": ["appDataFolder"], "mimeType": "application/json"]
            : ["name": fileName, "mimeType": "application/json"]
        var body = Data()
        body += "--\(boundary)\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n".data(using: .utf8)!
        body += try JSONSerialization.data(withJSONObject: metadata)
        body += "\r\n--\(boundary)\r\nContent-Type: application/json\r\n\r\n".data(using: .utf8)!
        body += data
        body += "\r\n--\(boundary)--\r\n".data(using: .utf8)!
        let url = fileID == nil
            ? "https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart"
            : "https://www.googleapis.com/upload/drive/v3/files/\(fileID!)?uploadType=multipart"
        var request = URLRequest(url: URL(string: url)!)
        request.httpMethod = fileID == nil ? "POST" : "PATCH"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/related; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        let (_, response) = try await URLSession.shared.data(for: request)
        guard [200, 201].contains((response as? HTTPURLResponse)?.statusCode ?? 0) else {
            throw LastWaveError.badResponse("Google Drive refused the backup upload.")
        }
    }

    // MARK: Tokens + helpers

    private func loadTokens() {
        guard let data = try? secrets.load(), let data, !data.isEmpty,
              let decoded = try? JSONDecoder().decode(Tokens.self, from: data) else { return }
        tokens = decoded
        accountEmail = decoded.email
    }

    private func saveTokens() {
        guard let tokens, let data = try? JSONEncoder().encode(tokens) else { return }
        try? secrets.save(data)
    }

    private func refreshStatus() {
        if needsSetup {
            status = "Setup needed — Google OAuth client ID not added yet"
        } else if !isSignedIn {
            status = "Not signed in"
        } else if !isEnabled {
            status = "Off"
        } else if status == "Not signed in" || status.hasPrefix("Setup needed") {
            status = "Signed in — automatic backup on"
        }
    }

    /// `123-abc.apps.googleusercontent.com` → `com.googleusercontent.apps.123-abc`
    nonisolated static func reversedScheme(clientID: String) -> String {
        clientID.split(separator: ".").reversed().joined(separator: ".")
    }

    nonisolated static func pkceChallenge(verifier: String) -> String {
        Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncoded
    }

    private nonisolated static func randomURLSafe(_ bytes: Int) -> String {
        var data = Data(count: bytes)
        _ = data.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, bytes, $0.baseAddress!) }
        return data.base64URLEncoded
    }

    private nonisolated static func escape(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}

extension GoogleDriveBackupStore: ASWebAuthenticationPresentationContextProviding {
    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap(\.windows)
                .first { $0.isKeyWindow } ?? ASPresentationAnchor()
        }
    }
}

private extension Data {
    var base64URLEncoded: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
