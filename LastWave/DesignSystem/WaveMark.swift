import SwiftUI
struct WaveMark: Shape {
    static let ratio: CGFloat = 58 / 74
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / 58, rect.height / 74)
        let fit = CGAffineTransform(translationX: rect.midX, y: rect.midY).scaledBy(x: scale, y: scale).translatedBy(x: -59, y: -53)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y).applying(fit) }
        return Path { path in
            path.addRoundedRect(in: CGRect(x: 30, y: 16, width: 15, height: 74), cornerSize: CGSize(width: 7.5, height: 7.5), transform: fit)
            path.move(to: p(30,34)); path.addCurve(to: p(88,20), control1: p(48,14), control2: p(70,12)); path.addCurve(to: p(30,44), control1: p(76,34), control2: p(58,42)); path.closeSubpath()
            path.move(to: p(38,56)); path.addCurve(to: p(80,54), control1: p(54,48), control2: p(68,48)); path.addCurve(to: p(38,64), control1: p(68,64), control2: p(52,66)); path.closeSubpath()
        }
    }
}
