import SwiftUI

// MARK: - Remix Lab

/// Live remix controls over the real audio chain: tempo, pitch, echo,
/// vocal cut, stereo width and EQ presets. Honest limit, stated in the
/// sheet: there are no separated stems, so "vocals" is the existing
/// mid-side vocal cut, not stem isolation.
struct RemixLabView: View {
    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss
    @AppStorage("remixLabPreset") private var presetName = "Original"

    private struct Preset: Identifiable {
        let name: String
        let symbol: String
        let tempo: Double
        let pitch: Double
        let echo: Double
        let vocalCut: Double
        let stereoWidth: Double
        let eqName: String?
        var id: String { name }
    }

    private static let presets: [Preset] = [
        Preset(name: "Original", symbol: "arrow.counterclockwise", tempo: 1, pitch: 0, echo: 0, vocalCut: 0, stereoWidth: 0, eqName: "Flat"),
        Preset(name: "Night Drive", symbol: "moon.stars.fill", tempo: 0.92, pitch: -2, echo: 0.25, vocalCut: 0, stereoWidth: 0.5, eqName: "Late Night"),
        Preset(name: "Club", symbol: "speaker.wave.3.fill", tempo: 1.06, pitch: 0, echo: 0.15, vocalCut: 0, stereoWidth: 0.8, eqName: "Electronic"),
        Preset(name: "Chipmunk", symbol: "hare.fill", tempo: 1.15, pitch: 5, echo: 0, vocalCut: 0, stereoWidth: 0.2, eqName: "Treble Boost"),
        Preset(name: "Deep", symbol: "tortoise.fill", tempo: 0.85, pitch: -4, echo: 0.2, vocalCut: 0, stereoWidth: 0.4, eqName: "Bass Boost"),
        Preset(name: "Karaoke", symbol: "mic.fill", tempo: 1, pitch: 0, echo: 0.3, vocalCut: 0.85, stereoWidth: 0.3, eqName: "Vocal"),
        Preset(name: "Stadium", symbol: "building.2.fill", tempo: 1, pitch: 0, echo: 0.65, vocalCut: 0, stereoWidth: 1, eqName: "Acoustic"),
    ]

