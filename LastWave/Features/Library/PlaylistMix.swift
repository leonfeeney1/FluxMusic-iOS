import SwiftUI

/// Spotify-style Playlist Mix: a saved transition recipe for one playlist.
/// Playback still runs through the existing Automix/crossfade engine
/// (`MixPlanner` + `RunningMix`); this only chooses, per playlist and
/// optionally per song pair, which style that engine is asked for and
/// where the cues sit. Nothing here fakes a transition the engine
/// cannot actually perform.
enum PlaylistMixType: String, CaseIterable, Codable, Identifiable, Sendable {
    case automix, fade, rise, bassSwap, cut
    var id: Self { self }
    var title: String {
        switch self {
        case .automix: "Automix"
        case .fade: "Fade"
        case .rise: "Rise"
        case .bassSwap: "Bass Swap"
        case .cut: "Cut"
        }
    }
    var detail: String {
        switch self {
        case .automix: "Beat-matched when both songs allow it, clean fade otherwise."
        case .fade: "Equal-power crossfade at each song's own tempo."
        case .rise: "The outgoing song holds its level while the next rises under it."
        case .bassSwap: "Both songs at full level, one low end at a time."
        case .cut: "A near-instant hand-over."
        }
    }
    var symbol: String {
        switch self {
        case .automix: "arrow.triangle.merge"
        case .fade: "waveform.path"
        case .rise: "chart.line.uptrend.xyaxis"
        case .bassSwap: "speaker.wave.3"
        case .cut: "scissors"
        }
    }
}

enum PlaylistMixCurve: String, CaseIterable, Codable, Identifiable, Sendable {
    case smooth, early, late
    var id: Self { self }
    var title: String { rawValue.capitalized }
    /// MixPlan.fadeBias: higher lets the old song hold on longer.
    var bias: Double { switch self { case .smooth: 0.5; case .early: 0.3; case .late: 0.7 } }
}

struct PlaylistTransition: Codable, Hashable, Sendable {
    var type: PlaylistMixType = .automix
    /// Seconds the two songs overlap. Ignored as an exact figure for
    /// Automix when beats match: the planner rounds to whole bars.
    var duration: Double = 8
    var curve: PlaylistMixCurve = .smooth
    /// Seconds before the end of the outgoing song where the mix
    /// starts. Nil lets the engine choose.
    var outroCue: Double?
    /// Seconds into the incoming song where it enters.
    var introCue: Double = 0
    var intensity: AutomixIntensity = .balanced

    var summary: String {
        var parts = [type.title, "\(Int(duration.rounded()))s", curve.title]
        if let outroCue { parts.append("out −\(Int(outroCue.rounded()))s") }
        if introCue > 0 { parts.append("in +\(Int(introCue.rounded()))s") }
        return parts.joined(separator: " · ")
    }
}

struct PlaylistMixConfig: Codable, Hashable, Sendable {
    var isEnabled = false
    var fallback = PlaylistTransition()
    /// Keyed by "fromTrackID->toTrackID".
    var overrides: [String: PlaylistTransition] = [:]

    func transition(from: Track, to: Track) -> PlaylistTransition {
        overrides["\(from.id)->\(to.id)"] ?? fallback
    }
}

/// Saved per playlist in UserDefaults; read by the player when a queue
/// was started from that playlist.
enum PlaylistMixStore {
    private static let key = "playlistMixConfigs"

    static func config(for playlistID: String) -> PlaylistMixConfig {
        all()[playlistID] ?? PlaylistMixConfig()
    }

    static func save(_ config: PlaylistMixConfig, for playlistID: String) {
        var configs = all()
        configs[playlistID] = config
        if let data = try? JSONEncoder().encode(configs) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private static func all() -> [String: PlaylistMixConfig] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([String: PlaylistMixConfig].self, from: data)
        else { return [:] }
        return decoded
    }
}

