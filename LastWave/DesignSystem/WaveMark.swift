import SwiftUI

/// The FluxMusic mark: a liquid F whose arms flow like waves, matching the
/// emerald-amber app icon, without its background.
struct WaveMark: Shape {
    /// Width over height.
    static let ratio: CGFloat = 58 / 74

    func path(in rect: CGRect) -> Path {
        // Places in the mark's own 108-point space; bounds x 30...88, y 16...90.
        let scale = min(rect.width / 58, rect.height / 74)
        let fit = CGAffineTransform(translationX: rect.midX, y: rect.midY).scaledBy(x: scale, y: scale).translatedBy(x: -59, y: -53)
        return Path { path in
            path.addRoundedRect(
                in: CGRect(x: 30, y: 16, width: 15, height: 74),
                cornerSize: CGSize(width: 7.5, height: 7.5), transform: fit
            )
            path.move(to: CGPoint(x: 30, y: 34), transform: fit)
            path.addCurve(to: CGPoint(x: 88, y: 20), control1: CGPoint(x: 48, y: 14), control2: CGPoint(x: 70, y: 12), transform: fit)
            path.addCurve(to: CGPoint(x: 30, y: 44), control1: CGPoint(x: 76, y: 34), control2: CGPoint(x: 58, y: 42), transform: fit)
            path.closeSubpath()
            path.move(to: CGPoint(x: 38, y: 56), transform: fit)
            path.addCurve(to: CGPoint(x: 80, y: 54), control1: CGPoint(x: 54, y: 48), control2: CGPoint(x: 68, y: 48), transform: fit)
            path.addCurve(to: CGPoint(x: 38, y: 64), control1: CGPoint(x: 68, y: 64), control2: CGPoint(x: 52, y: 66), transform: fit)
            path.closeSubpath()
        }
    }
}
