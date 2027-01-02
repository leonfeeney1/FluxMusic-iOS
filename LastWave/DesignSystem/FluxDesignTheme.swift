import SwiftUI

/// Six complete design languages for FluxMusic. A theme is not a colour
/// swap: palette, typeface, corner language, surface treatment, page
/// backdrop, dock/mini-player shape, section headers and the player
/// layout all change together, on every page from Home onwards.
/// Inspired by skin systems (palette + font + corners + outline + glass
/// + chrome as one unit); every value here is original to FluxMusic.
/// All decoration is static shapes rasterised once — no timers, no
/// per-frame blur — so switching themes costs one crossfade.
enum FluxDesignTheme: String, CaseIterable, Identifiable {
    case fluxGlass, neonCircuit, editorial, sunsetVinyl, arctic, midnightStage
    case gildedNoir, chromeTape, kyotoBloom, y2kBubble, saharaMirage, abyssal
    var id: Self { self }
    static let defaultsKey = "fluxDesignTheme"
    static var current: FluxDesignTheme {
        FluxDesignTheme(rawValue: UserDefaults.standard.string(forKey: defaultsKey) ?? "") ?? .fluxGlass
    }

    var title: String {
        switch self {
        case .fluxGlass: "Flux Glass"
        case .neonCircuit: "Neon Circuit"
        case .editorial: "Editorial"
        case .sunsetVinyl: "Sunset Vinyl"
        case .arctic: "Arctic"
        case .midnightStage: "Midnight Stage"
        case .gildedNoir: "Gilded Noir"
        case .chromeTape: "Chrome Tape"
        case .kyotoBloom: "Kyoto Bloom"
        case .y2kBubble: "Y2K Bubble"
        case .saharaMirage: "Sahara Mirage"
        case .abyssal: "Abyssal"
        }
    }
    var detail: String {
        switch self {
        case .fluxGlass: "Liquid glass, rounded type, breathing colour"
        case .neonCircuit: "Sharp outlined panels, mono type, circuit grid"
        case .editorial: "Paper-flat, serif headlines, hairline rules"
        case .sunsetVinyl: "Warm dusk, big soft corners, spinning-disc player"
        case .arctic: "Pale, airy, quiet pills, generous space"
        case .midnightStage: "True black stage, bold type, immersive player"
        case .gildedNoir: "Black and gold arches, magazine Home, orb dock"
        case .chromeTape: "Cassette deck player, tape-label rails, chunky keys"
        case .kyotoBloom: "Sakura poster wall, tilted art, petal backdrop"
        case .y2kBubble: "Chrome bubbles, stacked deck Home, round controls"
        case .saharaMirage: "Dune timeline Home, split dock, arc player"
        case .abyssal: "Deep ocean circles, sonar player, text tabs"
        }
    }
    var symbol: String {
        switch self {
        case .fluxGlass: "drop.fill"
        case .neonCircuit: "cpu"
        case .editorial: "textformat"
        case .sunsetVinyl: "opticaldisc.fill"
        case .arctic: "snowflake"
        case .midnightStage: "theatermasks.fill"
        case .gildedNoir: "crown.fill"
        case .chromeTape: "recordingtape"
        case .kyotoBloom: "camera.macro"
        case .y2kBubble: "bubbles.and.sparkles.fill"
        case .saharaMirage: "sun.horizon.fill"
        case .abyssal: "water.waves"
        }
    }
    /// Palette that moves with the design (existing colour engine).
    var colorTheme: WaveTheme {
        switch self {
        case .fluxGlass: .graphite
        case .neonCircuit: .ocean
        case .editorial: .amber
        case .sunsetVinyl: .sunset
        case .arctic: .midnight
        case .midnightStage: .violet
        case .gildedNoir: .amber
        case .chromeTape: .teal
        case .kyotoBloom: .rose
        case .y2kBubble: .violet
        case .saharaMirage: .sunset
        case .abyssal: .ocean
        }
    }
    var font: WaveFontChoice {
        switch self {
        case .fluxGlass: .rounded
        case .neonCircuit: .mono
        case .editorial: .serif
        case .sunsetVinyl: .georgia
        case .arctic: .system
        case .midnightStage: .futura
        case .gildedNoir: .didot
        case .chromeTape: .mono
        case .kyotoBloom: .rounded
        case .y2kBubble: .avenir
        case .saharaMirage: .georgia
        case .abyssal: .system
        }
    }
    var playerLayout: PlayerLayoutStyle {
        switch self {
        case .fluxGlass: .classic
        case .neonCircuit: .compact
        case .editorial: .minimal
        case .sunsetVinyl: .vinyl
        case .arctic: .minimal
        case .midnightStage: .immersive
        case .gildedNoir: .classic
        case .chromeTape: .compact
        case .kyotoBloom: .classic
        case .y2kBubble: .classic
        case .saharaMirage: .vinyl
        case .abyssal: .minimal
        }
    }
    /// Corner language: multiplier on every card/control radius.
    var cornerScale: CGFloat {
        switch self {
        case .fluxGlass: 1
        case .neonCircuit: 0.35
        case .editorial: 0.18
        case .sunsetVinyl: 1.7
        case .arctic: 1.35
        case .midnightStage: 0.7
        case .gildedNoir: 0.55
        case .chromeTape: 0.3
        case .kyotoBloom: 1.25
        case .y2kBubble: 2.1
        case .saharaMirage: 1.5
        case .abyssal: 1.8
        }
    }
    func radius(_ base: CGFloat) -> CGFloat { max(2, base * cornerScale) }
    /// Artwork corners follow the same language.
    var artworkFactor: CGFloat {
        switch self {
        case .fluxGlass: 1
        case .neonCircuit: 0.25
        case .editorial: 0.1
        case .sunsetVinyl: 2.2
        case .arctic: 1.6
        case .midnightStage: 0.6
        case .gildedNoir: 0.8
        case .chromeTape: 0.2
        case .kyotoBloom: 1.2
        case .y2kBubble: 2.4
        case .saharaMirage: 1.8
        case .abyssal: 3
        }
    }
    enum Surface { case glass, flat, outline }
    var surface: Surface {
        switch self {
        case .fluxGlass, .arctic, .sunsetVinyl, .kyotoBloom, .y2kBubble, .abyssal: .glass
        case .editorial, .saharaMirage: .flat
        case .neonCircuit, .midnightStage, .gildedNoir, .chromeTape: .outline
        }
    }
    var borderOpacity: Double {
        switch surface { case .glass: 0.08; case .flat: 0.14; case .outline: 0.34 }
    }
    var shadowOpacity: Double {
        switch self {
        case .editorial, .neonCircuit, .chromeTape: 0
        case .arctic, .kyotoBloom: 0.05
        case .y2kBubble, .gildedNoir: 0.2
        default: 0.12
        }
    }
    /// Section spacing density.
    var spacingScale: CGFloat {
        switch self {
        case .arctic: 1.3
        case .editorial, .kyotoBloom: 1.15
        case .neonCircuit, .chromeTape: 0.8
        case .midnightStage: 0.9
        case .saharaMirage: 1.2
        case .abyssal: 1.1
        default: 1
        }
    }
    var uppercaseHeaders: Bool { [.neonCircuit, .midnightStage, .chromeTape, .gildedNoir, .abyssal].contains(self) }
    var headerTracking: CGFloat {
        switch self { case .neonCircuit, .chromeTape: 1.6; case .midnightStage, .gildedNoir: 1.1; case .editorial, .saharaMirage: 0.4; case .abyssal: 0.8; default: -0.4 }
    }

