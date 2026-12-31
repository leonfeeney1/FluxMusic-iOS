import SwiftUI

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
