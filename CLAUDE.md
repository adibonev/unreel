# Unreel — Instagram without Reels (iOS)

Full agent instructions: `.github/copilot-instructions.md`. Phase plan: `docs/PLAN.md`. Summary below.

## Product (decided)
- iOS 17+, Swift + SwiftUI. Instagram first; Facebook/YouTube later.
- instagram.com in one long-lived WKWebView; Reels always blocked (no toggle).
- Optional 4-digit PIN held by another person (salted PBKDF2 hash in the Keychain; 5 wrong → locked 1 h). Every setting: stricter = free; less strict (a toggle on, changing/removing the PIN, stopping protection) = the PIN, or 48h without it (trusted time); a pending change shows its countdown and can be cancelled.
- PIN toggles: "Reels sent in DMs" (off by default; that one reel only, no swipe to next) and "Stories" (on by default). No "suggested posts" toggle.
- Home feed (owner, 2026-11-05): "Friends first" by default = Instagram's ranked feed with Reels and suggested posts (accounts not followed) hidden, ads kept (we're not an ad blocker); "Newest first" in the Unreel tab = Following, chronological, no ads, no Reels. Equally strict, so switching is free both ways (no PIN, at once). No other feed reachable.
- Stop protection: PIN = immediate, else 48h with a "you'll lose your N-day streak" prompt on every open; at the end the monitor, shield and web filter go and the user is told how to remove the automation (Reels stay hidden in Unreel). Streak "days protected" (owner, 2026-11-09): the day protection turns on is day 1, then +1 each calendar day; resets only on a definite end (the user's stop took effect, Screen Time denied, Instagram no longer the one selected app, StoreKit's own answer says no entitlement) or a reinstall, never on a status that is still settling; device only.
- Post in Instagram (owner, 2026-11-09): the real Instagram app for 15 minutes, at most 2 windows per local day, no PIN. A deliberate, documented exception to "less strict = PIN or 48h" (the daily limit keeps it from becoming a way to scroll); ending early is stricter, so free. Offered only when protection is on, the user is entitled and Instagram isn't shielded; iOS 26+ only (the Open Unreel intent stays in the background during a window; iOS 17–25 unchanged). No "Post Mode" name in the UI.
- Redirect from the real Instagram via a Shortcuts automation (keeps notifications). Screen Time (FamilyControls `.individual`) is only the penalty: DeviceActivity detects real-Instagram use → shield.
- Deleting Unreel can't be blocked on iOS (we won't restrict other apps); leaving is made costly instead: "days protected" streak, 48h cool-off with streak-loss prompt, full re-onboarding after reinstall.
- Onboarding mocks (owner, 2026-11-14): the official Instagram Glyph Gradient from Meta's brand pack, unmodified, on a white rounded tile with clear space around it, only in the Home Screen and Shortcuts mocks (owner, 2026-11-15: iOS shows it in the Shortcuts app picker too), never as a standalone badge. An accepted App Review 5.2.5 risk; it only ever stands for Instagram.
- Mock photos and clips (owner, 2026-11-14): the owner's own, used with the people's consent, or from Unsplash. Never from other people's Instagram or TikTok accounts. Sources in `Design/feed/CREDITS.md`.
- Worldwide. English is the base language; also bg, de, es, fr, pt-BR. No hardcoded user-facing strings — String Catalog only. Filters must never depend on UI text (localized aria-labels).
- Unreel's own screen (owner, 2026-11-05): a native tab in the middle of the tab bar, where Instagram has Reels (Home, Search, Unreel, Messages, Profile), shield icon. It holds the Home feed choice, protection status and "Days protected", the PIN toggles, the PIN, waiting changes with countdowns, and Stop protection / Turn back on. The debug menu keeps only debug tools until Phase 7.
- Hard paywall: at the end of onboarding the user starts the 7-day trial (monthly or yearly) or buys lifetime; without an entitlement Unreel shows only the paywall but never locks Instagram. When a trial or subscription ends without a purchase: stop the monitor, lift the shield, turn off the web filter, and tell the user how to remove the automation. Onboarding may ask one question (time spent in Instagram per day) and show a personal number computed only from that answer (per year, in days or hours). Any 'average' shown needs a named source (DataReportal/GWI 2026: 2 h 21 min a day on social media). No projections over a lifetime, no claims about other users or results we can't back (owner, 2026-11-10).
- Products: com.adi.unreel.monthly / .yearly (7-day free trial) / .lifetime (no trial). Prices in `docs/PLAN.md`; the paywall shows StoreKit's displayPrice only, plan names and descriptions from our String Catalog.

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
- User-facing text (onboarding, paywall, Unreel tab, notifications, App Store copy): use `.claude/skills/humanizer` and `.claude/skills/stop-slop` (owner, 2026-11-07: warm and plain, short; no colon-heavy lines, rule-of-three lists, dramatic fragments, em dashes, hype or claims we can't back). bg/de/es/fr/pt-BR written the way people talk in each language, not translated word for word. String Catalog rules still win. Never say 'Reels' in user-facing text or App Store copy (App Review 4.1(c)); say short videos / кратки видеа.
- Bulgarian (owner, 2026-11-07): informal "ти" everywhere (screens, buttons, alerts, notifications, the paywall, the Unreel tab, the shield texts), spoken and natural, the way you'd say it to a friend. Instagram's names stay in English as Instagram has them (Feed, Stories, Explore: "твоят Feed", "Stories на приятелите ти"), never "емисия" or "истории". iOS names stay exact (Екранно време, Бързи команди, Settings paths).
- Buttons that lead to a system permission request say Continue or Next, never Allow/Enable/Grant. Never draw or mimic a system permission alert in the app (App Review 5.1.1(iv), 2026-11-30).
- UI work: use `.claude/skills/swiftui-pro` and `.claude/skills/mobile-ios-design`; our rules win on conflicts (iOS 17 + Swift 5 mode, custom tab bar over the web views, literal String Catalog keys, no refactors of working code; see copilot-instructions §3).