extension MixPlan {
    /// Applies a saved Playlist Mix transition on top of the engine's
    /// own plan. Cue and length overrides win; beat matching, tempo
    /// glide and bass hand-over stay the engine's.
    mutating func apply(_ transition: PlaylistTransition, outgoingDuration: TimeInterval) {
        length = min(max(transition.type == .cut ? min(transition.duration, 1) : transition.duration, 0.3), 30)
        fadeBias = transition.curve.bias
        switch transition.type {
        case .fade, .cut:
            shape = .equalPower
            bassSwap = nil
            tempo = 1
        case .rise:
            shape = .holdOutgoing
            bassSwap = nil
            tempo = 1
        case .bassSwap:
            shape = .bassSwap
            if bassSwap == nil { bassSwap = (at: 0.5, seconds: min(2, length / 2)) }
        case .automix:
            break
        }
        if let outroCue = transition.outroCue {
            cueOut = max(0, outgoingDuration - outroCue)
        } else if transition.type != .automix {
            cueOut = max(0, outgoingDuration - length)
        }
        cueIn = max(0, transition.introCue)
    }
}

/// Editor sheet: mode, playlist default, per-pair overrides, preview.
struct PlaylistMixView: View {
    let playlistID: String
    let playlistName: String
    let tracks: [Track]

    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss
    @State private var config = PlaylistMixConfig()
    @State private var editingPair: Int?
    @State private var isLoaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Mix This Playlist", isOn: $config.isEnabled).waveToggle()
                    Text("Transitions use the Automix engine. Saved for \(playlistName) only; other playlists keep your global Between Songs setting.")
                        .appTextFont(.footnote).foregroundStyle(Color.waveSecondary)
                }
                if config.isEnabled {
                    Section("Default Transition") {
                        TransitionEditor(transition: $config.fallback)
                    }
                    if tracks.count > 1 {
                        Section("Between Songs") {
                            ForEach(0..<(tracks.count - 1), id: \.self) { index in
                                Button {
                                    editingPair = index
                                } label: {
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("\(tracks[index].title) → \(tracks[index + 1].title)")
                                                .appTextFont(.subheadline, weight: .medium).lineLimit(1)
                                            Text(config.transition(from: tracks[index], to: tracks[index + 1]).summary)
                                                .appTextFont(.caption).foregroundStyle(Color.waveSecondary)
                                        }
                                        Spacer()
                                        if config.overrides["\(tracks[index].id)->\(tracks[index + 1].id)"] != nil {
                                            Text("Custom").appTextFont(.caption, weight: .bold).foregroundStyle(Color.waveAccent)
                                        }
                                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(Color.waveSecondary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Playlist Mix")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        PlaylistMixStore.save(config, for: playlistID)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .sheet(item: Binding(
                get: { editingPair.map { PairIndex(value: $0) } },
                set: { editingPair = $0?.value }
            )) { pair in
                PairTransitionView(
                    playlistID: playlistID,
                    from: tracks[pair.value], to: tracks[pair.value + 1],
                    fallback: config.fallback,
                    existing: config.overrides["\(tracks[pair.value].id)->\(tracks[pair.value + 1].id)"]
                ) { edited in
                    let key = "\(tracks[pair.value].id)->\(tracks[pair.value + 1].id)"
                    config.overrides[key] = edited
                }
            }
            .onAppear {
                guard !isLoaded else { return }
                isLoaded = true
                config = PlaylistMixStore.config(for: playlistID)
            }
        }
    }

    private struct PairIndex: Identifiable { let value: Int; var id: Int { value } }
}

