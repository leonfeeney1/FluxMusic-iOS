import SwiftUI

/// Playlist Mix, modelled on Metrolist's Mix (GPL-3.0, credited in
/// UPSTREAM_NOTICES.md): a per-playlist toggle, a saved transition per
/// song pair, preset recipes (Auto/Fade/Rise/Blend/Wave/Melt/Slam/
/// Dissolve/Surge/Afterglow/None, or Custom when ingredients are
/// changed by hand), blend length in bars, beat matching, and the four
/// ingredients Volume / EQ / Filter / Effects with Metrolist's style
/// names and ids. Playback runs through FluxMusic's Automix engine
/// (`MixPlanner` + `RunningMix`); ingredient styles are mapped onto
/// what that engine can really do (volume curves, bass swap, filter
/// sweep via the bass shelf, echo-out). Reverb styles use the echo
/// tail — there is no reverb unit in the tap, and the UI says so.
enum PlaylistMixStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case custom, auto, fade, rise, blend, wave, melt, slam, dissolve, surge, afterglow, none
    var id: Self { self }
    var title: String { self == .none ? "No transition" : rawValue.capitalized }
    /// Metrolist preset recipes: (volume, eq, filter, fx) style ids.
    var recipe: (volume: Int, eq: Int, filter: Int, fx: Int) {
        switch self {
        case .fade: (6, 4, 0, 0)
        case .rise: (7, 10, 13, 0)
        case .blend: (7, 1, 0, 0)
        case .wave: (7, 4, 11, 0)
        case .melt: (5, 4, 7, 0)
        case .slam: (1, 0, 0, 0)
        case .dissolve: (9, 10, 14, 5)
        case .surge: (9, 10, 14, 3)
        case .afterglow: (6, 4, 0, 1)
        case .auto, .custom: (12, 16, 0, 0) // Metrolist Auto volume/EQ
        case .none: (0, 0, 0, 0)
        }
    }
}

/// Legacy type kept so old saved configs still decode.
enum PlaylistMixType: String, CaseIterable, Codable, Identifiable, Sendable {
    case automix, fade, rise, bassSwap, cut
    var id: Self { self }
    var title: String { rawValue.capitalized }
    var style: PlaylistMixStyle {
        switch self { case .automix: .auto; case .fade: .fade; case .rise: .rise; case .bassSwap: .blend; case .cut: .slam }
    }
}

enum PlaylistMixCurve: String, CaseIterable, Codable, Identifiable, Sendable {
    case smooth, early, late
    var id: Self { self }
    var title: String { rawValue.capitalized }
    var bias: Double { switch self { case .smooth: 0.5; case .early: 0.3; case .late: 0.7 } }
}

/// One hand-placed point of a Custom volume curve (Metrolist CurvePoint).
struct MixCurvePoint: Codable, Hashable, Sendable {
    var u: Double
    var value: Double
}

struct PlaylistTransition: Codable, Hashable, Sendable {
    var type: PlaylistMixType = .automix
    var duration: Double = 8
    var curve: PlaylistMixCurve = .smooth
    var outroCue: Double?
    var introCue: Double = 0
    var intensity: AutomixIntensity = .balanced
    // Metrolist Mix fields.
    var style: PlaylistMixStyle = .auto
    var bars: Int = 4
    var beatMatch: Bool = true
    var volumeStyle: Int?
    var eqStyle: Int?
    var filterStyle: Int?
    var fxStyle: Int?
    var customOut: [MixCurvePoint]?
    var customIn: [MixCurvePoint]?

