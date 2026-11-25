import SwiftUI

// The demo's Home: the feed as Unreel shows it, full size and scrollable, in Instagram's page color. The
// stories row, then the friends' posts (DemoFeed.shown); the Reels and the suggested post never show. The
// posts are pictures, as in onboarding's phone, so nothing in them is a button.
struct DemoFeedView: View {
    @ScaledMetric(relativeTo: .body) private var storyAvatar: CGFloat = 64
    @ScaledMetric(relativeTo: .body) private var postAvatar: CGFloat = 32

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                storyRow
                RowDivider(leading: 0)
                ForEach(DemoFeed.shown) { post in
                    postView(post)
                }
            }
            // Room for the floating tab bar.
            .padding(.bottom, Theme.Space.xxl * 2)
        }
        .foregroundStyle(Theme.primary)
        .background(Color(uiColor: .instagramBackground).ignoresSafeArea())
    }

    private var storyRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: Theme.Space.m) {
                ForEach(DemoFeed.stories) { story in
                    VStack(spacing: Theme.Space.xxs) {
                        avatar(story.avatar, size: storyAvatar)
                            .padding(Theme.Space.xxs)
                            .background(Color(uiColor: .instagramBackground), in: Circle())
                            .padding(2)
                            .background(Theme.mark, in: Circle())
                        Text(verbatim: story.user)
                            .font(.caption)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, Theme.Space.s)
            .padding(.vertical, Theme.Space.s)
        }
    }

    // The header, the square photo, the post's icons and the "liked by" line.
    private func postView(_ post: DemoFeed.Post) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.Space.xs) {
                avatar(post.avatar, size: postAvatar)
                Text(verbatim: post.user)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: "ellipsis")
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Space.s)
            .padding(.vertical, Theme.Space.xs)
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    MockPhoto(name: post.photo, symbol: "photo")
                }
                .clipped()
                .accessibilityHidden(true)
            HStack(spacing: Theme.Space.m) {
                Image(systemName: "heart")
                Image(systemName: "bubble.right")
                Image(systemName: "paperplane")
                Spacer()
                Image(systemName: "bookmark")
            }
            .font(.title3)
            .padding(.horizontal, Theme.Space.s)
            .padding(.top, Theme.Space.s)
            .accessibilityHidden(true)
            Text("Liked by \(post.likedBy) and \(post.likes) others")
                .font(.footnote)
                .padding(.horizontal, Theme.Space.s)
                .padding(.top, Theme.Space.xs)
                .padding(.bottom, Theme.Space.m)
        }
        .accessibilityElement(children: .combine)
    }

    // A photo in a circle; a stranger (nil) gets a neutral one.
    private func avatar(_ photo: String?, size: CGFloat) -> some View {
        Group {
            if let photo {
                MockPhoto(name: photo, symbol: "person.fill")
            } else {
                Theme.separator
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}
