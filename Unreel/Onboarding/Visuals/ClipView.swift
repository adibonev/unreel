import AVFoundation
import SwiftUI
import UIKit

// A clip in the feed mocks (a Reel): its frame at 1 s as a still, with the clip playing muted in a loop
// over it while it's on screen (a page that isn't shown has no player) and its caller says it's in view
// (the demo's scrolling feed). With Reduce Motion only the still.
// The files are in Unreel/Resources/Clips, their sources in Design/feed/CREDITS.md.
struct ClipView: View {
    let name: String
    var isPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var still: UIImage?
    @State private var isOnScreen = false

    #if DEBUG
    // Screenshot tests only (Tests/ScreenSnapshotTests.swift); Debug builds only, so never in TestFlight:
    // only the still, so every picture shows the same frame (a playing clip is at a different moment in
    // each picture).
    static var isStillForSnapshots = false
    #endif

    // The still of each clip, read once, one clip at a time: two read at once (the demo's Reels row) came
    // out solid green on the simulator (run 43660543879).
    private static var stills: [String: UIImage] = [:]
    private static var lastRead: Task<UIImage?, Never>?

    private var url: URL? {
        Bundle.main.url(forResource: name, withExtension: "mp4")
    }

    private var plays: Bool {
        #if DEBUG
        if Self.isStillForSnapshots {
            return false
        }
        #endif
        return isOnScreen && isPlaying && !reduceMotion
    }

    var body: some View {
        Theme.secondary
            .overlay {
                if let still {
                    Image(uiImage: still)
                        .resizable()
                        .scaledToFill()
                }
            }
            .overlay {
                if plays, let url {
                    LoopingVideo(url: url, gravity: .resizeAspectFill)
                }
            }
            .clipped()
            .onAppear {
                isOnScreen = true
            }
            .onDisappear {
                isOnScreen = false
            }
            .task(id: name) {
                still = await Self.still(of: name, at: url)
            }
            .accessibilityHidden(true)
    }

    private static func still(of name: String, at url: URL?) async -> UIImage? {
        if let still = stills[name] {
            return still
        }
        guard let url else { return nil }
        let previous = lastRead
        let read = Task { () -> UIImage? in
            _ = await previous?.value
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.appliesPreferredTrackTransform = true
            guard let frame = try? await generator.image(at: CMTime(seconds: 1, preferredTimescale: 600)).image else {
                return nil
            }
            return UIImage(cgImage: frame)
        }
        lastRead = read
        let still = await read.value
        if let still {
            stills[name] = still
        }
        return still
    }
}