    var volumeChoice: Int { volumeStyle ?? style.recipe.volume }
    var eqChoice: Int { eqStyle ?? style.recipe.eq }
    var filterChoice: Int { filterStyle ?? style.recipe.filter }
    var fxChoice: Int { fxStyle ?? style.recipe.fx }
    var isCustom: Bool {
        style == .custom || volumeStyle != nil || eqStyle != nil || filterStyle != nil || fxStyle != nil || customOut != nil
    }
    /// Blend seconds at a tempo; 8s fallback without one (Metrolist).
    func blendSeconds(bpm: Double?) -> Double {
        if style == .none { return 0.3 }
        guard let bpm, bpm > 0 else { return duration }
        return min(Double(bars) * 240 / bpm, 35)
    }
    var summary: String {
        var parts = [isCustom && style != .custom ? "Custom" : style.title, "\(bars) bars"]
        if beatMatch { parts.append("Beat match") }
        if let outroCue { parts.append("out −\(Int(outroCue.rounded()))s") }
        if introCue > 0 { parts.append("in +\(Int(introCue.rounded()))s") }
        return parts.joined(separator: " · ")
    }

    enum CodingKeys: String, CodingKey {
        case type, duration, curve, outroCue, introCue, intensity, style, bars, beatMatch
        case volumeStyle, eqStyle, filterStyle, fxStyle, customOut, customIn
    }
    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = try c.decodeIfPresent(PlaylistMixType.self, forKey: .type) ?? .automix
        duration = try c.decodeIfPresent(Double.self, forKey: .duration) ?? 8
        curve = try c.decodeIfPresent(PlaylistMixCurve.self, forKey: .curve) ?? .smooth
        outroCue = try c.decodeIfPresent(Double.self, forKey: .outroCue)
        introCue = try c.decodeIfPresent(Double.self, forKey: .introCue) ?? 0
        intensity = try c.decodeIfPresent(AutomixIntensity.self, forKey: .intensity) ?? .balanced
        style = try c.decodeIfPresent(PlaylistMixStyle.self, forKey: .style) ?? type.style
        bars = try c.decodeIfPresent(Int.self, forKey: .bars) ?? 4
        beatMatch = try c.decodeIfPresent(Bool.self, forKey: .beatMatch) ?? true
        volumeStyle = try c.decodeIfPresent(Int.self, forKey: .volumeStyle)
        eqStyle = try c.decodeIfPresent(Int.self, forKey: .eqStyle)
        filterStyle = try c.decodeIfPresent(Int.self, forKey: .filterStyle)
        fxStyle = try c.decodeIfPresent(Int.self, forKey: .fxStyle)
        customOut = try c.decodeIfPresent([MixCurvePoint].self, forKey: .customOut)
        customIn = try c.decodeIfPresent([MixCurvePoint].self, forKey: .customIn)
    }
}

/// Metrolist ingredient style names, by native id.
enum MixIngredientNames {
    static let volume: [(Int, String)] = [
        (12, "Auto"), (6, "Smooth crossfade"), (7, "Overlap"), (5, "Fade in fade out"),
        (10, "Cut in fade out"), (9, "Fade in cut out"), (1, "Center cut"),
        (2, "Crossfade"), (11, "Fade in fast out"), (13, "Equal power"), (0, "None"),
    ]
    static let eq: [(Int, String)] = [
        (16, "Auto"), (4, "Center bass swap"), (10, "End bass swap"), (11, "Start bass swap"),
        (1, "3-band fade"), (12, "Quick bass cut"), (13, "Long bass cut"), (15, "Bass fade out"), (0, "None"),
    ]
    static let filter: [(Int, String)] = [
        (0, "None"), (10, "Low pass filter out"), (9, "Low pass filter in"),
        (11, "Low pass in, low pass out"), (13, "Low pass in, high pass out"),
        (6, "High pass filter out"), (5, "High pass filter in"),
        (7, "High pass in, high pass out"), (12, "High pass in, low pass out"),
        (14, "High pass filter half out"), (15, "Noise out end"),
    ]
    static let fx: [(Int, String)] = [
        (0, "None"), (1, "Reverb out center"), (2, "Reverb cut end"), (3, "Reverb out end"),
        (8, "Delay ½ cut end"), (9, "Delay ¾ cut end"), (4, "Echo ½ cut end"),
        (5, "Echo ½ out end"), (6, "Echo ¾ cut end"), (7, "Echo ¾ out end"),
        (10, "Echo 1 cut end"), (11, "Echo 1 out end"),
    ]
    static func name(_ table: [(Int, String)], _ id: Int) -> String {
        table.first { $0.0 == id }?.1 ?? "Style \(id)"
    }
}

