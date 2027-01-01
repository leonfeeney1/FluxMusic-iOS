import SwiftUI

/// Shared design language for Settings and every settings subpage:
/// liquid-glass grouped cards, white outline symbols in quiet glass
/// tiles, a hero header per page, search across all settings, and a
/// live theme preview. Static gradients only — nothing here animates
/// on a timer, so the pages cost no GPU while they sit open.
extension View {
    /// The grouped-card surface used across Settings.
    func settingsGlass(radius: CGFloat = 22) -> some View {
        liquidGlassCard(radius: radius)
    }
}

/// White outline symbol in a quiet glass tile. No coloured chips.
struct SettingsIconTile: View {
    @Environment(\.fluxTheme) private var theme
    let symbol: String
    var side: CGFloat = 40

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: side * 0.46, weight: .light))
            .foregroundStyle(Color.primary)
            .frame(width: side, height: side)
            .background(Color.waveControl.opacity(0.65), in: .rect(cornerRadius: theme.radius(side * 0.32), style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: theme.radius(side * 0.32), style: .continuous)
                    .strokeBorder(theme.surface == .outline ? Color.waveAccent.opacity(0.4) : Color.primary.opacity(0.10), lineWidth: 0.5)
            }
            .accessibilityHidden(true)
    }
}

/// Hero at the top of a settings subpage: symbol, title, one-line detail
/// over a static theme wash inside liquid glass.
struct SettingsPageHeader: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 14) {
            SettingsIconTile(symbol: symbol, side: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .appTextFont(.title3, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
                Text(detail)
                    .appTextFont(.footnote)
                    .foregroundStyle(Color.waveSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            LinearGradient(
                colors: [Color.waveAccent.opacity(0.22), Color.waveGlassTint.opacity(0.45), .clear],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
        .settingsGlass()
    }
}

/// Section label above a settings group: small symbol, title, optional
/// trailing value. Replaces bare uppercase captions.
struct SettingsGroupHeader: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: Self.symbol(for: title))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.waveAccent)
                .accessibilityHidden(true)
            Text(title)
                .appTextFont(.subheadline, weight: .bold)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let trailing {
                Text(trailing)
                    .appTextFont(.footnote, weight: .semibold)
                    .foregroundStyle(Color.waveSecondary)
            }
        }
        .padding(.horizontal, 6)
    }

    /// One outline symbol per group title; keyword-matched so new groups
    /// get a sensible icon without a registry to maintain.
    static func symbol(for title: String) -> String {
        let name = title.lowercased()
        let rules: [(String, String)] = [
            ("lyric", "text.quote"), ("equal", "slider.horizontal.3"),
            ("headphone", "headphones"), ("audio", "waveform"),
            ("player", "play.circle"), ("playback", "play.circle"),
            ("download", "arrow.down.circle"), ("cache", "internaldrive"),
            ("storage", "internaldrive"), ("backup", "arrow.triangle.2.circlepath"),
            ("drive", "externaldrive"), ("font", "textformat"),
            ("theme", "circle.lefthalf.filled"), ("accent", "paintpalette"),
            ("icon", "app.badge"), ("layout", "rectangle.3.group"),
            ("home", "house"), ("content", "rectangle.3.group"),
            ("thumbnail", "photo"), ("local", "folder"),
            ("apple music", "music.note"), ("image", "photo"),
            ("queue", "list.bullet"), ("screen", "iphone"),
            ("experimental", "flask"), ("diagnostic", "stethoscope"),
            ("recommend", "sparkles"), ("jam", "person.2.wave.2"),
            ("account", "person.crop.circle"), ("addon", "puzzlepiece.extension"),
            ("scrobbl", "chart.bar"), ("link", "link"),
            ("live activ", "bolt"), ("siri", "mic"), ("shortcut", "mic"),
            ("crossfade", "arrow.left.arrow.right"), ("length", "ruler"),
            ("intensity", "gauge.with.dots.needle.50percent"),
            ("smart arrange", "arrow.up.arrow.down"),
            ("profile", "person.crop.circle"), ("music", "music.note"),
            ("update", "arrow.down.circle"), ("about", "info.circle"),
            ("sound", "speaker.wave.2"), ("preset", "slider.horizontal.3"),
            ("response", "waveform.path.ecg"), ("parametric", "slider.vertical.3"),
            ("search", "magnifyingglass"), ("saved", "bookmark"),
        ]
        return rules.first { name.contains($0.0) }?.1 ?? "gearshape"
    }
}

/// Live theme preview for the top of Settings: a miniature of the app in
/// the current theme, plus one-tap swatches for every theme. Tapping a
/// swatch applies it to the whole app instantly; the card opens the full
/// Appearance page.
struct ThemePreviewStrip: View {
    @Environment(AppServices.self) private var services
    @Environment(Navigator.self) private var navigator
    @Environment(\.colorScheme) private var scheme
    @AppStorage(WaveTheme.defaultsKey) private var pickedTheme = ""
    @State private var taps = 0

