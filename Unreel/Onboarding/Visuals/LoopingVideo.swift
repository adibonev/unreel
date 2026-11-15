import AVFoundation
import SwiftUI
import UIKit

// A muted video playing in a loop, without controls (the automation setup video, the feed mocks' clips,
// which fill their frame).
struct LoopingVideo: UIViewRepresentable {
    let url: URL
    var gravity = AVLayerVideoGravity.resizeAspect

    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }

        private let player = AVQueuePlayer()
        private var looper: AVPlayerLooper?

        init(url: URL, gravity: AVLayerVideoGravity) {
            super.init(frame: .zero)
            looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
            player.isMuted = true
            (layer as? AVPlayerLayer)?.player = player
            (layer as? AVPlayerLayer)?.videoGravity = gravity
            player.play()
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) is not used")
        }
    }

    func makeUIView(context: Context) -> PlayerView {
        PlayerView(url: url, gravity: gravity)
    }

    func updateUIView(_ view: PlayerView, context: Context) {}
}