struct PlaylistMixConfig: Codable, Hashable, Sendable {
    var isEnabled = false
    var fallback = PlaylistTransition()
    var overrides: [String: PlaylistTransition] = [:]
    func transition(from: Track, to: Track) -> PlaylistTransition {
        overrides["\(from.id)->\(to.id)"] ?? fallback
    }
}

enum PlaylistMixStore {
    private static let key = "playlistMixConfigs"
    static func config(for playlistID: String) -> PlaylistMixConfig { all()[playlistID] ?? PlaylistMixConfig() }
    static func save(_ config: PlaylistMixConfig, for playlistID: String) {
        var configs = all(); configs[playlistID] = config
        if let data = try? JSONEncoder().encode(configs) { UserDefaults.standard.set(data, forKey: key) }
    }
    private static func all() -> [String: PlaylistMixConfig] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([String: PlaylistMixConfig].self, from: data)
        else { return [:] }
        return decoded
    }
}

/// BPM + Camelot key per track, learned when the engine hears a song
/// (Metrolist stores a full analysis; FluxMusic keeps the badges).
struct MixTrackAnalysis: Codable, Hashable, Sendable {
    var bpm: Double?
    var camelot: String?
}
enum MixAnalysisStore {
    private static let key = "mixTrackAnalysis"
    static func analysis(for trackID: String) -> MixTrackAnalysis? { all()[trackID] }
    static func save(bpm: Double?, key songKey: SongKey?, for trackID: String) {
        guard bpm != nil || songKey != nil else { return }
        var map = all()
        map[trackID] = MixTrackAnalysis(bpm: bpm, camelot: songKey.map { "\($0.number)\($0.isMinor ? "A" : "B")" })
        if map.count > 2000 { map = Dictionary(uniqueKeysWithValues: Array(map.suffix(2000))) }
        if let data = try? JSONEncoder().encode(map) { UserDefaults.standard.set(data, forKey: key) }
    }
    private static func all() -> [String: MixTrackAnalysis] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([String: MixTrackAnalysis].self, from: data)
        else { return [:] }
        return decoded
    }
}

extension MixPlan {
    /// Applies a saved Mix transition on top of the engine's plan.
    mutating func apply(_ t: PlaylistTransition, outgoingDuration: TimeInterval) {
        let bpm = notes.oldBPM
        length = min(max(t.blendSeconds(bpm: bpm), 0.3), 35)
        fadeBias = t.curve.bias
        if !t.beatMatch { tempo = 1 }
        // Volume ingredient -> shape/bias.
        switch t.volumeChoice {
        case 7, 12: shape = .bassSwap // Overlap / Auto: both full, bass hands over
        case 5, 9, 10, 11: shape = .holdOutgoing
        case 1: shape = .equalPower; fadeBias = 0.5; length = min(length, max(0.3, length / 4))
        default: shape = .equalPower
        }
        if t.style == .none { shape = .equalPower; length = 0.3 }
        // EQ ingredient -> bass swap position.
        switch t.eqChoice {
        case 4, 1: bassSwap = (at: 0.5, seconds: min(2, length / 2))
        case 10, 16: bassSwap = (at: 0.92, seconds: min(1, length / 4))
        case 11: bassSwap = (at: 0.08, seconds: min(1, length / 4))
        case 12: bassSwap = (at: 0.85, seconds: 0.4)
        case 13: bassSwap = (at: 0.15, seconds: min(3, length / 2))
        case 15: bassSwap = (at: 0.5, seconds: length / 2)
        default: if shape != .bassSwap { bassSwap = nil }
        }
        if shape == .bassSwap, bassSwap == nil { bassSwap = (at: 0.5, seconds: min(2, length / 2)) }
        // Filter + Effects ingredients.
        filterStyle = t.filterChoice
        switch t.fxChoice {
        case 0: echoAmount = 0
        case 1, 2, 3: echoAmount = 0.35; echoSeconds = 0.28 // reverb styles: echo tail stands in
        case 4, 5, 8: echoAmount = 0.5; echoSeconds = (bpm.map { 30 / $0 } ?? 0.25)
        case 6, 7, 9: echoAmount = 0.5; echoSeconds = (bpm.map { 45 / $0 } ?? 0.375)
        default: echoAmount = 0.5; echoSeconds = (bpm.map { 60 / $0 } ?? 0.5)
        }
        customVolumeOut = t.customOut?.map { ($0.u, $0.value) }
        customVolumeIn = t.customIn?.map { ($0.u, $0.value) }
        if let outroCue = t.outroCue {
            cueOut = max(0, outgoingDuration - outroCue)
        } else if !t.beatMatch || t.style != .auto {
            cueOut = max(0, outgoingDuration - length)
        }
        cueIn = max(0, t.introCue)
    }
}

