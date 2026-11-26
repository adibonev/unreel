# Unreel — instructions for AI coding agents

Read this whole file before every task. Also read `docs/PLAN.md` (phases and done-checks).
`docs/research/architecture-report.md` is background research (Bulgarian) — consult it for details, but this file wins on any conflict.

## 1. What we are building

**Unreel: Ditch the Scroll** — an iOS app that lets people use Instagram **without Reels**, and makes it hard to escape back to the real Instagram app.

- The user keeps the useful parts of Instagram: feed of people they follow, Stories, DMs, posting, search.
- Reels are **always** blocked. There is no setting to turn them back on.
- Target user: someone who already tried Screen Time or apps like Dull and kept bypassing them. We are the *strict* option.
- Sold worldwide (subscription). English is the base language.

### Why we win vs. the main competitor (Dull, getdull.app)
Dull also wraps instagram.com in a WebView and redirects the real Instagram app — but via a Screen Time **shield**, which makes iOS **mute all Instagram notifications** (no DM alerts), needs 3 taps (shield → "send me to dull" → notification), and every protection is optional with one-tap escapes ("leave it as is", "skip for now", "bypass filters this session", redirect disabled instantly, 24h delay off by default).

### Second competitor: SocialLite (owner research 2026-11-05)
SocialLite (Sociallite LLC, App Store id6757661674, ~15–17k US ratings, claims "1M+ people") does the same thing on Instagram's mobile web (reviews: "uses a browser version of each platform"): it hides Reels, suggested posts and ads, keeps DMs and stories, plays a single DM reel, and has a 10-minute Post Mode, a sleep mode and a time counter. It shields the real Instagram permanently, so iOS mutes its notifications; reviewers missed DM notifications until it added its own push in 3.1.2. Pro costs $6.99–17.99/month or $19.99–47.90/year, and it tracks (App Privacy: identifiers used for tracking). Our edges over it, which lead the App Store text: native Instagram notifications via the Shortcuts redirect; strict (PIN held by another person, 48 h); cheaper; no tracking; Bulgarian.

Our differentiators — protect these in every design decision:
1. **Redirect that keeps notifications**: a Shortcuts personal automation ("When Instagram is opened → open Unreel") instead of a shield. ~1 s, tested on device.
2. **Strict by default**: no one-tap bypass, no "leave it as is". Loosening anything needs a PIN held by *another person* or a 48-hour wait.
3. **Setup verification**: onboarding proves the redirect works (user opens Instagram and must land in Unreel) before finishing.
4. **A Reel sent in a DM** can be watched (if the toggle is on) — only that single Reel, no swipe to the next one, other filters stay on.
5. Fast filter fixes (selectors as remote *data*, see §6), lower price, localized.

## 2. Architecture — three layers, keep it this simple

```
Real Instagram app ──(Shortcuts automation)──► Unreel app
                                                 │
            ┌────────────────────────────────────┼─────────────────────────┐
            │ Web layer                          │ Protection layer        │
            │ one WKWebView → instagram.com      │ FamilyControls .individual
            │ ContentRuleList + CSS + small JS   │ DeviceActivity monitor  │
            │ route guard (/reels, /explore)     │ → ManagedSettings shield│
            └────────────────────────────────────┴─────────────────────────┘
                          shared state: App Group group.com.adi.unreel
```

