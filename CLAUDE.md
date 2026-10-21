# Unreel — Instagram without Reels (iOS)

Full agent instructions: `.github/copilot-instructions.md`. Phase plan: `docs/PLAN.md`. Summary below.

## Product (decided)
- iOS 17+, Swift + SwiftUI. Instagram first; Facebook/YouTube later.
- instagram.com in one long-lived WKWebView; Reels always blocked (no toggle).
- Toggles behind a PIN held by another person: Reels sent in DMs (single reel, no swipe to next), Stories, suggested posts. 48h delayed unlock without the PIN.
- Redirect from the real Instagram via a Shortcuts automation (keeps notifications). Screen Time (FamilyControls `.individual`) is only the penalty: DeviceActivity detects real-Instagram use → shield.
- Deleting Unreel can't be blocked on iOS (we won't restrict other apps); leaving is made costly instead: "days protected" streak, 48h cool-off with streak-loss prompt, full re-onboarding after reinstall.
- Worldwide. English is the base language; also bg, de, es, fr, pt-BR. No hardcoded user-facing strings — String Catalog only. Filters must never depend on UI text (localized aria-labels).
- Products: com.adi.unreel.monthly / .yearly (7-day free trial) / .lifetime (no trial).

## Identifiers
- Team TUVMJC4VMX. App Group group.com.adi.unreel.
- Bundle IDs: com.adi.unreel, .monitor, .shieldconfig, .shieldaction (Family Controls Distribution approved).

## Build
- `project.yml` (XcodeGen) is the source of truth; the .xcodeproj and Config/*.plist|entitlements are generated, not committed.
- No Mac: every push to main builds on GitHub Actions (macos-15) and uploads to TestFlight with the ASC API key in repo secrets. Verify on device via TestFlight.

## Coding rules (Karpathy guidelines)
- State assumptions; ask when unclear. Simplest solution; no speculative abstractions or features.
- Change only what the task needs. Every phase ends with a concrete on-device check.
- Avoid for v1: own backend, RevenueCat, SwiftData, fetch/GraphQL patching, DI containers.