    private var current: WaveTheme { WaveTheme.current }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { navigator.open(.settingsFolder(.appearance)) } label: {
                HStack(spacing: 14) {
                    miniPreview
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Colour Theme")
                            .appTextFont(.body, weight: .semibold)
                            .foregroundStyle(Color.primary)
                        Text(pickedTheme.isEmpty ? "\(current.title) · matching app icon" : current.title)
                            .appTextFont(.footnote)
                            .foregroundStyle(Color.waveSecondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.waveSecondary)
                        .accessibilityHidden(true)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Colour Theme, \(current.title). Opens Appearance.")

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(WaveTheme.allCases) { theme in
                        swatch(theme)
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollTargetBehavior(.viewAligned)
        }
        .padding(16)
        .settingsGlass()
        .sensoryFeedback(.selection, trigger: taps)
    }

    /// Miniature app screen in the current theme: hero wash, card, pill.
    private var miniPreview: some View {
        ZStack(alignment: .topLeading) {
            current.preview(\.background, scheme: scheme)
            LinearGradient(
                colors: [current.preview(\.accent, scheme: scheme).opacity(0.55), .clear],
                startPoint: .topLeading, endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Image(systemName: current.symbol)
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(current.preview(\.onAccent, scheme: scheme))
                        .frame(width: 16, height: 16)
                        .background(current.preview(\.accent, scheme: scheme), in: .rect(cornerRadius: 5, style: .continuous))
                    Capsule().fill(Color.primary.opacity(0.7)).frame(width: 26, height: 6)
                }
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(current.preview(\.card, scheme: scheme))
                    .frame(height: 22)
                    .overlay(alignment: .leading) {
                        VStack(alignment: .leading, spacing: 3) {
                            Capsule().fill(Color.primary.opacity(0.6)).frame(width: 38, height: 5)
                            Capsule().fill(Color.primary.opacity(0.3)).frame(width: 26, height: 4)
                        }
                        .padding(.leading, 6)
                    }
                Capsule()
                    .fill(LinearGradient(
                        colors: [current.preview(\.accent, scheme: scheme), current.preview(\.gradientEnd, scheme: scheme)],
                        startPoint: .leading, endPoint: .trailing
                    ))
                    .frame(width: 42, height: 13)
                    .overlay {
                        Image(systemName: "play.fill")
                            .font(.system(size: 6, weight: .bold))
                            .foregroundStyle(current.preview(\.onAccent, scheme: scheme))
                    }
            }
            .padding(8)
        }
        .frame(width: 86, height: 76)
        .clipShape(.rect(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
        }
        .accessibilityHidden(true)
    }

    private func swatch(_ theme: WaveTheme) -> some View {
        let isCurrent = theme == current
        return Button {
            guard theme != current || pickedTheme.isEmpty else { return }
            taps += 1
            services.settings.iconThemeLinked = false
            withAnimation(.easeInOut(duration: 0.45)) { WaveTheme.apply(theme) }
        } label: {
            VStack(spacing: 5) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(
                            colors: [theme.preview(\.accent, scheme: scheme), theme.preview(\.gradientEnd, scheme: scheme)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                        .frame(width: 38, height: 38)
                    if isCurrent {
                        Image(systemName: "checkmark")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(theme.preview(\.onAccent, scheme: scheme))
                    }
                }
                .overlay {
                    Circle().strokeBorder(
                        isCurrent ? Color.waveAccent : Color.primary.opacity(0.12),
                        lineWidth: isCurrent ? 2.5 : 0.5
                    )
                    .padding(isCurrent ? -3 : 0)
                }
                Text(theme.title)
                    .appTextFont(.caption2, weight: isCurrent ? .bold : .medium)
                    .foregroundStyle(isCurrent ? Color.primary : Color.waveSecondary)
                    .lineLimit(1)
            }
            .frame(width: 56)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(theme.title) theme")
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

/// One searchable setting: where it lives and the words that find it.
struct SettingsSearchEntry: Identifiable {
    let title: String
    let detail: String
    let symbol: String
    let route: Route
    let keywords: String
    var id: String { title }

    func matches(_ query: String) -> Bool {
        let needle = query.lowercased()
        return title.lowercased().contains(needle)
            || detail.lowercased().contains(needle)
            || keywords.contains(needle)
    }
}

/// Every folder and named setting, so search reaches all of Settings —
/// not just the ten folder names. Routes open the owning page.
enum SettingsSearchIndex {
    static let entries: [SettingsSearchEntry] = [
        entry("Playback", "Gestures, covers, lyrics, Live Activities", .playback, "autoplay gesture canvas moving covers"),
        entry("Lyrics", "Providers, word-by-word, translation, romanization", .playback, "karaoke synced words language"),
        entry("Live Activities", "Lock Screen and Dynamic Island", .playback, "lock screen island"),
        entry("Siri & Shortcuts", "Voice shortcuts", .playback, "voice assistant"),
        entry("Audio", "Quality, equalizer, Automix, spatial", .audio, "wifi cellular streaming lossless hi-res"),
        entry("Streaming Quality", "Wi-Fi and cellular quality", .audio, "lossless hi-res data saver bitrate"),
        entry("Direct Source", "Addon source priority", .audio, "addon priority"),
        entry("Normalize Volume", "Loudness and volume level", .audio, "loudness quiet loud"),
        entry("Stereo Width", "Spatial widening", .audio, "spatial widen"),
        entry("Tempo", "Playback speed", .audio, "speed rate"),
        SettingsSearchEntry(title: "Equalizer", detail: "Graphic and parametric EQ, presets", symbol: "slider.horizontal.3", route: .equalizer, keywords: "eq bass treble parametric autoeq bands"),
        SettingsSearchEntry(title: "Headphones", detail: "AutoEQ profiles for your headphones", symbol: "headphones", route: .headphones, keywords: "autoeq earbuds airpods correction"),
        SettingsSearchEntry(title: "Between Songs", detail: "Gapless, crossfade and Automix", symbol: "arrow.left.arrow.right", route: .mixing, keywords: "automix crossfade gapless transition smart arrange beat"),
        entry("Library & Downloads", "Downloads, Smart Cache, backup", .library, "offline download quality"),
        entry("Smart Cache", "Most-played songs kept offline", .library, "offline cache"),
        entry("Play Cache", "Streamed songs kept on device", .library, "offline cache played"),
        entry("Backup & Restore", "Library backup, Google Drive", .library, "export import drive restore"),
        entry("Appearance", "Theme, font and app icon", .appearance, "colour color dark light mode"),
        entry("Colour Theme", "Theme preview and swatches", .appearance, "colour color palette accent"),
        entry("Font", "App font", .appearance, "typeface text rounded cursive"),
        entry("App Icon", "Liquid Glass icon variations", .appearance, "icon colour color black white"),
        entry("Frameless Player", "Canvas fills the player screen", .appearance, "fullscreen canvas status bar"),
        entry("Content Preferences", "Customize Home, Speed Dial, sections", .content, "home sections hide speed dial thumbnails"),
        SettingsSearchEntry(title: "Customize Home", detail: "Reorder and hide Home sections", symbol: "house", route: .customizeHome, keywords: "home sections reorder hide"),
        entry("Storage", "Cache, local music, Apple Music library", .storage, "space files clear"),
        SettingsSearchEntry(title: "Cached Songs", detail: "Songs kept from streaming", symbol: "internaldrive", route: .cachedSongs, keywords: "cache offline files"),
        entry("Local Music", "Import and folder sync", .storage, "files import folder mp3 flac"),
        SettingsSearchEntry(title: "Apple Music Library", detail: "Songs in your device library", symbol: "music.note", route: .appleMusicLibrary, keywords: "apple library device"),
        entry("Miscellaneous", "Swipe, player, screen and queue", .miscellaneous, "swipe queue history status bar"),
        entry("Advanced", "Experimental features and diagnostics", .advanced, "best part nerds diagnostic log share usage"),
        SettingsSearchEntry(title: "Diagnostic Log", detail: "On-device log you can share", symbol: "stethoscope", route: .diagnosticLog, keywords: "diagnostics log debug share"),
        entry("Integrations", "Accounts, addons, scrobbling, Jam", .integrations, "connect services"),
        entry("Recommendations", "Spotify or YouTube Music source", .integrations, "spotify youtube suggestions"),
        SettingsSearchEntry(title: "Accounts", detail: "YouTube Music and Spotify", symbol: "person.crop.circle", route: .accounts, keywords: "youtube spotify sign in login"),
        SettingsSearchEntry(title: "Addons", detail: "Installed addons and health", symbol: "puzzlepiece.extension", route: .addons, keywords: "tidal lossless source manifest health"),
        SettingsSearchEntry(title: "Scrobbling", detail: "Last.fm and listening profiles", symbol: "chart.bar", route: .scrobbling, keywords: "last.fm listenbrainz libre"),
        SettingsSearchEntry(title: "Jam", detail: "Listen together in a room", symbol: "person.2.wave.2", route: .jam, keywords: "room together party"),
        SettingsSearchEntry(title: "Profile", detail: "Name, photo, stats and badges", symbol: "person.crop.circle", route: .profile, keywords: "name photo avatar badges streak"),
        entry("Updates & About", "Version, updates, credits", .about, "version update download ipa credits license"),
    ]

    private static func entry(_ title: String, _ detail: String, _ folder: SettingsFolder, _ keywords: String) -> SettingsSearchEntry {
        SettingsSearchEntry(title: title, detail: detail, symbol: folder.symbol, route: .settingsFolder(folder), keywords: keywords)
    }

    static func results(for query: String) -> [SettingsSearchEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return [] }
        return entries.filter { $0.matches(trimmed) }
    }
}