### 2.1 Web layer (main app)
- **One long-lived `WKWebView` per native tab** (Home, Search, Messages, Profile), each in a `WebTab` owned by `BrowserStore` (@Observable, owned by the SceneDelegate). Tabs are created lazily on first selection and kept alive; a UIKit container view controller adds each web view once (never re-parented) and switching tabs only changes visibility. SwiftUI never creates or recreates a web view.
- **The Unreel tab** (owner decision 2026-11-05) sits in the middle of the tab bar, where Instagram has Reels: Home, Search, Unreel, Messages, Profile, with a shield icon. It's a native SwiftUI screen over the web views (they stay in their container, hidden): protection status and the streak "Days protected" (numericText), the Home feed choice, the PIN toggles, the PIN, waiting changes with countdowns, Stop protection / Turn back on. It replaced the Protection screen in the debug menu; the debug menu keeps only debug tools (Shield now, Lift shield, logs, switches) until Phase 7.
- Native floating tab bar (Liquid Glass on iOS 26+, `.regularMaterial` before); Instagram's own bottom nav is hidden by an injected script (href/structure, never text). Links to `/direct/…` and the user's own profile switch to the Messages/Profile tab.
- `WKWebsiteDataStore.default()` — persists cookies/login across launches. (Per-platform stores only when Facebook arrives, iOS 17 `WKWebsiteDataStore(forIdentifier:)`.)
- Mobile Safari user agent. Log in with Instagram username/password (not "Continue with Facebook").
- Implement `webViewWebContentProcessDidTerminate` → reload (otherwise blank white page).
- Native feel: `allowsBackForwardNavigationGestures = true`, pull-to-refresh, `allowsInlineMediaPlayback = true`, disable link previews and zoom, correct safe areas, photo/camera upload for posting and DMs (localized Info.plist usage strings).
- No white flash: webview transparent over a matching background colour, keep it at opacity 0 and fade in when the page has drawn (not merely on didFinish).
- Links outside instagram.com open in Safari.

### 2.2 Filtering (inside the web layer)
Apply in this order; stop at the first layer that solves the problem:
1. **`WKContentRuleList`** (compiled JSON, `css-display-none` / `block`), compiled once and cached via `WKContentRuleListStore`. Applies before paint → no flash.
2. **CSS injected at `.atDocumentStart`** (`WKUserScript`, main frame), `:has()` allowed for hiding a parent.
3. **Small JS `MutationObserver`** only for what CSS can't do. Observe narrowly, batch with `requestAnimationFrame`, never scan the full document on every mutation.
4. **Route guard**: SPA navigation (`history.pushState`) does NOT trigger `decidePolicyFor`. Observe `webView.url` via KVO (and/or a tiny pushState hook in `.page` content world posting a message). Block `/reels/` and `/explore/` → go back/home within ~300 ms. `/reel/{id}` stays blocked even with the "Reels sent in DMs" toggle on: a reel sent in a DM plays in Instagram's in-chat player, not on `/reel/` (see the table below).

