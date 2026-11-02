# Build plan — every phase ends with an on-device check

Work one phase at a time. A phase is done only when its check passes on the owner's iPhone via TestFlight.

| # | Phase | Scope | Done when |
|---|---|---|---|
| 0 | Foundation ✅ | XcodeGen project, 4 targets, App Group, Family Controls entitlement, String Catalog (en + bg, de, es, fr, pt-BR), CI → TestFlight, product list screen | Build arrives in TestFlight and shows the 3 products with prices |
| 1 | Browser core ✅ | One long-lived `WKWebView` (`WebViewStore`), default data store, fade-in without white flash, process-termination reload, back-swipe, pull-to-refresh, inline video, photo upload, external links → Safari | Login survives force-quit + 3 restarts; no white flash on cold start (screen recording, frame by frame); photo upload in a DM works; after 1 h in background the feed returns without a blank page |
| 2 | Filters ✅ | Bundled `filters.json` → ContentRuleList + documentStart CSS + small observer; URL route guard for `/reels/`, `/explore/`; debug overlay with match counts (debug builds only); HTML fixture test | 30-min recorded session: 0 visible Reels in feed, profiles, search, Explore ✅ (2026-11-01); a story that reshares a reel plays as a normal segment but can't open the full reel ✅ (2026-11-01); a reel link from a comment/shared link is blocked ✅ (DM and comment, 2026-11-01); tapping a Reels link returns within 300 ms ✅ (2–11 ms by router, link click and full load, on Home and in a DM thread, 2026-11-01); works with Instagram in Bulgarian AND English — Bulgarian waived by the owner (filters are structural only, never text-based), re-check during the Phase 6 localization pass; fixture test green in CI ✅ (15 captures, routes incl. editor and notifications) |
| 3 | Redirect + onboarding check | "Open Unreel" App Intent for a Shortcuts automation (App → Instagram → Is Opened → Run Immediately), manual setup steps (iOS 17–27), "Test now" button using an App Group timestamp. Moved to Phase 6: the textless video + captions and the iOS 27 shared-automation import | Test now: green "Works!" ✅ (1.4–2.9 s incl. Instagram's start, build 58; passes whenever our action runs within 15 s), Shortcuts' "Open App" instead of our action detected ✅, without the automation the test clearly fails ✅; still to check on device: Instagram opened from the home screen → lands in Unreel; Instagram DM notification → tap → lands in Unreel |
| 4 | Screen Time protection | `.individual` auth, picker with validation (Instagram app **and** the instagram.com web domain), Monitor threshold 2–3 min → shield, ShieldAction → local notification, revocation check on foreground, `denyAppRemoval`, browser hole (see open questions) | Delete the automation → Instagram is shielded within ~5 min; instagram.com in Safari/Chrome is blocked or penalized while Unreel's own browser keeps working; revoke Screen Time access → app shows "Protection is off"; Instagram can't be deleted while protected; record whether the automation still fires on a shielded app |
| 5 | PIN, toggles, 48h, streak | PBKDF2 PIN in Keychain, attempt limit, 48h unlock with server time, toggles (Reels from DMs, Stories, suggested posts) behind PIN; "days protected" streak + "you'll lose your N-day streak" prompt during the 48h cool-off | Unit tests for timer with injected `now`; changing the device clock doesn't shorten 48h; 5 wrong PINs → lockout; "Reels from DMs" opens one reel without disabling other filters and without swiping to the next; streak increments once per fully protected day (unit test with injected dates) and resets after protection is stopped or the app is reinstalled |
| 6 | UX, paywall, localization | Onboarding (springs, numericText, haptics) incl. the redirect setup's textless video + captions and the iOS 27 shared-automation import (from Phase 3), custom StoreKit 2 paywall, `.storekit` config, Reduce Motion, all strings translated | Sandbox purchases (monthly/yearly with trial, lifetime) + Restore + offline retry work; 0 untranslated strings in bg; smooth at 120 Hz in a screen recording |
| 7 | Submission | Review notes stressing the native layer, neutral name, disclaimer, privacy policy, App Privacy, screenshots | Approved; if rejected (4.2 / 5.2.2) fix only the stated reason |
| 8 | After launch | Remote `filters.json` (data only) + daily anonymous health ping; posting mode via own App Intent; then Facebook (own data store), then YouTube | A broken selector is detected within 24 h and fixed without an app update; posting mode creates no redirect loops (10 tries in a row) |

## Do NOT build (over-engineering for v1)
fetch/GraphQL patching · own backend · RevenueCat · SwiftData · iOS 26 SwiftUI `WebView` · several data stores for Instagram · DI containers / protocols "just in case" · signing `filters.json` before a remote channel exists · posting mode before the redirect is proven stable.

## Open questions to test on device (record results in the PR)
- **Browser hole — answered (build 60, 2026-11-02):** does `ManagedSettingsStore().shield.webDomains` (instagram.com) also block instagram.com inside Unreel's own WKWebView? If NO → shield the domain whenever protection is on. If YES → don't shield it; instead monitor web-domain usage with DeviceActivity and, over the threshold, shield the browser apps (unlock with PIN).
  - (a) `shield.webDomains` with the picker's instagram.com token blocks **nothing**: Safari and Chrome open instagram.com, Unreel works (`Fixtures/logs/unreel-urls-1793644372-build60-a-blocks-nothing.txt`).
  - (b) `webContent.blockedByFilter` (`.specific`: instagram.com, www.instagram.com) blocks Safari and Chrome ("Website Not Allowed") **and** Unreel's own WKWebView: `WebKitErrorDomain 105` "The URL was blocked by a content filter", then WebKit's `ContentFilterBlockedPage.html` (`Fixtures/logs/unreel-urls-1793644186-build60-b-blocks-unreel.txt`).
  - So neither closes the hole as is. Next (build 62): experiment (c), the filter on only while Unreel isn't in the foreground.
- Does the Shortcuts automation still fire when Instagram is shielded?
- Exactly which apps `denyAppRemoval` covers under `.individual`.
- iOS 27 shared shortcut: does "Run Immediately" survive the import? Is bug FB24252363 fixed?
- Does `continueInForeground` ask for confirmation when run from an automation?
- Can a single `/reel/{id}` be locked against swiping to the next reel?
- Does Instagram show a login checkpoint for a WKWebView login on a new account?

## Backlog — owner ideas for after launch (not v1)
- Story tray: friends' (personal accounts') stories before pages'. Owner, 2026-11-02: the native app shows personal accounts first, Unreel's tray (`/?variant=following`) shows a different order. First check whether the order comes from the Following variant (compare Safari's instagram.com For you tray with Unreel's). Blocked on a structural friend/page signal otherwise; the tray DOM has none and per-profile requests are out for v1.
- Feed switch Following / Favorites (`?variant=favorites`, Instagram's own list of up to 50 accounts). For you stays locked.

## Open v1 issue (owner, 2026-11-02)
- No unread indicator for DMs inside Unreel: a message arrived and nothing in Unreel showed it. Instagram's own bottom nav (hidden by us) carries the unread badge; our native tab bar has none. Next: capture Home's page structure while a DM is unread, then mirror the badge structurally on the Messages tab.

Decided 2026-10-28: carousel posts with videos (`/p/` with `<video>`) stay visible; only Reels are hidden.