// MARK: - Editor

struct PlaylistMixView: View {
    let playlistID: String
    let playlistName: String
    let tracks: [Track]
    @Environment(\.dismiss) private var dismiss
    @State private var config = PlaylistMixConfig()
    @State private var editingPair: Int?
    @State private var isLoaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Mix", isOn: $config.isEnabled).waveToggle()
                    Text("Beat-matched transitions for \(playlistName), Metrolist style. Tap a pair to edit its transition; pairs without a custom edit use Auto.")
                        .appTextFont(.footnote).foregroundStyle(Color.waveSecondary)
                }
                if config.isEnabled {
                    Section("Default Transition") { TransitionEditor(transition: $config.fallback, from: tracks.first, to: tracks.dropFirst().first) }
                    if tracks.count > 1 {
                        Section("Between Songs") {
                            ForEach(0..<(tracks.count - 1), id: \.self) { index in
                                Button { editingPair = index } label: {
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text("\(tracks[index].title) → \(tracks[index + 1].title)")
                                                .appTextFont(.subheadline, weight: .medium).lineLimit(1)
                                            HStack(spacing: 6) {
                                                MixBadge(track: tracks[index])
                                                Image(systemName: "arrow.right").font(.caption2).foregroundStyle(Color.waveSecondary)
                                                MixBadge(track: tracks[index + 1])
                                                Text(config.transition(from: tracks[index], to: tracks[index + 1]).summary)
                                                    .appTextFont(.caption).foregroundStyle(Color.waveSecondary).lineLimit(1)
                                            }
                                        }
                                        Spacer()
                                        if config.overrides["\(tracks[index].id)->\(tracks[index + 1].id)"] != nil {
                                            Text("Custom").appTextFont(.caption, weight: .bold).foregroundStyle(Color.waveAccent)
                                        }
                                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(Color.waveSecondary)
                                    }
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Mix")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { PlaylistMixStore.save(config, for: playlistID); dismiss() }.fontWeight(.semibold)
                }
            }
            .sheet(item: Binding(get: { editingPair.map { PairIndex(value: $0) } }, set: { editingPair = $0?.value })) { pair in
                PairTransitionView(
                    playlistID: playlistID, from: tracks[pair.value], to: tracks[pair.value + 1],
                    fallback: config.fallback,
                    existing: config.overrides["\(tracks[pair.value].id)->\(tracks[pair.value + 1].id)"]
                ) { edited in config.overrides["\(tracks[pair.value].id)->\(tracks[pair.value + 1].id)"] = edited }
            }
            .onAppear { if !isLoaded { isLoaded = true; config = PlaylistMixStore.config(for: playlistID) } }
        }
    }
    private struct PairIndex: Identifiable { let value: Int; var id: Int { value } }
}