    // MARK: Layout axes — arrangement itself changes, not just colour.
    enum HomeLayout { case standard, magazineGrid, railSections, posterWall, deckStack, timeline, heroCarousel }
    enum DockStyle { case floatingPill, fullBar, centerOrb, textTabs, splitBar, bubbleDock }
    enum ArtworkShapeKind { case squircle, arch, circle, tilted, cassette, fullBleed }
    enum PlayerArrangement { case standard, archHero, cassetteDeck, bubbleControls, sonarRings, duneArc, petalTilt }
    enum SectionStyle { case plain, ruled, tapeLabel, chipHeader, bubbleHeader, verticalLabel }

    var isExtravagant: Bool {
        [.gildedNoir, .chromeTape, .kyotoBloom, .y2kBubble, .saharaMirage, .abyssal].contains(self)
    }
    var homeLayout: HomeLayout {
        switch self {
        case .gildedNoir: .magazineGrid
        case .chromeTape: .railSections
        case .kyotoBloom: .posterWall
        case .y2kBubble: .deckStack
        case .saharaMirage: .timeline
        case .abyssal: .heroCarousel
        default: .standard
        }
    }
    var dockStyle: DockStyle {
        switch self {
        case .gildedNoir: .centerOrb
        case .chromeTape: .fullBar
        case .kyotoBloom: .floatingPill
        case .y2kBubble: .bubbleDock
        case .saharaMirage: .splitBar
        case .abyssal: .textTabs
        default: .floatingPill
        }
    }
    var artworkShape: ArtworkShapeKind {
        switch self {
        case .gildedNoir, .saharaMirage: .arch
        case .chromeTape: .cassette
        case .kyotoBloom: .tilted
        case .y2kBubble: .squircle
        case .abyssal, .sunsetVinyl: .circle
        case .midnightStage: .fullBleed
        default: .squircle
        }
    }
    var playerArrangement: PlayerArrangement {
        switch self {
        case .gildedNoir: .archHero
        case .chromeTape: .cassetteDeck
        case .kyotoBloom: .petalTilt
        case .y2kBubble: .bubbleControls
        case .saharaMirage: .duneArc
        case .abyssal: .sonarRings
        default: .standard
        }
    }
    var sectionStyle: SectionStyle {
        switch self {
        case .gildedNoir, .saharaMirage, .editorial: .ruled
        case .chromeTape: .tapeLabel
        case .kyotoBloom: .chipHeader
        case .y2kBubble: .bubbleHeader
        case .abyssal: .verticalLabel
        default: .plain
        }
    }
}

