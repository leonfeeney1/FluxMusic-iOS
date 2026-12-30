import SwiftUI

/// The icons in `Resources/Icons`. Black looks like the app's own icon but is an alternate too: since iOS 26.1,
/// going back to an app's own icon does nothing on some devices.
enum AppIcon: String, CaseIterable, Identifiable {
    case black, white, green, red, blue, purple, orange, pink, teal
    var id: Self { self }

    var alternateName: String { "AppIcon\(rawValue.capitalized)" }

    /// Actual alternate-icon artwork bundled by the packaging step, so previews match the home screen.
    var previewImage: UIImage? {
        for name in ["\(alternateName)60x60@3x", "\(alternateName)60x60@2x"] {
            if let path = Bundle.main.path(forResource: name, ofType: "png"),
               let image = UIImage(contentsOfFile: path) { return image }
        }
        return nil
    }

    var colors: (background: Color, lines: Color) {
        switch self {
        case .black: (.black, .white)
        case .white: (.white, .black)
        case .green: (.black, Color(red: 0.063, green: 0.725, blue: 0.506))
        case .red: (.black, Color(red: 0.937, green: 0.267, blue: 0.267))
        case .blue: (.black, Color(red: 0.231, green: 0.510, blue: 0.965))
        case .purple: (.black, Color(red: 0.659, green: 0.333, blue: 0.969))
        case .orange: (.black, Color(red: 0.976, green: 0.451, blue: 0.086))
        case .pink: (.black, Color(red: 0.925, green: 0.282, blue: 0.600))
        case .teal: (.black, Color(red: 0.078, green: 0.722, blue: 0.651))
        }
    }

    /// The accent theme this icon applies to the whole app.
    var theme: AccentTheme {
        switch self {
        case .black, .white: .neutral
        case .green: .green
        case .red: .red
        case .blue: .blue
        case .purple: .purple
        case .orange: .orange
        case .pink: .pink
        case .teal: .teal
        }
    }
}

struct AppIconPicker: View {
    @Environment(AppServices.self) private var services
    private static let side: CGFloat = 64

    /// Nil until the user has chosen one.
    @State private var current: String?
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            WaveSectionTitle("App Icon")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 3), spacing: 16) {
                ForEach(AppIcon.allCases) { icon in
                    let isOn = icon.alternateName == current ?? AppIcon.black.alternateName
                    Button { choose(icon) } label: { label(icon, isOn: isOn) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .padding(.vertical, 16)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: Metrics.cardRadius, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).stroke(.primary.opacity(0.08), lineWidth: 0.5) }
            if let problem { ProblemLabel(problem) }
        }
        .onAppear { current = UIApplication.shared.alternateIconName }
    }

    private func label(_ icon: AppIcon, isOn: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.side * 0.225, style: .continuous)
        return VStack(spacing: 8) {
            Group {
                if let preview = icon.previewImage {
                    Image(uiImage: preview).resizable().scaledToFill()
                } else {
                    WaveMark()
                        .fill(icon.colors.lines)
                        .frame(width: Self.side * 0.69, height: Self.side * 0.76)
                        .frame(width: Self.side, height: Self.side)
                        .background(icon.colors.background, in: shape)
                }
            }
            .frame(width: Self.side, height: Self.side)
            .clipShape(shape)
                .overlay { shape.stroke(.primary.opacity(0.15), lineWidth: 0.5) }
                .padding(4)
                .overlay {
                    if isOn { RoundedRectangle(cornerRadius: Self.side * 0.225 + 4, style: .continuous).stroke(Color.waveAccent, lineWidth: 2) }
                }
            Text(icon.rawValue.capitalized)
                .appTextFont(.footnote, weight: isOn ? .bold : .medium)
                .foregroundStyle(isOn ? Color.primary : Color.waveSecondary)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
    }

    private func choose(_ icon: AppIcon) {
        // The accent theme applies even if the icon itself cannot switch, when linked.
        if services.settings.iconThemeLinked {
            WaveTheme.setAccent(icon.theme)
        }
        guard icon.alternateName != current else { return }
        guard UIApplication.shared.supportsAlternateIcons else {
            problem = "This build does not include alternate icons."
            return
        }
        Task {
            do {
                try await UIApplication.shared.setAlternateIconName(icon.alternateName)
                problem = nil
            } catch {
                problem = error.localizedDescription
            }
            current = UIApplication.shared.alternateIconName
        }
    }
}