/// BPM + Camelot key chip, Metrolist style; quiet until analyzed.
struct MixBadge: View {
    let track: Track
    var body: some View {
        if let a = MixAnalysisStore.analysis(for: track.id), a.bpm != nil || a.camelot != nil {
            HStack(spacing: 4) {
                if let bpm = a.bpm { Text("\(Int(bpm.rounded()))").monospacedDigit() }
                if let key = a.camelot { Text(key) }
            }
            .appTextFont(.caption2, weight: .semibold)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Color.waveAccent.opacity(0.16), in: .rect(cornerRadius: 6, style: .continuous))
        }
    }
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
    @State private var isPreviewing = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    songRow(from); songRow(to)
                }
                Section { TransitionStage(transition: $transition, from: from, to: to).frame(height: 150) }
                Section { TransitionEditor(transition: $transition, from: from, to: to) }
                Section {
                    Button(isPreviewing ? "Stop Preview" : "Preview", systemImage: isPreviewing ? "stop.circle.fill" : "play.circle.fill") {
                        isPreviewing ? stopPreview() : preview()
                    }
                    Text("Plays into the transition with these settings. Reverb styles use an echo tail; FluxMusic has no reverb unit.")
                        .appTextFont(.footnote).foregroundStyle(Color.waveSecondary)
                }
                if existing != nil {
                    Section { Button("Use Auto", role: .destructive) { onSave(nil); dismiss() } }
                }
            }
            .navigationTitle("Transition")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(transition); dismiss() }.fontWeight(.semibold)
                }
            }
            .onAppear { transition = existing ?? fallback }
            .onDisappear { if isPreviewing { services.player.pause() } }
        }
    }
    private func songRow(_ track: Track) -> some View {
        HStack(spacing: 10) {
            Artwork(track: track, side: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title).appTextFont(.subheadline, weight: .semibold).lineLimit(1)
                Text(track.artistLine).appTextFont(.caption).foregroundStyle(Color.waveSecondary).lineLimit(1)
            }
            Spacer(); MixBadge(track: track)
        }
    }
    private func preview() {
        var config = PlaylistMixStore.config(for: playlistID)
        config.isEnabled = true
        config.overrides["\(from.id)->\(to.id)"] = transition
        PlaylistMixStore.save(config, for: playlistID)
        services.player.play([from, to], startingAt: 0, playlistMixID: playlistID)
        isPreviewing = true
        let duration = from.duration ?? 0
        let bpm = MixAnalysisStore.analysis(for: from.id)?.bpm
        let cue = transition.outroCue.map { duration - $0 } ?? duration - transition.blendSeconds(bpm: bpm)
        let target = max(0, cue - 6)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.2))
            if services.player.current?.id == from.id { services.player.seek(to: target) }
        }
    }
    private func stopPreview() { services.player.pause(); isPreviewing = false }
}

