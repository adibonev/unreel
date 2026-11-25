import Foundation

// App Review's demo (DemoMode): the feed Instagram would send, made of onboarding's mock photos and invented
// accounts (sources in Design/feed/CREDITS.md), and what Unreel shows of it. Reels and suggested posts are
// left out by kind, the way the real filters leave them out of Home; neither has a switch.
enum DemoFeed {
    struct Story: Identifiable {
        let user: String
        let avatar: String

        var id: String { user }
    }

    struct Post: Identifiable, Equatable {
        enum Kind {
            case friend
            case reel
            case suggested
        }

        let kind: Kind
        let user: String
        // In the asset catalog (MockPhoto); a stranger has no avatar of ours.
        let avatar: String?
        let photo: String
        let likedBy: String
        let likes: Int

        var id: String { user + photo }
    }

    static let stories = [
        Story(user: "maya.k", avatar: "FeedBeach"),
        Story(user: "tom_r", avatar: "FeedStreet"),
        Story(user: "lena.v", avatar: "FeedBridge"),
        Story(user: "biscuit", avatar: "FeedDog"),
    ]

    // Instagram's own order: friends' posts with two Reels and a suggested post among them (the onboarding
    // demo's accounts and clips).
    static let instagram = [
        Post(kind: .friend, user: "maya.k", avatar: "FeedBeach", photo: "FeedEiffel", likedBy: "tom_r", likes: 128),
        Post(kind: .reel, user: "drum.daily", avatar: nil, photo: "reel-drummer", likedBy: "maya.k", likes: 5_210),
        Post(kind: .suggested, user: "city.nights", avatar: nil, photo: "FeedCity", likedBy: "lena.v", likes: 2_048),
        Post(kind: .friend, user: "biscuit", avatar: "FeedDog", photo: "FeedDog", likedBy: "maya.k", likes: 342),
        Post(kind: .reel, user: "dance.daily", avatar: nil, photo: "reel-dance", likedBy: "tom_r", likes: 8_930),
        Post(kind: .friend, user: "tom_r", avatar: "FeedStreet", photo: "FeedPancakes", likedBy: "lena.v", likes: 54),
        Post(kind: .friend, user: "lena.v", avatar: "FeedBridge", photo: "FeedBridge", likedBy: "biscuit", likes: 97),
    ]

    // What the demo's Home shows: the friends' posts only.
    static let shown = instagram.filter { $0.kind == .friend }

    // The demo's "Hidden today" numbers.
    static func hiddenCount(_ kind: Post.Kind) -> Int {
        instagram.filter { $0.kind == kind }.count
    }
}