    var body: some View {
        @Bindable var settings = services.settings
        NavigationStack {
            Form {
                Section("Presets") {
                    ScrollView(.horizontal) {
                        HStack(spacing: 10) {
                            ForEach(Self.presets) { preset in
                                Button {
                                    apply(preset)
                                } label: {
                                    VStack(spacing: 6) {
                                        Image(systemName: preset.symbol).font(.title3)
                                        Text(preset.name).appTextFont(.caption, weight: .semibold)
                                    }
                                    .frame(width: 76, height: 64)
                                    .background(
                                        presetName == preset.name ? Color.waveAccent.opacity(0.22) : Color.waveCard,
                                        in: .rect(cornerRadius: 14, style: .continuous)
                                    )
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(presetName == preset.name ? Color.waveAccent : .clear, lineWidth: 1.5)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .scrollIndicators(.hidden)
                }
                Section("Live Controls") {
                    slider("Tempo", value: Binding(
                        get: { settings.tempo },
                        set: { services.player.setRate(Float($0)); presetName = "Custom" }
                    ), range: 0.5...2, step: 0.01, text: "\(settings.tempo.formatted(.number.precision(.fractionLength(2))))×")
                    slider("Pitch", value: Binding(
                        get: { settings.pitchSemitones },
                        set: { settings.pitchSemitones = $0; presetName = "Custom" }
                    ), range: -12...12, step: 1,
                           text: settings.pitchSemitones == 0 ? "Original" : "\(settings.pitchSemitones > 0 ? "+" : "")\(Int(settings.pitchSemitones)) st")
                    slider("Echo", value: Binding(
                        get: { settings.remixEcho },
                        set: { settings.remixEcho = $0; presetName = "Custom" }
                    ), range: 0...1, step: 0.05, text: "\(Int(settings.remixEcho * 100))%")
                    slider("Echo Delay", value: $settings.remixEchoDelay, range: 0.1...0.9, step: 0.025,
                           text: "\(Int(settings.remixEchoDelay * 1000)) ms")
                    slider("Vocal Cut", value: Binding(
                        get: { settings.vocalCut },
                        set: { settings.vocalCut = $0; presetName = "Custom" }
                    ), range: 0...1, step: 0.05, text: "\(Int(settings.vocalCut * 100))%")
                    slider("Stereo Width", value: Binding(
                        get: { settings.stereoWidth },
                        set: { settings.stereoWidth = $0; presetName = "Custom" }
                    ), range: 0...1, step: 0.05, text: "\(Int(settings.stereoWidth * 100))%")
                }
                Section("Equalizer") {
                    Picker("EQ Preset", selection: Binding(
                        get: { EqualizerPreset.matching(settings.equalizer.gains)?.name ?? "Custom" },
                        set: { name in
                            if let preset = EqualizerPreset.all.first(where: { $0.name == name }) {
                                settings.equalizer.gains = preset.gains
                                settings.equalizer.isEnabled = name != "Flat"
                            }
                        }
                    )) {
                        ForEach(EqualizerPreset.all) { Text($0.name).tag($0.name) }
                        Text("Custom").tag("Custom")
                    }
                    Text("Full graphic and parametric EQ lives in Settings → Audio → Equalizer.")
                        .appTextFont(.footnote).foregroundStyle(Color.waveSecondary)
                }
                Section {
                    Button("Reset Remix", systemImage: "arrow.counterclockwise", role: .destructive) {
                        apply(Self.presets[0])
                    }
                    Text("No separated stems: vocal cut is mid-side reduction, so centred vocals fade but reverb and backing parts remain. Everything here is live and reversible.")
                        .appTextFont(.footnote).foregroundStyle(Color.waveSecondary)
                }
            }
            .navigationTitle("Remix Lab")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double, text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(text).foregroundStyle(Color.waveSecondary)
            }
            Slider(value: value, in: range, step: step)
        }
    }

    private func apply(_ preset: Preset) {
        let settings = services.settings
        services.player.setRate(Float(preset.tempo))
        settings.pitchSemitones = preset.pitch
        settings.remixEcho = preset.echo
        settings.vocalCut = preset.vocalCut
        settings.stereoWidth = preset.stereoWidth
        if let eqName = preset.eqName,
           let eq = EqualizerPreset.all.first(where: { $0.name == eqName }) {
            settings.equalizer.gains = eq.gains
            settings.equalizer.isEnabled = eqName != "Flat"
        }
        presetName = preset.name
    }
}

// MARK: - Music Video Director

enum DirectorEffect: String, CaseIterable, Identifiable, Sendable {
    case none, cinematic, neon, mono, dream, warm
    var id: Self { self }
    var title: String {
        switch self {
        case .none: "Original"
        case .cinematic: "Cinematic"
        case .neon: "Neon Nights"
        case .mono: "Mono Film"
        case .dream: "Dream"
        case .warm: "Golden Hour"
        }
    }
    var saturation: Double {
        switch self {
        case .none: 1
        case .cinematic: 0.82
        case .neon: 1.65
        case .mono: 0
        case .dream: 1.25
        case .warm: 1.2
        }
    }
    var contrast: Double {
        switch self {
        case .none, .dream: 1
        case .cinematic: 1.12
        case .neon: 1.18
        case .mono: 1.15
        case .warm: 1.05
        }
    }
    var hueDegrees: Double {
        switch self {
        case .none, .mono: 0
        case .cinematic: -6
        case .neon: 18
        case .dream: 10
        case .warm: -12
        }
    }
    var tint: Color {
        switch self {
        case .none, .mono: .clear
        case .cinematic: .teal.opacity(0.12)
        case .neon: .purple.opacity(0.20)
        case .dream: .pink.opacity(0.14)
        case .warm: .orange.opacity(0.16)
        }
    }
}

/// Applies the director grade to the player background (Canvas loop or
/// artwork). Static transforms plus one slow, gated drift; no
/// per-frame work when motion is off, off screen, or backgrounded.
struct DirectorGrade: ViewModifier {
    @Environment(AppServices.self) private var services
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false
    @State private var isVisible = false
    @State private var isDrifting = false

    func body(content: Content) -> some View {
        let settings = services.settings
        let effect = settings.directorEffect
        // Drift offset exists only while drift is actually running.
        // Before, the resting state still offset the whole background
        // (-10, +6), which uncovered a black strip along the right edge.
        let drifting = settings.directorMotion && isVisible && scenePhase == .active && !reduceMotion
        let offsetX = settings.directorPanX + (drifting ? (drift ? 10 : -10) : 0)
        let offsetY = settings.directorPanY + (drifting ? (drift ? -6 : 6) : 0)
        GeometryReader { proxy in
            // Zoom must always cover the pan: panning 60pt at 1x used to
            // pull the artwork off one edge and expose bare background.
            let cover = max(
                settings.directorZoom,
                proxy.size.width > 0 ? 1 + 2 * abs(offsetX) / proxy.size.width : 1,
                proxy.size.height > 0 ? 1 + 2 * abs(offsetY) / proxy.size.height : 1
            )
            content
                .saturation(effect.saturation)
                .contrast(effect.contrast)
                .hueRotation(.degrees(effect.hueDegrees))
                .frame(width: proxy.size.width, height: proxy.size.height)
                .scaleEffect(cover)
                .offset(x: offsetX, y: offsetY)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
                // Tint and vignette stay pinned to the screen, never
                // scaled or panned with the artwork under them.
                .overlay {
                    effect.tint.blendMode(.overlay).allowsHitTesting(false)
                }
                .overlay {
                    if settings.directorVignette {
                        RadialGradient(
                            colors: [.clear, .black.opacity(0.55)],
                            center: .center, startRadius: 180, endRadius: 560
                        )
                        .allowsHitTesting(false)
                    }
                }
        }
        .clipped()
        .onAppear { isVisible = true; startDrift() }
        .onDisappear { isVisible = false; stopDrift() }
        .onChange(of: scenePhase) { if scenePhase == .active { startDrift() } else { stopDrift() } }
        .onChange(of: services.settings.directorMotion) { if services.settings.directorMotion { startDrift() } else { stopDrift() } }
    }

    private func startDrift() {
        guard services.settings.directorMotion, isVisible, scenePhase == .active,
              !reduceMotion, !isDrifting else { return }
        isDrifting = true
        withAnimation(.easeInOut(duration: 16).repeatForever(autoreverses: true)) { drift = true }
    }

    private func stopDrift() {
        guard isDrifting else { return }
        isDrifting = false
        withTransaction(Transaction(animation: nil)) { drift = false }
    }
}

struct VideoDirectorView: View {
    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var settings = services.settings
        NavigationStack {
            Form {
                Section("Look") {
                    Picker("Effect", selection: $settings.directorEffect) {
                        ForEach(DirectorEffect.allCases) { Text($0.title).tag($0) }
                    }
                    Text("Grades the Canvas loop when the song has one, and the artwork when it does not. The grade stays on the player until you reset it.")
                        .appTextFont(.footnote).foregroundStyle(Color.waveSecondary)
                }
                Section("Camera") {
                    slider("Zoom", value: $settings.directorZoom, range: 1...1.8, text: "\(settings.directorZoom.formatted(.number.precision(.fractionLength(2))))×")
                    slider("Pan Left / Right", value: $settings.directorPanX, range: -60...60, text: "\(Int(settings.directorPanX))")
                    slider("Pan Up / Down", value: $settings.directorPanY, range: -60...60, text: "\(Int(settings.directorPanY))")
                    Toggle("Slow Camera Drift", isOn: $settings.directorMotion).waveToggle()
                    Toggle("Vignette", isOn: $settings.directorVignette).waveToggle()
                }
                Section {
                    Button("Reset Director", systemImage: "arrow.counterclockwise", role: .destructive) {
                        settings.directorEffect = .none
                        settings.directorZoom = 1
                        settings.directorPanX = 0
                        settings.directorPanY = 0
                        settings.directorMotion = false
                        settings.directorVignette = false
                    }
                }
            }
            .navigationTitle("Video Director")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(text).foregroundStyle(Color.waveSecondary)
            }
            Slider(value: value, in: range)
        }
    }
}

// MARK: - Artist World

/// An immersive room for one artist: hero artwork, rooms for top
/// songs, releases and the story, plus world radio from their top
/// tracks. Data is the same catalogue detail the artist page uses.
struct ArtistWorldView: View {
    let summary: ArtistSummary