/// Overlapping stage: outgoing waveform top, incoming bottom, overlap
/// shaded, draggable start handles, beat grid by bars. Waveform bars
/// are a schematic of the overlap (no decoded waveform is stored);
/// curves and handles are the real recipe.
struct TransitionStage: View {
    @Binding var transition: PlaylistTransition
    let from: Track
    let to: Track
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let overlap = min(max(CGFloat(transition.bars) / 16, 0.12), 0.85)
            let startX = w * (1 - overlap)
            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    // Beat grid: 4 beats per bar across the overlap.
                    let beats = max(transition.bars * 4, 1)
                    for i in 0...beats {
                        let x = startX + (size.width - startX) * CGFloat(i) / CGFloat(beats)
                        var line = Path(); line.move(to: CGPoint(x: x, y: 0)); line.addLine(to: CGPoint(x: x, y: size.height))
                        context.stroke(line, with: .color(Color.waveSecondary.opacity(i % 4 == 0 ? 0.35 : 0.14)), lineWidth: 1)
                    }
                    func wave(seed: Int, top: Bool, color: Color) {
                        let bars = 56
                        for i in 0..<bars {
                            let x = size.width * CGFloat(i) / CGFloat(bars)
                            let v = abs(sin(Double(i * 7 + seed) * 0.7)) * 0.7 + abs(sin(Double(i + seed) * 0.23)) * 0.3
                            let bh = size.height * 0.34 * CGFloat(v)
                            let y = top ? size.height * 0.36 - bh : size.height * 0.64
                            context.fill(Path(roundedRect: CGRect(x: x, y: y, width: size.width / CGFloat(bars) * 0.6, height: max(bh, 2)), cornerRadius: 1),
                                         with: .color(color.opacity(x >= startX ? 0.95 : 0.4)))
                        }
                    }
                    wave(seed: abs(from.id.hashValue % 97), top: true, color: Color.waveSecondary)
                    wave(seed: abs(to.id.hashValue % 89), top: false, color: Color.waveAccent)
                    // Real volume curves over the overlap.
                    var plan = MixPlan(cueOut: 0, length: max(transition.blendSeconds(bpm: MixAnalysisStore.analysis(for: from.id)?.bpm), 1))
                    plan.apply(transition, outgoingDuration: from.duration ?? 180)
                    for incoming in [false, true] {
                        var path = Path()
                        for step in 0...40 {
                            let p = Double(step) / 40
                            let v = incoming ? plan.volumes(at: p).incoming : plan.volumes(at: p).outgoing
                            let point = CGPoint(x: startX + (size.width - startX) * p, y: size.height * (1 - v) * 0.9 + size.height * 0.05)
                            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
                        }
                        context.stroke(path, with: .color(incoming ? Color.waveAccent : Color.primary), lineWidth: 2)
                    }
                }
                // Draggable handles: left = blend start (bars), right = intro cue.
                handle(x: startX, h: h, label: "\(transition.bars) bars")
                    .gesture(DragGesture().onChanged { value in
                        let frac = min(max(1 - value.location.x / w, 0.05), 0.9)
                        let options = [2, 4, 8, 16]
                        transition.bars = options.min { abs(Double($0) / 16 - Double(frac)) < abs(Double($1) / 16 - Double(frac)) } ?? 4
                    })
                handle(x: w - 14, h: h, label: transition.introCue > 0 ? "in +\(Int(transition.introCue))s" : "in")
                    .gesture(DragGesture().onChanged { value in
                        transition.introCue = min(max(Double(w - value.location.x) / Double(w) * 30, 0), 30).rounded()
                    })
            }
        }
        .background(Color.waveCard, in: .rect(cornerRadius: 12, style: .continuous))
        .accessibilityLabel("Transition stage, \(transition.bars) bars")
    }
    private func handle(x: CGFloat, h: CGFloat, label: String) -> some View {
        VStack(spacing: 2) {
            RoundedRectangle(cornerRadius: 3).fill(Color.waveAccent).frame(width: 6, height: h * 0.7)
            Text(label).appTextFont(.caption2, weight: .bold).foregroundStyle(Color.waveAccent)
        }
        .frame(width: 44)
        .offset(x: x - 22, y: 4)
        .contentShape(.rect)
    }
}

