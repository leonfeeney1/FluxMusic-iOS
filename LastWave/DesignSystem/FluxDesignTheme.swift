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
        }
    }
    enum Surface { case glass, flat, outline }
    var surface: Surface {
        switch self {
        case .fluxGlass, .arctic, .sunsetVinyl: .glass
        case .editorial: .flat
        case .neonCircuit, .midnightStage: .outline
        }
    }
    var borderOpacity: Double {
        switch surface { case .glass: 0.08; case .flat: 0.14; case .outline: 0.34 }
    }
    var shadowOpacity: Double {
        switch self {
        case .editorial, .neonCircuit: 0
        case .arctic: 0.05
        default: 0.12
        }
    }
    /// Section spacing density.
    var spacingScale: CGFloat {
        switch self {
        case .arctic: 1.3
        case .editorial: 1.15
        case .neonCircuit: 0.8
        case .midnightStage: 0.9
        default: 1
        }
    }
    var uppercaseHeaders: Bool { self == .neonCircuit || self == .midnightStage }
    var headerTracking: CGFloat {
        switch self { case .neonCircuit: 1.6; case .midnightStage: 1.1; case .editorial: 0.4; default: -0.4 }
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
}