    @Environment(AppServices.self) private var services
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var detail: ArtistDetail?
    @State private var room = Room.overview
    @State private var drift = false
    @State private var isVisible = false
    @State private var isDrifting = false

    private enum Room: String, CaseIterable, Identifiable {
        case overview, topSongs, releases, story
        var id: Self { self }
        var title: String {
            switch self {
            case .overview: "Overview"
            case .topSongs: "Top Songs"
            case .releases: "Releases"
            case .story: "Story"
            }
        }
    }

    private var shown: ArtistSummary { detail?.summary ?? summary }
    private var songs: [Track] { detail?.topTracks ?? [] }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                hero
                Picker("Room", selection: $room) {
                    ForEach(Room.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Metrics.margin)
                content
            }
            .padding(.bottom, Metrics.sectionGap)
        }
        .background { backdrop }
        .navigationTitle("\(shown.name) World")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if detail == nil {
                detail = try? await services.catalog.artist(id: summary.id)
            }
        }
        .onAppear { isVisible = true; startDrift() }
        .onDisappear { isVisible = false; stopDrift() }
        .onChange(of: scenePhase) { if scenePhase == .active { startDrift() } else { stopDrift() } }
    }

    private var backdrop: some View {
        Artwork(url: shown.artworkURL ?? summary.artworkURL, side: 240, hasCorners: false)
            .saturation(1.4)
            .blur(radius: 36, opaque: true)
            .scaleEffect(drift ? 1.12 : 1.04)
            .offset(x: drift ? -12 : 12)
            .overlay { Color.black.opacity(0.45) }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            Artwork(url: shown.artworkURL ?? summary.artworkURL, side: 132, isCircle: true)
            VStack(alignment: .leading, spacing: 4) {
                Text(shown.name).appTextFont(.largeTitle, weight: .bold)
                Text(shown.subtitle ?? "Artist World").appTextFont(.subheadline).foregroundStyle(Color.waveSecondary)
            }
            HStack(spacing: 10) {
                Button("Play World", systemImage: "play.fill") {
                    if !songs.isEmpty { services.player.play(songs, startingAt: 0) }
                }
                .buttonStyle(WavePillStyle())
                .disabled(songs.isEmpty)
                Button("World Radio", systemImage: "dot.radiowaves.left.and.right") {
                    Task { await playRadio() }
                }
                .buttonStyle(WavePillStyle(isProminent: false))
                .disabled(songs.isEmpty)
            }
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 16)
    }

    @ViewBuilder
    private var content: some View {
        if detail == nil {
            ProgressView().frame(maxWidth: .infinity, minHeight: 200)
        } else {
            switch room {
            case .overview:
                if !songs.isEmpty { songRows(Array(songs.prefix(5))) }
                ForEach(detail?.shelves.prefix(2) ?? []) { ShelfView(shelf: $0, pageArtist: summary.id) }
            case .topSongs:
                songRows(songs)
            case .releases:
                if let shelves = detail?.shelves, !shelves.isEmpty {
                    ForEach(shelves) { ShelfView(shelf: $0, pageArtist: summary.id) }
                } else {
                    emptyRoom("No releases listed for this artist yet.")
                }
            case .story:
                if let text = detail?.description {
                    ExpandableText(text: text)
                        .appTextFont(.body)
                        .padding(.horizontal, Metrics.margin)
                } else {
                    emptyRoom("No story for this artist yet. The music speaks first.")
                }
            }
        }
    }

    private func songRows(_ tracks: [Track]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(tracks.enumerated()), id: \.offset) { index, track in
                TrackRow(track: track) { services.player.play(songs, startingAt: index) }
                    .hairlineBelow(inset: 72, isVisible: index < tracks.count - 1)
            }
        }
        .padding(.horizontal, Metrics.margin)
    }

    private func emptyRoom(_ text: String) -> some View {
        Text(text)
            .appTextFont(.subheadline).foregroundStyle(Color.waveSecondary)
            .padding(.horizontal, Metrics.margin)
    }

    private func playRadio() async {
        guard let seed = songs.first else { return }
        let radio = (try? await services.catalog.radio(for: seed)) ?? []
        let queue = songs + radio.filter { candidate in !songs.contains { $0.id == candidate.id } }
        if !queue.isEmpty { services.player.play(queue, startingAt: 0) }
    }

    private func startDrift() {
        guard isVisible, scenePhase == .active, !reduceMotion, !isDrifting else { return }
        isDrifting = true
        withAnimation(.easeInOut(duration: 18).repeatForever(autoreverses: true)) { drift = true }
    }

    private func stopDrift() {
        guard isDrifting else { return }
        isDrifting = false
        withTransaction(Transaction(animation: nil)) { drift = false }
    }
}

