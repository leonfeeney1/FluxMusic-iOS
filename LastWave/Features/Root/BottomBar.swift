import SwiftUI

/// Apple's own tab bar with its Liquid Glass and the lens that follows a finger, on iPhones. An iPad would move it to the top.
@MainActor
enum SystemBar {
    static let isUsed = if #available(iOS 26.1, *) { UIDevice.current.userInterfaceIdiom == .phone } else { false }
}

extension View {
    /// The bar of the tab view and the mini player above it.
    @ViewBuilder
    func appBar(hasSong: Bool, zoom: Namespace.ID) -> some View {
        if #available(iOS 26.1, *), SystemBar.isUsed {
            tabBarMinimizeBehavior(.onScrollDown)
                .tabViewBottomAccessory(isEnabled: hasSong) { AccessoryPlayer(zoom: zoom) }
        } else {
            overlay {
                BottomBar(zoom: zoom)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .ignoresSafeArea(.keyboard)
            }
        }
    }

    /// On each tab: lists scroll clear of `BottomBar`, which lies over all tabs. The system's bar does that by itself.
    @ViewBuilder
    func clearOfBar(hasSong: Bool) -> some View {
        if SystemBar.isUsed {
            self
        } else {
            safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: BottomBar.height(hasSong: hasSong)) }
                .toolbar(.hidden, for: .tabBar)
        }
    }
}

@available(iOS 26.1, *)
private struct AccessoryPlayer: View {
    let zoom: Namespace.ID

    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View { MiniPlayer(zoom: zoom, place: placement == .inline ? .besideTabs : .aboveTabs) }
}

/// The dock with the mini player above it, lying over every tab: where the system's bar isn't used.
struct BottomBar: View {
    let zoom: Namespace.ID

    @Environment(AppServices.self) private var services

    private static let gap: CGFloat = 8

    /// What lists must keep free above the bottom safe area.
    static func height(hasSong: Bool) -> CGFloat {
        Dock.height + gap * 2 + (hasSong ? MiniPlayer.height + gap : 0)
    }

    var body: some View {
        let hasSong = services.player.current != nil
        VStack(spacing: Self.gap) {
            if hasSong {
                MiniPlayer(zoom: zoom)
                    .frame(maxWidth: 560)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            Dock()
                .frame(maxWidth: 560)
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.bottom, Self.gap)
        .frame(maxWidth: .infinity)
        .background {
            Group {
                if #available(iOS 26, *) {
                    // Glass needs the content behind it.
                    LinearGradient(colors: [.waveBackground.opacity(0), .waveBackground.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                } else {
                    // Content is gone by the middle of the upper pill, so nothing shows between the two.
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.waveBackground.opacity(0), .waveBackground], startPoint: .top, endPoint: .bottom)
                            .frame(height: 60)
                        Color.waveBackground
                    }
                    .padding(.top, -28)
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
        .animation(.smooth, value: hasSong)
    }
}

/// The tab bar in the Apple shape: symbol stacked over a small label, the
/// selected tab in the accent, the rest quiet, on one glass bar. The label
/// setting still decides whether labels show always, on the selected tab,
/// or not at all.
private struct Dock: View {
    static let height: CGFloat = 60
    @Environment(\.fluxTheme) private var theme

    @Environment(AppServices.self) private var services
    @Environment(Navigator.self) private var navigator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                let isOn = navigator.tab == tab
                let showsLabel = theme.dockStyle == .textTabs
                    || services.settings.tabBarLabels == .always
                    || (isOn && services.settings.tabBarLabels == .selected)
                Button { select(tab) } label: {
                    VStack(spacing: 2) {
                        if theme.dockStyle != .textTabs {
                            Image(systemName: tab.symbol)
                                .font(.system(size: theme.dockStyle == .fullBar ? 23 : 21, weight: .semibold))
                                .frame(height: 26)
                        }
                        if showsLabel {
                            Text(tab.title)
                                .appTextFont(.caption2, weight: .medium)
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(isOn && theme.dockStyle == .centerOrb ? Color.waveOnAccent : isOn ? Color.waveAccent : Color.waveSecondary)
                    .frame(maxWidth: .infinity, minHeight: Self.height - 12)
                    .background {
                        if isOn {
                            switch theme.dockStyle {
                            case .centerOrb:
                                Circle().fill(Color.waveAccentGradient)
                                    .frame(width: 46, height: 46).offset(y: -12)
                                    .shadow(color: Color.waveAccent.opacity(0.45), radius: 8, y: 3)
                            case .bubbleDock:
                                Capsule().fill(Color.waveAccent.opacity(0.22))
                                    .overlay { Capsule().strokeBorder(Color.waveAccent.opacity(0.55), lineWidth: 1) }
                                    .padding(.horizontal, 3).padding(.vertical, 2)
                            case .fullBar:
                                Rectangle().fill(Color.waveAccent.opacity(0.2)).padding(.horizontal, 2)
                                    .overlay(alignment: .top) { Rectangle().fill(Color.waveAccent).frame(height: 3) }
                            case .textTabs:
                                Capsule().fill(Color.waveAccent.opacity(0.16)).padding(.horizontal, 6).padding(.vertical, 8)
                            case .splitBar, .floatingPill:
                                RoundedRectangle(cornerRadius: theme.radius(18), style: .continuous)
                                    .fill(Color.waveAccent.opacity(theme.surface == .outline ? 0.16 : 0.12))
                                    .padding(.horizontal, 4)
                            }
                        } else if theme.dockStyle == .bubbleDock {
                            Capsule().fill(Color.waveControl.opacity(0.55)).padding(.horizontal, 3).padding(.vertical, 2)
                        }
                    }
                    .overlay(alignment: .trailing) {
                        if theme.dockStyle == .splitBar, tab != AppTab.allCases.last {
                            Rectangle().fill(Color.primary.opacity(0.14)).frame(width: 0.5, height: 30)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityShowsLargeContentViewer { Label(tab.title, systemImage: tab.symbol) }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .dockSurface(theme: theme)
        // The bar has a fixed height; larger sizes use the large content viewer, as a system tab bar does.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }

    private func select(_ tab: AppTab) {
        if navigator.tab == tab {
            navigator.paths[tab] = []
        } else {
            withAnimation(reduceMotion ? nil : .snappy(extraBounce: 0.1)) { navigator.tab = tab }
        }
    }
}

private extension View {
    @ViewBuilder
    func dockSurface(theme: FluxDesignTheme) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.dockStyle == .fullBar ? 6 : theme.radius(30), style: .continuous)
        if theme.surface == .glass, #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: shape)
                .overlay { shape.strokeBorder(.primary.opacity(theme.borderOpacity), lineWidth: 0.5) }
        } else {
            background(Color.waveCard, in: shape)
                .overlay { shape.strokeBorder(theme.surface == .outline ? Color.waveAccent.opacity(0.45) : Color.primary.opacity(theme.borderOpacity), lineWidth: theme.surface == .outline ? 1 : 0.5) }
                .shadow(color: .black.opacity(theme.shadowOpacity), radius: 16, y: 6)
        }
    }
}

extension AppTab {
    var title: String {
        switch self {
        case .home: "Home"
        case .explore: "Explore"
        case .stats: "Stats"
        case .library: "Library"
        case .search: "Search"
        }
    }

    var symbol: String {
        switch self {
        case .home: "house.fill"
        case .explore: "safari.fill"
        case .stats: "chart.bar.fill"
        case .library: "square.stack.fill"
        case .search: "magnifyingglass"
        }
    }
}