private struct FluxThemeKey: EnvironmentKey {
    static let defaultValue = FluxDesignTheme.fluxGlass
}
extension EnvironmentValues {
    var fluxTheme: FluxDesignTheme {
        get { self[FluxThemeKey.self] }
        set { self[FluxThemeKey.self] = newValue }
    }
}

/// Themed card surface used by liquidGlassCard and friends: glass themes
/// keep real Liquid Glass, flat themes are paper, outline themes are
/// defined panels with a clear edge. One place, every page.
struct FluxSurface: ViewModifier {
    var radius: CGFloat = 16
    @Environment(\.fluxTheme) private var theme
    func body(content: Content) -> some View {
        let r = theme.radius(radius)
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        switch theme.surface {
        case .glass:
            if #available(iOS 26, *) {
                content.clipShape(shape)
                    .background(Color.waveGlassTint.opacity(0.55), in: shape)
                    .glassEffect(.regular, in: shape)
                    .overlay { shape.strokeBorder(.primary.opacity(theme.borderOpacity), lineWidth: 0.5) }
                    .shadow(color: .black.opacity(theme.shadowOpacity), radius: 14, y: 6)
            } else {
                content.clipShape(shape)
                    .background(Color.waveCard, in: shape)
                    .overlay { shape.strokeBorder(.primary.opacity(theme.borderOpacity), lineWidth: 0.5) }
                    .shadow(color: .black.opacity(theme.shadowOpacity), radius: 10, y: 4)
            }
        case .flat, .outline:
            content.clipShape(shape)
                .background(Color.waveCard, in: shape)
                .overlay { shape.strokeBorder(Color.waveAccent.opacity(theme.surface == .outline ? 0.45 : theme.borderOpacity), lineWidth: theme.surface == .outline ? 1 : 0.5) }
        }
    }
}