Every entry point to a Reel must be closed (Reels are reachable from many places, not just the Reels tab):
| Entry point | Required behaviour |
|---|---|
| Reels tab / `/reels/` | Hidden + route blocked |
| Explore grid / `/explore/` | Hidden + route blocked (search bar stays, results show accounts/hashtags, no reel tiles) |
| Reels in the home feed (suggested and from followed accounts) | Hidden |
| Suggested posts in the "Friends first" home feed (accounts the user doesn't follow) | Hidden (collapsed like Reels); ads stay |
| Reel tiles in search results and on profiles (Reels tab, reel tiles in the grid) | Hidden |
| **Stories that share a Reel** (reshared reel / "Watch Full Reel" link or sticker) | The segment stays visible and plays like any story segment (decided: auto-skipping left a black screen). Only opening the full reel is blocked: the "Watch Full Reel" link (`a[href^="/p/"]` in the story header) is hidden, and a `/p/` reel page reached anyway is sent back by the route guard |
| Post shared in a story (sticker → "View post" in a `[role="dialog"]`) | Opens normally (build 78; builds 74–76 hid it with the header rule). If the post is a reel, the destination decides: on its `/p/` page the post is collapsed and silenced and `reelPostPage` sends the user back |
| Reel links opened from anywhere else (shared links, comments, notifications) | Blocked |
| Reel sent in a DM | Blocked by default (the reel message is hidden, the player closed). With the PIN toggle "Reels sent in DMs" on: Instagram's in-chat player (`/direct/t/…`) shows only the shared reel (`[data-reel-type="reshared"]`); its suggested reels (`[data-reel-type="suggested"]`) and everything after the shared reel's block (the loader for more) stay hidden and silent whatever the toggle, so there's nothing to swipe to |

`/reel/{id}` and `/reels/` are always blocked: no path to a reel goes through them, the DM toggle included (decided 2026-11-03 from `Fixtures/dm-thread-reel-open.html`).
The exact DOM of stories with reshared reels must be inspected live (Instagram changes it often) — keep these selectors in `filters.json`.

Selector rules (critical — the app is worldwide):
- **Never** select by visible text or `aria-label` (they are localized). Use `href` patterns (`/reels/`, `/reel/`, `/explore/`), `data-*` attributes (e.g. `data-reel-type="suggested"`), `role`, and structure.
- Never rely on obfuscated class names.
- **Hide, don't remove** nodes React owns (removing `<main>` etc. breaks the page).
- Do **not** patch `fetch`/XHR/GraphQL in v1 (Reels share endpoints with normal posts → breaks the page).
- All selectors/rules live in one bundled `filters.json` (data, not code), loaded by the filter engine. Later the same JSON can be downloaded remotely (§6).

### 2.3 Redirect (Shortcuts)
- The user creates a personal automation: App → Instagram → "Is Opened" → Run Immediately → action "Open App: Unreel" (later: our own App Intent).
- iOS 27+: automations can be shared inside a shortcut (installed off, one toggle). iOS 17–26: manual setup with short textless video + localized captions.
- Verification: our App Intent / app launch writes a timestamp to the App Group; onboarding asks the user to open Instagram and checks for a fresh timestamp within a few seconds. Fail clearly if the automation is missing.
- `openAppWhenRun` is static; conditional logic (e.g. "posting mode" bypass window) needs iOS 26 `supportedModes`/`continueInForeground` — test on device before relying on it. Built for post windows (owner, 2026-11-09, `docs/PLAN.md` "v1 addition: Post Mode"): iOS 26+ `[.background, .foreground(.dynamic)]`, `openAppWhenRun` kept for iOS 17–25.

### 2.4 Protection layer (Screen Time, penalty only)
- `AuthorizationCenter.shared.requestAuthorization(for: .individual)`. Re-check `authorizationStatus` on every foreground and in extension callbacks (the publisher is unreliable). If revoked → show "Protection is off".
- `FamilyActivityPicker` → user selects Instagram (opaque tokens). Persist the `FamilyActivitySelection` (Codable) in App Group UserDefaults. Validate: exactly the intended app, not whole categories.
- `DeviceActivityMonitor` extension (`com.adi.unreel.monitor`): repeating 00:00–23:59 schedule, event threshold ~2–3 min of real-Instagram use = the automation was removed → apply `ManagedSettingsStore().shield.applications`. Make handlers idempotent; re-call `startMonitoring` on each app launch; keep the extension tiny (≈6 MB memory limit).
- Shield extensions: `ShieldConfiguration` (`.shieldconfig`) for our custom shield look; `ShieldAction` (`.shieldaction`) — a shield button cannot open our app (only `.none/.close/.defer`), so it posts a local notification "Open Unreel".
- Shielded apps get their notifications muted by iOS — that's why the shield is only the penalty, never the normal path.
- No `denyAppRemoval` (owner decision 2026-11-03): it would stop deleting every app on the phone, and we never restrict other apps.
- **Browser hole**: instagram.com in Safari/Chrome bypasses the Shortcuts redirect. Use the Screen Time web-domain shield for instagram.com — but first verify on device it does not also block Unreel's own WKWebView (all iOS browsers use WebKit). Fallback: monitor the web domain with DeviceActivity and shield browsers only as a penalty. See `docs/PLAN.md` open questions.

### 2.5 PIN, toggles, 48h unlock (owner decisions 2026-11-03)
- The PIN is **optional**: 4 digits, chosen by another person; store only a salted PBKDF2 hash in the Keychain (access group via App Group if extensions need it). 5 wrong attempts → PIN entry locked for 1 hour.
- Keychain usually survives reinstall but Apple doesn't guarantee it — don't build security on that. A reinstall starts over (owner, 2026-11-03): the first launch after a fresh install (no App Group marker yet) deletes any PIN and attempt count left in the Keychain. The lockout's hour uses the same trusted time as the 48 h.
- **Rule for every setting**: a stricter change is always free (no PIN). A less strict change needs the PIN, or without it (no PIN set, or the user doesn't have it) takes effect after 48 hours. A pending change shows its countdown and can be cancelled at any time. Less strict = turning a toggle on, changing or removing the PIN, stopping protection. Forgot the PIN → the 48-hour path.
- Toggles (filters.json rules marked `"pinToggle"` are lifted while their toggle is on):
  - "Reels sent in DMs": off by default. On → a reel shared in a DM plays as that one reel only, no swiping to the next.
  - "Stories": on by default. Off hides the story tray, profile highlights and the story viewer, your own stories too (posting a story still works); turning it back on needs the PIN or 48 h.
  - Reels everywhere else: always blocked, no toggle. No "suggested posts" toggle.
- Home feed (owner decision 2026-11-05, replaces "For you locked for good"): **"Friends first"** by default = Instagram's ranked home (`/`, "For you" on the web: friends' posts and stories first, like the app) with Reels and suggested posts (accounts the user doesn't follow, marked by the Follow button in the post header) hidden and ads kept; **"Newest first"**, chosen in the Unreel tab = Following (`/?variant=following`), chronological, no ads, no Reels. Both are equally strict, so switching is free both ways (no PIN, at once). The feed picker stays locked: no other feed is reachable.
- "Stop protection": with the PIN immediate; without it 48 hours. When it ends: stop the monitor, lift the shield, turn off the web filter, and tell the user how to remove the Shortcuts automation. Unreel itself keeps hiding Reels.
- 48 h uses trusted time (an HTTPS Date header is enough for v1) + monotonic uptime, so changing the device clock doesn't shorten it. Warn about the 48h rule clearly in onboarding and on the paywall.
- All of this lives in the Unreel tab (Phase 6a); Phase 5 had it on the Protection screen in the debug menu.

### 2.5b Deleting Unreel — accepted loophole, made costly (decided)
- iOS cannot block deleting only our app (under `.individual` Apple guarantees the authorized app is always deletable, and deletion removes our restrictions). We do NOT use the global "Deleting Apps: Don't Allow" restriction — the owner decided not to restrict other apps.
- Instead make leaving costly:
  - **Streak**: "days protected" counter on the main screen (stored on device only, App Group). The day protection turns on counts as day 1, and each calendar day after it adds one (owner, 2026-11-09). It resets when protection definitely ends (the user's stop, Screen Time denied, Instagram no longer the one selected app, no entitlement in StoreKit's own answer) or the app is reinstalled; a status that is still settling (Screen Time "not determined", a cached entitlement) never resets it.
  - Stopping protection from inside the app = the 48h cool-off; while counting down the app works normally and on every open asks "Still want to stop? You'll lose your N-day streak" with a prominent "Keep protection" button.
  - Deleting the app loses the streak, stats and settings (nothing in iCloud). Re-setup after reinstall goes through the full onboarding again (pause + Screen Time + redirect check; onboarding may ask one question (time spent in Instagram per day) and show a personal number computed only from that answer (per year, in days or hours); any 'average' shown needs a named source (DataReportal/GWI 2026: 2 h 21 min a day on social media); no projections over a lifetime, no claims about other users or results we can't back, owner 2026-11-10) — no "quick restore".
- Never shame or guilt-trip in copy; state facts ("Your 23-day streak will reset").
- **Don't advertise the loophole**: no UI, onboarding, FAQ or store text mentions that deleting the app removes protection. Talk only about the official path ("Stopping protection takes 48 hours").
- **Never state falsehoods** either: never claim the app can't be deleted or that deleting triggers a cool-off. Support answers honestly if asked.

### 2.6 Monetization (StoreKit 2, no RevenueCat in v1)
- Products: `com.adi.unreel.monthly`, `com.adi.unreel.yearly` (group "Pro", 7-day free trial each), `com.adi.unreel.lifetime` (non-consumable, no trial possible).
- Prices (owner, 2026-11-05; in `docs/PLAN.md`): monthly $2.99 and yearly $19.99 (US), lifetime tiered by country. The paywall shows StoreKit's `displayPrice` only, so no code depends on the numbers; the `.storekit` config uses them.
- Custom paywall (SubscriptionStoreView can't show the lifetime purchase well). Shown at the end of onboarding, after the user has seen Instagram without Reels.
- **Hard paywall** (owner decision 2026-11-05): at the end of onboarding the user starts the 7-day trial (monthly or yearly) or buys lifetime. Without an entitlement Unreel shows only the paywall, but never locks Instagram.
- Always listen to `Transaction.updates`; entitlement from `Transaction.currentEntitlements`; Restore button required; no "free trial toggle" UI (rejected since 2026); clear billed amounts.
- When a trial or subscription ends without a purchase: stop the monitor, lift the shield, turn off the web filter, and tell the user how to remove the automation. Never hold their Instagram hostage.
- Paid feature = the product as a whole, never "Screen Time blocking" itself (guideline 4.10).
- Test with a `.storekit` configuration file and sandbox.
- App Store Connect has **no Bulgarian** metadata localization, so `product.displayName`/`description` come back in English for Bulgarian users. In the paywall show **our own** localized plan names/descriptions from the String Catalog; take only `displayPrice` (and period/trial info) from StoreKit.

## 3. Code rules (Karpathy guidelines — mandatory)

User-facing text (onboarding, paywall, Unreel tab, notifications, App Store copy) uses the writing skills **humanizer** and **stop-slop** in `.claude/skills/` (owner, 2026-11-07): warm and plain like a person wrote it, short on screen; no colon-heavy lines, rule-of-three lists, dramatic fragments, em dashes, "built to…", hype, or claims we can't back. The skills are English-only: bg, de, es, fr and pt-BR are written the way people speak each language, not translated word for word. Bulgarian (owner, 2026-11-07): informal "ти" everywhere (screens, buttons, alerts, notifications, the paywall, the Unreel tab, the shield texts), spoken and natural, the way you'd say it to a friend. Instagram's names stay in English as Instagram has them (Feed, Stories, Explore: "твоят Feed", "Stories на приятелите ти"), never "емисия" or "истории". Never say 'Reels' in user-facing text or App Store copy (App Review 4.1(c)); say short videos / кратки видеа. iOS names stay exact (Екранно време, Бързи команди, Settings paths). String Catalog and the 5 languages still apply.

UI work also uses the agent skills in `.claude/skills/` (installed 2026-11-05): **swiftui-pro** (Paul Hudson, MIT: modern SwiftUI API, view composition, data flow, accessibility, Dynamic Type, localization, performance) and **mobile-ios-design** (Seth Hobson, MIT: Apple HIG, semantic colors and fonts, SF Symbols, adaptive layout). Where they conflict, this file and `CLAUDE.md` win: the deployment target stays iOS 17 and the Swift 5 language mode (swiftui-pro assumes iOS 27 and Swift 6.4); the native tab bar stays custom over the long-lived web views (not `TabView`); String Catalog keys stay literal strings (no generated symbols); `UIColor` is fine where SwiftUI has no dynamic equivalent (`UnreelStyle.swift`); "one type per file" and "no view-returning helper properties" apply to new code, never as a refactor of working code; no new dependencies.
- **Think first**: state assumptions in the PR description; if the task is ambiguous, ask instead of guessing.
- **Simplest thing that works**. No speculative features, no abstraction for one use, no protocols "for testability" unless a test needs it, no DI containers.
- **Change only what the task needs**. Don't reformat or refactor unrelated code; mention dead code instead of deleting it.
- **Verifiable goals**: every task ends with a concrete check (unit test, or a described on-device TestFlight check). Logic (PIN, 48h timer with injected `now`, stats math, filter JSON parsing) gets Swift Testing tests.
- Structure: plain feature folders (`Unreel/Web`, `Unreel/Protection`, `Unreel/Onboarding`, `Unreel/Paywall`, `Unreel/Settings`, `Unreel/Shared`). One `@Observable` store per feature. `Shared/` holds App Group keys and models used by extensions.
- **Localization**: every user-facing string via String Catalog (`Unreel/Resources/Localizable.xcstrings`) with English source and translations for bg, de, es, fr, pt-BR. Never hardcode UI text. Info.plist usage strings via `InfoPlist.xcstrings`.
- UI: SwiftUI, iOS 17 APIs. Springs everywhere (`.smooth`/`.snappy`, bounce ≤ 0.15), `contentTransition(.numericText())` for counting numbers, `.sensoryFeedback` for haptics, respect Reduce Motion. Keep `body` cheap; keep fast-changing values (timers) out of shared state.
- Don't add dependencies (SPM packages) without a clear need stated in the PR.

## 4. Build & CI (there is no Mac)
- `project.yml` (XcodeGen) is the single source of truth. **Never commit `*.xcodeproj`**. Info.plists and entitlements are generated from `project.yml` into `Config/` — edit `project.yml`, not those files. New source folders must be added to the right target in `project.yml`.
- Deployment target iOS 17.0, iPhone only (`TARGETED_DEVICE_FAMILY: "1"` set **per target** — XcodeGen defaults iOS targets to iPhone+iPad and App Store validation then fails).
- App lifecycle: UIKit AppDelegate + SceneDelegate with UIApplicationSceneManifest (SwiftUI App without a scene manifest crashed WKWebView on iOS 27). Keep Xcode-template Info.plist keys.
- Targets: `Unreel` (app), `UnreelMonitor`, `UnreelShieldConfig`, `UnreelShieldAction`. All share App Group `group.com.adi.unreel` and `com.apple.developer.family-controls`. Team `TUVMJC4VMX`. Debug: automatic signing. Release (CI archive): manual App Store signing with one Apple Distribution certificate from the repo secrets (`DIST_CERT_P12_BASE64`, `DIST_CERT_PASSWORD`) and profiles "Unreel CI <bundle id>" created by `.github/scripts/app_store_profiles.py` — never let CI create Development certificates (account limit).
- Every push to `main` runs `.github/workflows/testflight.yml` (macos-15, newest Xcode): xcodegen → archive → export → upload to TestFlight using the ASC API key in repo secrets. Build number = run number.
- On failure the workflow pushes logs to the `ci-logs` branch (`archive.errors.txt`, `export.errors.txt`) — read those to debug.
- Work in branches/PRs; only merges to `main` trigger a TestFlight build (macOS minutes cost money). Use `[skip ci]` for docs-only commits.
- Simulator can't test Screen Time; real verification happens on the owner's iPhone via TestFlight.

## 5. Identifiers
| Thing | Value |
|---|---|
| App name (store) | Unreel: Ditch the Scroll (renamed after the 4.1(c) rejection, 2026-11-23) — home-screen name "Unreel" |
| Bundle IDs | com.adi.unreel, com.adi.unreel.monitor, com.adi.unreel.shieldconfig, com.adi.unreel.shieldaction |
| App Group | group.com.adi.unreel |
| Team ID | TUVMJC4VMX |
| Products | com.adi.unreel.monthly / .yearly / .lifetime |

## 6. App Store & Meta constraints
- Never use "Insta", "Gram", the Instagram glyph or gradient in the app name/icon. Mention Instagram only descriptively, with a "not affiliated with Instagram/Meta" disclaimer.
- Inside the app (onboarding, Unreel tab), Instagram's icon may appear only as Meta's official glyph, unmodified, on a white rounded tile no bigger or more prominent than Unreel's tile beside it (the same size and corner radius as Unreel's tile, crisp), and never in place of the word "Instagram" (plain text). The system-rendered icon from the Screen Time token (a FamilyControls `Label`) is never scaled up: it was blurry next to Unreel's tile, so pictures and tiles use the glyph and the `Label` appears only at its own size (owner, 2026-11-07). Owner decision 2026-11-05; see `InstagramAppIcon.swift`.
- Unreel's own brand (2026-11-05, `Unreel/Settings/UnreelStyle.swift`): accent indigo-violet #5B3FF5 (dark mode #8E7BFF), gradient indigo #4338CA → violet #8B5CF6. Used for the Unreel tab's icon, hero card, buttons and selections; Instagram's tabs stay neutral.
- Guideline 2.5.2: remote updates may deliver **data only** (selectors, URL patterns in `filters.json`), never JavaScript or code. Always ship a bundled fallback.
- Guideline 4.2: the app must be more than a website wrapper — the native protection, onboarding and stats are the product.
- Nothing leaves the device (no analytics on browsing, credentials only inside the WebView). Privacy label "Data Not Collected" if we keep it that way.
- Keep Instagram's ads (we're not an ad blocker) — lowers conflict with Meta.

## 7. Known limits of instagram.com mobile web (accept them)
No voice/video calls, no Live, limited Stories interactions, no Notes, voice messages may not work, no Reels camera. "Post in Instagram" (iOS 26+, owner 2026-11-09) opens the real app for 15 minutes, twice a day, for such cases.
