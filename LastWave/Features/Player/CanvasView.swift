import AVFoundation
import SwiftUI
import UIKit

/// Plays a silent loop. Shows nothing until its first picture is there, so that the cover stays until then.
struct CanvasView: UIViewRepresentable {
    let canvas: CanvasLoop
    let isPlaying: Bool
    /// Frameless player: even a square loop fills the whole screen, cropped, like Spotify Canvas.
    var fillsScreen = false
    let onReady: @MainActor () -> Void

    func makeUIView(context: Context) -> LoopView { LoopView(canvas: canvas, fillsScreen: fillsScreen, onReady: onReady) }

    func updateUIView(_ view: LoopView, context: Context) {
        view.setPlaying(isPlaying)
    }

    static func dismantleUIView(_ view: LoopView, coordinator: ()) { view.stop() }

    final class LoopView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }

        let player: AVPlayer
        private var readiness: NSKeyValueObservation?
        private var observers: [any NSObjectProtocol] = []
        /// What SwiftUI last asked for. Backgrounding pauses regardless;
        /// foregrounding resumes only if this is still true.
        private var shouldPlay = false

        init(canvas: CanvasLoop, fillsScreen: Bool = false, onReady: @escaping @MainActor () -> Void) {
            // Decoration must not cost anything in Low Data Mode.
            let asset = AVURLAsset(url: canvas.url, options: [AVURLAssetAllowsConstrainedNetworkAccessKey: false])
            let item = AVPlayerItem(asset: asset)
            // A square loop replaces a cover card; only tall/frameless
            // loops fill the screen and earn the higher bitrate.
            item.preferredPeakBitRate = canvas.isTall || fillsScreen ? 3_000_000 : 1_500_000
            item.preferredForwardBufferDuration = 5
            player = AVPlayer(playerItem: item)
            super.init(frame: .zero)
            player.isMuted = true
            player.allowsExternalPlayback = false
            player.preventsDisplaySleepDuringVideoPlayback = false
            player.actionAtItemEnd = .none
            // Decoration never stalls playback to buffer itself.
            player.automaticallyWaitsToMinimizeStalling = false
            isUserInteractionEnabled = false
            guard let layer = layer as? AVPlayerLayer else { return }
            layer.player = player
            // Square loops replace a cover and keep all of it; tall ones, and
            // any loop in the frameless player, fill the screen edge to edge.
            layer.videoGravity = canvas.isTall || fillsScreen ? .resizeAspectFill : .resize
            readiness = layer.observe(\.isReadyForDisplay, options: [.initial, .new]) { layer, _ in
                let isReady = layer.isReadyForDisplay
                Task { @MainActor in if isReady { onReady() } }
            }
            observers.append(NotificationCenter.default.addObserver(
                forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
            ) { @Sendable [weak self] _ in
                MainActor.assumeIsolated { self?.restart() }
            })
            // Pause in the background even if SwiftUI never re-renders this
            // view (track changes with the screen off kept the loop
            // decoding), and resume on return only if it should be playing.
            observers.append(NotificationCenter.default.addObserver(
                forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
            ) { @Sendable [weak self] _ in
                MainActor.assumeIsolated { self?.player.pause() }
            })
            observers.append(NotificationCenter.default.addObserver(
                forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
            ) { @Sendable [weak self] _ in
                MainActor.assumeIsolated { self?.applyPlaying() }
            })
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Not made from a storyboard") }

        func setPlaying(_ playing: Bool) {
            shouldPlay = playing
            applyPlaying()
        }

        /// Idempotent: SwiftUI updates this view on every player tick, and
        /// calling play/pause at an already-correct rate is pure churn.
        private func applyPlaying() {
            if shouldPlay, UIApplication.shared.applicationState == .active {
                if player.rate == 0 { player.play() }
            } else if player.rate != 0 {
                player.pause()
            }
        }

        private func restart() {
            player.seek(to: .zero)
            applyPlaying()
        }

        func stop() {
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            readiness = nil
            shouldPlay = false
            player.pause()
            player.replaceCurrentItem(with: nil)
        }
    }
}