private struct PairTransitionView: View {
    let playlistID: String
    let from: Track
    let to: Track
    let fallback: PlaylistTransition
    let existing: PlaylistTransition?
    let onSave: (PlaylistTransition?) -> Void

    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss
    @State private var transition = PlaylistTransition()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(from.title).appTextFont(.headline).lineLimit(1)
                        Label(to.title, systemImage: "arrow.down").appTextFont(.subheadline)
                            .foregroundStyle(Color.waveSecondary).lineLimit(1)
                    }
                }
                Section("Transition") { TransitionEditor(transition: $transition) }
                Section {
                    Button("Preview Transition", systemImage: "play.circle.fill") { preview() }
                    Text("Plays the end of \(from.title) into \(to.title) with these settings. The mix needs a few seconds to prepare, like normal playback.")
                        .appTextFont(.footnote).foregroundStyle(Color.waveSecondary)
                }
                if existing != nil {
                    Section {
                        Button("Use Playlist Default", role: .destructive) {
                            onSave(nil)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Edit Transition")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(transition); dismiss() }.fontWeight(.semibold)
                }
            }
            .onAppear { transition = existing ?? fallback }
        }
    }

    private func preview() {
        // Save first so the engine reads exactly what is on screen,
        // then play the pair and jump to just before the cue.
        var config = PlaylistMixStore.config(for: playlistID)
        config.isEnabled = true
        config.overrides["\(from.id)->\(to.id)"] = transition
        PlaylistMixStore.save(config, for: playlistID)
        services.player.play([from, to], startingAt: 0, playlistMixID: playlistID)
        let duration = from.duration ?? 0
        let cue = transition.outroCue.map { duration - $0 } ?? duration - transition.duration
        let target = max(0, cue - 6)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.2))
            if services.player.current?.id == from.id { services.player.seek(to: target) }
        }
    }
}

/// Type, duration, curve and cue controls, with a static curve graph.
struct TransitionEditor: View {
    @Binding var transition: PlaylistTransition

    var body: some View {
        Picker("Type", selection: $transition.type) {
            ForEach(PlaylistMixType.allCases) { type in
                Label(type.title, systemImage: type.symbol).tag(type)
            }
        }
        Text(transition.type.detail).appTextFont(.footnote).foregroundStyle(Color.waveSecondary)
        if transition.type == .automix {
            Picker("Intensity", selection: $transition.intensity) {
                Text("Subtle").tag(AutomixIntensity.subtle)
                Text("Balanced").tag(AutomixIntensity.balanced)
                Text("DJ").tag(AutomixIntensity.dj)
            }
            .pickerStyle(.segmented)
        }
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Duration")
                Spacer()
                Text("\(Int(transition.duration.rounded()))s").foregroundStyle(Color.waveSecondary)
            }
            Slider(value: $transition.duration, in: 1...30, step: 1)
        }
        Picker("Curve", selection: $transition.curve) {
            ForEach(PlaylistMixCurve.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        TransitionCurveGraph(transition: transition)
            .frame(height: 72)
            .accessibilityHidden(true)
        Toggle("Custom Outro Cue", isOn: Binding(
            get: { transition.outroCue != nil },
            set: { transition.outroCue = $0 ? max(transition.duration, 8) : nil }
        )).waveToggle()
        if transition.outroCue != nil {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Mix Starts Before End")
                    Spacer()
                    Text("\(Int((transition.outroCue ?? 0).rounded()))s").foregroundStyle(Color.waveSecondary)
                }
                Slider(value: Binding(
                    get: { transition.outroCue ?? transition.duration },
                    set: { transition.outroCue = $0 }
                ), in: 0...60, step: 1)
            }
        }
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Intro Cue")
                Spacer()
                Text(transition.introCue == 0 ? "Start" : "+\(Int(transition.introCue.rounded()))s")
                    .foregroundStyle(Color.waveSecondary)
            }
            Slider(value: $transition.introCue, in: 0...30, step: 1)
        }
    }
}

/// Static volume-curve preview drawn from the real MixPlan maths.
private struct TransitionCurveGraph: View {
    let transition: PlaylistTransition

    var body: some View {
        Canvas { context, size in
            var plan = MixPlan(cueOut: 0, length: max(transition.duration, 1))
            plan.apply(transition, outgoingDuration: 180)
            func path(incoming: Bool) -> Path {
                var path = Path()
                for step in 0...40 {
                    let progress = Double(step) / 40
                    let volumes = plan.volumes(at: progress)
                    let value = incoming ? volumes.incoming : volumes.outgoing
                    let point = CGPoint(x: size.width * progress, y: size.height * (1 - value) * 0.9 + size.height * 0.05)
                    if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                return path
            }
            context.stroke(path(incoming: false), with: .color(Color.waveSecondary), lineWidth: 2)
            context.stroke(path(incoming: true), with: .color(Color.waveAccent), lineWidth: 2.5)
        }
        .background(Color.waveCard, in: .rect(cornerRadius: 12, style: .continuous))
    }
}