/// Presets, bars, beat match, ingredients, custom curve, cues.
struct TransitionEditor: View {
    @Binding var transition: PlaylistTransition
    var from: Track?
    var to: Track?
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(PlaylistMixStyle.allCases) { style in
                    Button(style.title) {
                        transition.style = style
                        transition.volumeStyle = nil; transition.eqStyle = nil
                        transition.filterStyle = nil; transition.fxStyle = nil
                        if style != .custom { transition.customOut = nil; transition.customIn = nil }
                    }
                    .buttonStyle(.bordered)
                    .tint(((transition.style == style && !transition.isCustom) || (style == .custom && transition.isCustom)) ? Color.waveAccent : Color.waveSecondary)
                }
            }.padding(.vertical, 2)
        }
        Picker("Length", selection: $transition.bars) {
            ForEach([2, 4, 8, 16], id: \.self) { Text("\($0) bars").tag($0) }
        }.pickerStyle(.segmented)
        Toggle("Beat matching", isOn: $transition.beatMatch).waveToggle()
        ingredient("Volume", table: MixIngredientNames.volume, choice: transition.volumeChoice) { transition.volumeStyle = $0; transition.customOut = nil; transition.customIn = nil }
        ingredient("EQ", table: MixIngredientNames.eq, choice: transition.eqChoice) { transition.eqStyle = $0 }
        ingredient("Filter", table: MixIngredientNames.filter, choice: transition.filterChoice) { transition.filterStyle = $0 }
        ingredient("Effects", table: MixIngredientNames.fx, choice: transition.fxChoice) { transition.fxStyle = $0 }
        Toggle("Custom volume curve", isOn: Binding(
            get: { transition.customOut != nil },
            set: { on in
                transition.customOut = on ? [MixCurvePoint(u: 0, value: 1), MixCurvePoint(u: 0.5, value: 0.7), MixCurvePoint(u: 1, value: 0)] : nil
                transition.customIn = on ? [MixCurvePoint(u: 0, value: 0), MixCurvePoint(u: 0.5, value: 0.7), MixCurvePoint(u: 1, value: 1)] : nil
                if on { transition.style = .custom }
            }
        )).waveToggle()
        if transition.customOut != nil {
            CustomCurveEditor(outPoints: Binding(get: { transition.customOut ?? [] }, set: { transition.customOut = $0 }),
                              inPoints: Binding(get: { transition.customIn ?? [] }, set: { transition.customIn = $0 }))
                .frame(height: 110)
            Text("Drag the points. Grey is the outgoing song, accent the incoming.")
                .appTextFont(.caption).foregroundStyle(Color.waveSecondary)
        }
        Toggle("Custom outro cue", isOn: Binding(
            get: { transition.outroCue != nil },
            set: { transition.outroCue = $0 ? max(transition.duration, 8) : nil }
        )).waveToggle()
        if transition.outroCue != nil {
            sliderRow("Mix starts before end", value: Binding(get: { transition.outroCue ?? 8 }, set: { transition.outroCue = $0 }), range: 0...60)
        }
        sliderRow("Intro cue", value: $transition.introCue, range: 0...30)
    }
    private func ingredient(_ title: String, table: [(Int, String)], choice: Int, set: @escaping (Int) -> Void) -> some View {
        Picker(title, selection: Binding(get: { choice }, set: set)) {
            ForEach(table, id: \.0) { Text($0.1).tag($0.0) }
        }
    }
    private func sliderRow(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack { Text(title); Spacer(); Text("\(Int(value.wrappedValue.rounded()))s").foregroundStyle(Color.waveSecondary) }
            Slider(value: value, in: range, step: 1)
        }
    }
}

/// Draggable Custom volume-curve points (outgoing + incoming).
private struct CustomCurveEditor: View {
    @Binding var outPoints: [MixCurvePoint]
    @Binding var inPoints: [MixCurvePoint]
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Canvas { context, size in
                    for (points, color) in [(outPoints, Color.waveSecondary), (inPoints, Color.waveAccent)] {
                        var path = Path()
                        for (i, p) in points.enumerated() {
                            let point = CGPoint(x: size.width * p.u, y: size.height * (1 - p.value))
                            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                        }
                        context.stroke(path, with: .color(color), lineWidth: 2)
                    }
                }
                ForEach(Array(outPoints.enumerated()), id: \.offset) { index, point in
                    dot(at: point, size: geo.size, color: Color.waveSecondary)
                        .gesture(drag(index: index, size: geo.size, incoming: false))
                }
                ForEach(Array(inPoints.enumerated()), id: \.offset) { index, point in
                    dot(at: point, size: geo.size, color: Color.waveAccent)
                        .gesture(drag(index: index, size: geo.size, incoming: true))
                }
            }
        }
        .background(Color.waveCard, in: .rect(cornerRadius: 12, style: .continuous))
    }
    private func dot(at point: MixCurvePoint, size: CGSize, color: Color) -> some View {
        Circle().fill(color).frame(width: 18, height: 18)
            .position(x: size.width * point.u, y: size.height * (1 - point.value))
    }
    private func drag(index: Int, size: CGSize, incoming: Bool) -> some Gesture {
        DragGesture().onChanged { value in
            let u = min(max(value.location.x / size.width, 0), 1)
            let v = min(max(1 - value.location.y / size.height, 0), 1)
            if incoming, inPoints.indices.contains(index) {
                inPoints[index] = MixCurvePoint(u: index == 0 ? 0 : index == inPoints.count - 1 ? 1 : Double(u), value: Double(v))
            } else if outPoints.indices.contains(index) {
                outPoints[index] = MixCurvePoint(u: index == 0 ? 0 : index == outPoints.count - 1 ? 1 : Double(u), value: Double(v))
            }
        }
    }
}