// MARK: - Sonic Garden

/// A listening world that grows with real plays: one plant per top
/// artist, flowers for active days, a sun for the current streak.
/// Drawn in one Canvas at 12fps, paused off screen, in the
/// background, or under Reduce Motion.
struct SonicGardenView: View {
    @Environment(AppServices.self) private var services
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stats: ListeningStats?
    @State private var isVisible = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if let stats {
                    garden(stats)
                    levelCard(stats)
                    if let artists = stats.top[.artists], !artists.isEmpty {
                        artistPlants(artists)
                    }
                } else {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 240)
                }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 12)
            .padding(.bottom, Metrics.sectionGap)
        }
        .tabScreen()
        .navigationTitle("Sonic Garden")
        .task(id: services.listens.localRevision) { await load() }
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Sonic Garden").appTextFont(.largeTitle, weight: .bold)
            Text("Your listening, growing. Every play waters it.")
                .appTextFont(.subheadline).foregroundStyle(Color.waveSecondary)
        }
    }

    private func load() async {
        let start = Calendar.current.date(byAdding: .year, value: -1, to: .now) ?? .now
        guard let history = try? await services.listens.history(from: .local, since: start, refresh: false) else { return }
        stats = ListeningStats(history.listens, range: .year, calendar: .current, now: .now, since: start)
    }

    private func level(for stats: ListeningStats) -> Int {
        max(1, Int((Double(stats.total.plays) / 50).rounded(.down)) + 1)
    }

    private func garden(_ stats: ListeningStats) -> some View {
        let artists = Array((stats.top[.artists] ?? []).prefix(9))
        let flowers = min(stats.activeDays, 36)
        let streak = stats.currentStreak.days
        return TimelineView(.animation(
            minimumInterval: 1.0 / 12.0,
            paused: reduceMotion || !isVisible || scenePhase != .active
        )) { timeline in
            Canvas { context, size in
                let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                context.fill(
                    Path(CGRect(origin: .zero, size: size)),
                    with: .linearGradient(
                        Gradient(colors: [.black, Color.waveAccent.opacity(0.35)]),
                        startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)
                    )
                )
                // Sun sized by the current streak.
                let sunRadius = 18 + min(Double(streak), 30)
                let sun = CGPoint(x: size.width - 52, y: 52)
                context.fill(
                    Path(ellipseIn: CGRect(x: sun.x - sunRadius, y: sun.y - sunRadius, width: sunRadius * 2, height: sunRadius * 2)),
                    with: .color(.yellow.opacity(streak > 0 ? 0.9 : 0.35))
                )
                let ground = size.height - 36
                var soil = Path()
                soil.move(to: CGPoint(x: 0, y: ground + 18))
                soil.addQuadCurve(to: CGPoint(x: size.width, y: ground + 18),
                                  control: CGPoint(x: size.width / 2, y: ground - 30))
                soil.addLine(to: CGPoint(x: size.width, y: size.height))
                soil.addLine(to: CGPoint(x: 0, y: size.height))
                soil.closeSubpath()
                context.fill(soil, with: .color(.brown.opacity(0.5)))

                // One plant per top artist, height from plays.
                let maxPlays = max(artists.map(\.plays).max() ?? 1, 1)
                for (index, artist) in artists.enumerated() {
                    let x = size.width * (Double(index) + 0.5) / Double(max(artists.count, 1))
                    let growth = Double(artist.plays) / Double(maxPlays)
                    let height = 40 + growth * (size.height - 130)
                    let sway = sin(t * 0.7 + Double(index) * 1.7) * 5
                    let base = CGPoint(x: x, y: ground)
                    let top = CGPoint(x: x + sway, y: ground - height)
                    var stem = Path()
                    stem.move(to: base)
                    stem.addQuadCurve(to: top, control: CGPoint(x: x + sway * 0.3, y: ground - height * 0.55))
                    context.stroke(stem, with: .color(.green.opacity(0.9)),
                                   style: StrokeStyle(lineWidth: 3 + growth * 3, lineCap: .round))
                    let leaves = 3 + Int(growth * 5)
                    for leaf in 0..<leaves {
                        let frac = Double(leaf + 1) / Double(leaves + 1)
                        let y = ground - height * frac
                        let side: Double = leaf % 2 == 0 ? 1 : -1
                        let leafSize = 8 + growth * 9
                        var shape = Path()
                        shape.move(to: CGPoint(x: x + sway * frac, y: y))
                        shape.addQuadCurve(
                            to: CGPoint(x: x + sway * frac + side * leafSize, y: y - leafSize * 0.6),
                            control: CGPoint(x: x + sway * frac + side * leafSize * 0.4, y: y - leafSize)
                        )
                        shape.addQuadCurve(
                            to: CGPoint(x: x + sway * frac, y: y),
                            control: CGPoint(x: x + sway * frac + side * leafSize * 0.2, y: y + 2)
                        )
                        context.fill(shape, with: .color(Color.waveAccent.opacity(0.55 + frac * 0.4)))
                    }
                    context.fill(
                        Path(ellipseIn: CGRect(x: top.x - 8, y: top.y - 8, width: 16, height: 16)),
                        with: .color(.pink.opacity(0.9))
                    )
                }
                // Flowers for active days, deterministic scatter.
                for index in 0..<flowers {
                    let x = size.width * (0.04 + 0.92 * Double((index * 37) % 100) / 100)
                    let y = ground + 6 + Double((index * 53) % 18)
                    context.fill(
                        Path(ellipseIn: CGRect(x: x - 3, y: y - 3, width: 6, height: 6)),
                        with: .color(index % 3 == 0 ? .yellow : .pink.opacity(0.85))
                    )
                }
                if artists.isEmpty {
                    context.draw(
                        Text("Play a song to plant your first seed.").font(Font(WaveFontChoice.appChoice.uiFont(size: 15))).foregroundStyle(.white),
                        at: CGPoint(x: size.width / 2, y: size.height / 2)
                    )
                }
            }
        }
        .frame(height: 320)
        .clipShape(.rect(cornerRadius: Metrics.cardRadius, style: .continuous))
        .accessibilityLabel("Sonic Garden with \(artists.count) artist plants, \(flowers) active-day flowers, \(streak)-day streak")
    }

    private func levelCard(_ stats: ListeningStats) -> some View {
        let level = level(for: stats)
        let intoLevel = stats.total.plays % 50
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Garden Level \(level)", systemImage: "leaf.fill").waveFont(.section)
                Spacer()
                Text("\(stats.total.plays) plays").foregroundStyle(Color.waveSecondary)
            }
            ProgressView(value: Double(intoLevel), total: 50)
                .tint(Color.waveAccent)
            Text("\(50 - intoLevel) plays to level \(level + 1) · \(stats.activeDays) active days · \(stats.currentStreak.days)-day streak · \(stats.artistCount) artists planted")
                .appTextFont(.footnote).foregroundStyle(Color.waveSecondary)
        }
        .waveCard()
    }

    private func artistPlants(_ artists: [ListeningStats.TopItem]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your Plants").waveFont(.section)
            ForEach(Array(artists.prefix(9).enumerated()), id: \.offset) { _, artist in
                HStack(spacing: 12) {
                    Artwork(url: artist.artworkURL, side: 44, isCircle: true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(artist.title).appTextFont(.subheadline, weight: .semibold).lineLimit(1)
                        Text("\(artist.plays) plays").appTextFont(.caption).foregroundStyle(Color.waveSecondary)
                    }
                    Spacer()
                    Image(systemName: "leaf.fill").foregroundStyle(Color.waveAccent)
                }
            }
        }
        .waveCard()
    }
}

/// Stats entry card into the full Sonic Garden world.
struct SonicGardenEntry: View {
    @Environment(Navigator.self) private var navigator

    var body: some View {
        Button {
            navigator.open(.sonicGarden)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "leaf.fill")
                    .font(.title2)
                    .foregroundStyle(Color.waveAccent)
                    .frame(width: 48, height: 48)
                    .background(Color.waveAccent.opacity(0.16), in: .circle)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Sonic Garden").waveFont(.section)
                    Text("Your listening world, growing with every play.")
                        .appTextFont(.footnote).foregroundStyle(Color.waveSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Color.waveSecondary)
            }
        }
        .buttonStyle(.plain)
        .waveCard()
    }
}