/// Page backdrop per theme. Static geometry only, rasterised with
/// drawingGroup; Reduce Transparency drops the decoration entirely.
struct FluxBackdropArt: View {
    let theme: FluxDesignTheme
    var body: some View {
        switch theme {
        case .fluxGlass: ThemeBackdrop()
        case .neonCircuit: circuit
        case .editorial: editorial
        case .sunsetVinyl: sunset
        case .arctic: arctic
        case .midnightStage: stage
        case .gildedNoir: gilded
        case .chromeTape: tape
        case .kyotoBloom: kyoto
        case .y2kBubble: bubble
        case .saharaMirage: sahara
        case .abyssal: abyss
        }
    }
    private var wash: LinearGradient {
        LinearGradient(colors: [Color.waveAccent.opacity(0.26), Color.waveGlassTint.opacity(0.5), Color.waveBackground.opacity(0)],
                       startPoint: .top, endPoint: .bottom)
    }
    private var circuit: some View {
        ZStack(alignment: .top) {
            wash
            Canvas { ctx, size in
                var path = Path()
                let step: CGFloat = 44
                var x: CGFloat = 0
                while x <= size.width { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)); x += step }
                var y: CGFloat = 0
                while y <= size.height { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)); y += step }
                ctx.stroke(path, with: .color(Color.waveAccent.opacity(0.13)), lineWidth: 0.5)
            }
            .frame(height: 420)
            .mask { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom) }
        }.frame(height: 560).clipped().drawingGroup()
    }
    private var editorial: some View {
        VStack(spacing: 0) {
            Color.waveAccent.frame(height: 3)
            ForEach(0..<7, id: \.self) { i in
                Rectangle().fill(Color.primary.opacity(0.07)).frame(height: 0.5)
                    .padding(.top, i == 0 ? 54 : 46)
            }
            Spacer(minLength: 0)
        }.frame(height: 560).clipped()
    }
    private var sunset: some View {
        ZStack(alignment: .top) {
            wash
            Circle().fill(Color.waveAccentGradient)
                .frame(width: 340, height: 340).blur(radius: 46)
                .offset(x: 110, y: -170).opacity(0.55)
            Circle().strokeBorder(Color.waveAccent.opacity(0.35), lineWidth: 1)
                .frame(width: 460, height: 460).offset(x: 110, y: -230)
            Circle().strokeBorder(Color.waveAccent.opacity(0.18), lineWidth: 1)
                .frame(width: 580, height: 580).offset(x: 110, y: -290)
        }.frame(height: 560).clipped().drawingGroup()
    }
    private var arctic: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Color.waveGlassTint.opacity(0.85), Color.waveBackground.opacity(0)],
                           startPoint: .top, endPoint: .bottom)
            Ellipse().fill(Color.white.opacity(0.35)).frame(width: 520, height: 190)
                .blur(radius: 50).offset(x: -90, y: -110)
        }.frame(height: 560).clipped().drawingGroup()
    }
    private var stage: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.92)
            Canvas { ctx, size in
                for (i, frac) in [0.18, 0.5, 0.82].enumerated() {
                    var beam = Path()
                    let cx = size.width * frac
                    beam.move(to: CGPoint(x: cx, y: -10))
                    beam.addLine(to: CGPoint(x: cx - 120, y: size.height))
                    beam.addLine(to: CGPoint(x: cx + 120, y: size.height))
                    beam.closeSubpath()
                    ctx.fill(beam, with: .linearGradient(
                        Gradient(colors: [Color.waveAccent.opacity(i == 1 ? 0.34 : 0.2), .clear]),
                        startPoint: CGPoint(x: cx, y: 0), endPoint: CGPoint(x: cx, y: size.height)))
                }
            }.frame(height: 520)
            LinearGradient(colors: [.clear, Color.waveBackground], startPoint: .center, endPoint: .bottom)
        }.frame(height: 560).clipped().drawingGroup()
    }

    private var gilded: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.94)
            ForEach(0..<4, id: \.self) { i in
                UnevenRoundedRectangle(topLeadingRadius: 190, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 190)
                    .strokeBorder(Color.waveAccent.opacity(0.5 - Double(i) * 0.1), lineWidth: 1)
                    .frame(width: 300 + CGFloat(i) * 70, height: 460 + CGFloat(i) * 40)
                    .offset(y: -60)
            }
            LinearGradient(colors: [.clear, Color.waveBackground], startPoint: .center, endPoint: .bottom)
        }.frame(height: 560).clipped().drawingGroup()
    }
    private var tape: some View {
        ZStack(alignment: .top) {
            wash
            Canvas { ctx, size in
                for i in 0..<14 {
                    var stripe = Path()
                    let x = CGFloat(i) * 46 - 120
                    stripe.move(to: CGPoint(x: x, y: 0)); stripe.addLine(to: CGPoint(x: x + 180, y: size.height))
                    ctx.stroke(stripe, with: .color(Color.waveAccent.opacity(i % 3 == 0 ? 0.3 : 0.12)), lineWidth: i % 3 == 0 ? 7 : 2)
                }
            }.frame(height: 420)
            .mask { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom) }
        }.frame(height: 560).clipped().drawingGroup()
    }
    private var kyoto: some View {
        ZStack(alignment: .top) {
            wash
            Canvas { ctx, size in
                for i in 0..<26 {
                    let x = CGFloat((i * 67) % 390); let y = CGFloat((i * 43) % 400)
                    var petal = Path()
                    petal.move(to: CGPoint(x: x, y: y))
                    petal.addQuadCurve(to: CGPoint(x: x + 16, y: y + 8), control: CGPoint(x: x + 14, y: y - 6))
                    petal.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x + 2, y: y + 12))
                    ctx.fill(petal, with: .color(Color.waveAccent.opacity(0.35)))
                }
            }.frame(height: 460)
            .mask { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom) }
        }.frame(height: 560).clipped().drawingGroup()
    }
    private var bubble: some View {
        ZStack(alignment: .top) {
            wash
            ForEach(0..<7, id: \.self) { i in
                Circle().strokeBorder(Color.waveAccent.opacity(0.45), lineWidth: 1.5)
                    .background(Circle().fill(Color.white.opacity(0.14)))
                    .frame(width: 60 + CGFloat(i % 3) * 55, height: 60 + CGFloat(i % 3) * 55)
                    .offset(x: CGFloat((i * 83) % 320) - 160, y: CGFloat((i * 57) % 300) - 40)
            }
        }.frame(height: 560).clipped().drawingGroup()
    }
    private var sahara: some View {
        ZStack(alignment: .top) {
            wash
            Canvas { ctx, size in
                for i in 0..<4 {
                    var dune = Path(); let base = 190 + CGFloat(i) * 62
                    dune.move(to: CGPoint(x: 0, y: base))
                    dune.addQuadCurve(to: CGPoint(x: size.width, y: base - 50), control: CGPoint(x: size.width * 0.45, y: base - 130))
                    dune.addLine(to: CGPoint(x: size.width, y: size.height)); dune.addLine(to: CGPoint(x: 0, y: size.height)); dune.closeSubpath()
                    ctx.fill(dune, with: .color(Color.waveAccent.opacity(0.16 + Double(i) * 0.1)))
                }
            }.frame(height: 500)
            .mask { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom) }
        }.frame(height: 560).clipped().drawingGroup()
    }
    private var abyss: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Color.waveAccent.opacity(0.4), Color.waveBackground.opacity(0)], startPoint: .top, endPoint: .bottom)
            Canvas { ctx, size in
                for i in 0..<5 {
                    var wave = Path(); let base = 70 + CGFloat(i) * 64
                    wave.move(to: CGPoint(x: 0, y: base))
                    for step in 0...8 {
                        wave.addQuadCurve(to: CGPoint(x: size.width * CGFloat(step + 1) / 9, y: base),
                                          control: CGPoint(x: size.width * (CGFloat(step) + 0.5) / 9, y: base + (step % 2 == 0 ? -26 : 26)))
                    }
                    ctx.stroke(wave, with: .color(Color.waveAccent.opacity(0.4 - Double(i) * 0.06)), lineWidth: 1.5)
                }
                for i in 0..<22 {
                    let r = CGFloat(2 + (i % 4) * 2)
                    ctx.stroke(Path(ellipseIn: CGRect(x: CGFloat((i * 71) % 380), y: CGFloat((i * 53) % 420), width: r * 2, height: r * 2)),
                               with: .color(Color.waveAccent.opacity(0.5)), lineWidth: 1)
                }
            }.frame(height: 500)
            .mask { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom) }
        }.frame(height: 560).clipped().drawingGroup()
    }
}
