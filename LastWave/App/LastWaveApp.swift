import SwiftUI
import UIKit

@main
struct LastWaveApp: App {
    private let options: LaunchOptions
    @State private var services: AppServices
    @AppStorage(AccentTheme.defaultsKey) private var accentTheme = AccentTheme.neutral.rawValue
    @AppStorage(WaveTheme.defaultsKey) private var colorTheme = ""
    @AppStorage("appFont") private var appFont = WaveFontChoice.rounded.rawValue
    @AppStorage(FluxDesignTheme.defaultsKey) private var designTheme = FluxDesignTheme.fluxGlass.rawValue

    init() {
        let options = LaunchOptions()
        self.options = options
        let services = AppServices.make(for: options)
        _services = State(initialValue: services)
        // Background task handlers must be registered before launch ends.
        BackgroundRefresh.register(services: services)
        BackgroundRefresh.schedule()
    }

    var body: some Scene {
        WindowGroup {
            RootView(initialScreen: options.screen)
                .environment(services)
                .environment(\.fluxTheme, FluxDesignTheme(rawValue: designTheme) ?? .fluxGlass)
                .preferredColorScheme(services.settings.appearance.colorScheme)
                .tint(Color.waveAccent)
                .fontDesign((WaveFontChoice(rawValue: appFont) ?? .rounded).fontDesign)
                // Theme/accent taps crossfade the whole app instead of
                // snapping: colours are cached values, so this animates
                // colour changes only, with no rebuild storm behind it.
                .animation(.easeInOut(duration: 0.45), value: colorTheme)
                .animation(.easeInOut(duration: 0.45), value: accentTheme)
                .animation(.easeInOut(duration: 0.45), value: designTheme)
                // Navigation titles are UIKit, outside SwiftUI's font
                // environment, so they take the picked font by appearance.
                .onChange(of: appFont, initial: true) { _, raw in
                    let choice = WaveFontChoice(rawValue: raw) ?? .rounded
                    let appearance = UINavigationBarAppearance()
                    appearance.configureWithDefaultBackground()
                    appearance.largeTitleTextAttributes = [.font: choice.uiFont(size: 34, weight: .bold)]
                    appearance.titleTextAttributes = [.font: choice.uiFont(size: 17, weight: .semibold)]
                    UINavigationBar.appearance().standardAppearance = appearance
                    UINavigationBar.appearance().scrollEdgeAppearance = appearance
                    UINavigationBar.appearance().compactAppearance = appearance
                }
        }
    }
}
