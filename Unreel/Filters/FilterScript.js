// Filter engine body; FilterEngine wraps it in `(function (config) { … })(filters)`.
// Runs at documentStart in an isolated content world. Matches by href, data-*, role and
// structure only, never by visible text or aria-label (they are localized).

const HIDDEN = "data-unreel-hidden";

// Debug measurements (until Phase 7), only with the "Measure performance" switch on.
// `perf` is cumulative (performance report), `recent` covers the last 5 s (URL log).
const perf = {
  mutationCallbacks: 0, mutationRecords: 0, batches: 0, observerMs: 0, maxBatchMs: 0, ruleMs: {},
  frames: 0, slowFrames: 0, longFrames: 0, worstFrameMs: 0, feed: []
};
const newRecent = function () {
  return { mutations: 0, batches: 0, observerMs: 0, maxBatchMs: 0, ruleMs: {}, stalls: [] };
};
let recent = newRecent();

// Items in Instagram's scrolling lists stay in the layout (1px, invisible, zero width in a row):
// display:none on them stops infinite scroll, which waits for those items to come into view.
// With A (width 0) Instagram's feed never removes old posts: 21k nodes after 2.5 min, and returning
// from comments remounted the whole list until iOS killed Home (build 49). D (normal width, 2px,
// opacity 0) lets it remove them, but the feed jumps (builds 47, 50). E is D with every child of the
// hidden item display:none, so nothing inside it has a layout height; it still jumped (builds 51,
// 52), with no scroll API call from Instagram (build 52): most likely WebKit's own scroll anchoring,
// new in iOS 27, which Instagram's exact spacer doesn't need. F is A plus content-visibility: auto on
// every feed article: no jumps, but nodes and stalls still grow (build 52). G, the default, is E with
// scroll anchoring off. Debug switch "Collapse variant": A / D / E / F / G.
const COLLAPSE_A = [
  "height: 1px", "min-height: 0", "max-height: 1px", "flex: 0 0 0px", "width: 0", "min-width: 0", "max-width: 0",
  "margin: 0", "padding: 0", "border: 0", "overflow: hidden", "visibility: hidden", "opacity: 0", "pointer-events: none"
];
let collapseVariant = "G";
const collapseDeclarations = function () {
  let declarations = COLLAPSE_A;
  if (collapseVariant === "D" || collapseVariant === "E" || collapseVariant === "G") {
    declarations = declarations
      .filter(function (declaration) { return !/^(flex|width|min-width|max-width|visibility):/.test(declaration); })
      .map(function (declaration) { return declaration.replace("1px", "2px"); });
  }
  if (collapseVariant === "G") {
    declarations = declarations.concat(["overflow-anchor: none"]);
  }
  return declarations.map(function (declaration) { return declaration + " !important;"; }).join(" ");
};

// CSS layer: one rule per selector, so an unsupported selector only drops its own rule. Only the
// rules for the current path are in the stylesheet: WebKit re-checks every :has() selector on DOM
// changes, and e.g. feed rules can never match in DMs. Rebuilt as soon as the path changes.
const cssRules = config.css.map(function (rule) {
  return {
    selector: rule.selector,
    collapse: rule.collapse,
    declarations: rule.declarations || "display: none !important;",
    pathPattern: rule.path ? new RegExp(rule.path) : null
  };
});
// Splits a selector list at its top-level commas (not those inside :has(…), [...] or quotes).
const splitSelectorList = function (selector) {
  const parts = [];
  let depth = 0;
  let quote = null;
  let start = 0;
  for (let i = 0; i < selector.length; i++) {
    const c = selector[i];
    if (quote) {
      if (c === "\\") {
        i++;
      } else if (c === quote) {
        quote = null;
      }
    } else if (c === '"' || c === "'") {
      quote = c;
    } else if (c === "(" || c === "[") {
      depth++;
    } else if (c === ")" || c === "]") {
      depth--;
    } else if (c === "," && depth === 0) {
      parts.push(selector.slice(start, i).trim());
      start = i + 1;
    }
  }
  parts.push(selector.slice(start).trim());
  return parts;
};
const collapsedChildren = function (rule) {
  return splitSelectorList(rule.selector).map(function (part) { return part + " > *"; }).join(", ") + " { display: none !important; }";
};
// F, on Home's feed only: visible and hidden articles alike (a hidden one keeps its 1px height).
// "auto" keeps an article's last rendered size while it's skipped; 700px until it was rendered.
const SKIPPED_FEED_ARTICLES = "article { content-visibility: auto !important; contain-intrinsic-size: auto 700px !important; }";
// G: no scroll anchoring on the page or Home's feed list (marked by the feed watcher below); the
// collapsed items get it in their declarations.
const FEED_LIST = "data-unreel-feed-list";
const NO_SCROLL_ANCHORING = "html, body, [" + FEED_LIST + "] { overflow-anchor: none !important; }";

const style = document.createElement("style");
let stylePath = null;
const updateStyle = function () {
  if (stylePath === location.pathname) {
    return;
  }
  stylePath = location.pathname;
  const collapse = collapseDeclarations();
  const text = cssRules
    .filter(function (rule) { return !rule.pathPattern || rule.pathPattern.test(stylePath); })
    .flatMap(function (rule) {
      const text = rule.selector + " { " + (rule.collapse ? collapse : rule.declarations) + " }";
      return rule.collapse && (collapseVariant === "E" || collapseVariant === "G") ? [text, collapsedChildren(rule)] : [text];
    })
    .concat(collapseVariant === "F" && stylePath === "/" ? [SKIPPED_FEED_ARTICLES] : [])
    .concat(collapseVariant === "G" ? [NO_SCROLL_ANCHORING] : [])
    .concat(["[" + HIDDEN + "] { display: none !important; }"])
    .join("\n");
  if (style.textContent !== text) {
    style.textContent = text;
  }
};
updateStyle();
document.documentElement.appendChild(style);

// Observer layer: only for what CSS can't do.
const observerRules = config.observer.map(function (rule) {
  return Object.assign({}, rule, { pathPattern: rule.path ? new RegExp(rule.path) : null });
});

const fixedAncestor = function (node) {
  while (node && node !== document.body && node !== document.documentElement) {
    const position = getComputedStyle(node).position;
    if (position === "fixed" || position === "sticky") {
      return node;
    }
    node = node.parentElement;
  }
  return null;
};

// "leave": this page is a reel the route rules can't see (e.g. a /p/ URL); the app goes back.
const postToApp = function (body) {
  const handler = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.unreelFilter;
  if (handler) {
    handler.postMessage(body);
  }
};

// The app answers at page start, so a new collapse variant applies on the next load (pull-to-refresh).
window.__unreelSetCollapse = function (variant) {
  collapseVariant = variant;
  stylePath = null;
  updateStyle();
};
postToApp({ type: "getCollapse" });
// Debug tool (until Phase 7): G only works where WebKit knows the property (iOS 27 and later).
postToApp({ type: "log", text: "overflow-anchor supported: " + CSS.supports("overflow-anchor", "none") });

const leave = function (rule) {
  postToApp({ type: "leave", rule: rule.id, path: location.pathname });
};

// "ownStory": on your own profile, tells the app whether you have an active story (avatar button
// with a story ring canvas) or not (plain avatar button); the app passes it to Home's circle.
let reportedOwnStory = null;
const ownStory = function (rule) {
  const me = ownUsername();
  if (!me || location.pathname !== "/" + me + "/") {
    return;
  }
  const active = document.querySelector(rule.selector) ? true : (document.querySelector(rule.none) ? false : null);
  if (active === null || active === reportedOwnStory) {
    return;
  }
  reportedOwnStory = active;
  postToApp({ type: "ownStory", active: active });
};

// Pull-to-refresh: the app covers the page with a snapshot of the old one until the new page shows
// real content: a loaded image at least 100 px wide (post or grid media), not Instagram's grey
// skeleton or the story tray's small avatars, which load first.
let contentReadySent = false;
const reportContentReady = function () {
  if (contentReadySent) {
    return;
  }
  for (const image of document.querySelectorAll("main img")) {
    if (image.complete && image.naturalWidth > 0 && image.getBoundingClientRect().width >= 100) {
      contentReadySent = true;
      postToApp({ type: "contentReady" });
      return;
    }
  }
};

// "silence": a video inside a hidden reel stays muted and paused, also when Instagram plays it
// again; it is left alone once it no longer matches (Instagram reuses video elements).
const silence = function (video, selector) {
  video.muted = true;
  video.pause();
  video.addEventListener("play", function () {
    if (video.matches(selector)) {
      video.muted = true;
      video.pause();
    }
  });
};

// "click": while `rule.when` matches (e.g. the DM reels player is open), click the element
// (its close button), at most every 500 ms.
const lastClick = {};
const click = function (rule) {
  if (rule.when && !document.querySelector(rule.when)) {
    return;
  }
  const now = performance.now();
  if (now - (lastClick[rule.id] || -Infinity) < 500) {
    return;
  }
  const button = document.querySelector(rule.selector);
  if (button) {
    lastClick[rule.id] = now;
    button.setAttribute("data-unreel-clicked", rule.id);
    button.click();
  }
};

// "yourStory": Instagram's tray has no "Your story" item, so ours is the first circle: your avatar
// (from your profile link in Instagram's hidden bottom nav) with a "+" badge, sized like the native
// items. The "+" badge opens Instagram's own "+" menu (Post / Story). The avatar: without an active
// story it opens the story photo picker directly from the tap; with one (the circle then has the
// story ring) or while unknown, the app opens it in the Profile tab with Instagram's own avatar
// story button (Instagram's router ignores in-page navigation started by us, and a document load
// plays as a standalone page), then comes back to Home when it closes.
const YOUR_STORY = "data-unreel-your-story";
const STORY_RING = "linear-gradient(45deg, #feda75, #fa7e1e, #d62976, #962fbf, #4f5bd5)";
let ownStoryActive = null;

window.__unreelSetOwnStory = function (active) {
  ownStoryActive = active;
  for (const item of document.querySelectorAll("[" + YOUR_STORY + "]")) {
    applyStoryRing(item);
  }
};

// Asked as the page starts (Home answers), so the circle has its ring from the first draw; handed
// over only when the load finished, it came up to 0.5 s after the first draw.
postToApp({ type: "getOwnStory" });

const applyStoryRing = function (item) {
  const circle = item.firstElementChild;
  if (circle) {
    circle.style.background = ownStoryActive === true ? STORY_RING : "transparent";
  }
};

const openStoryPicker = function (rule) {
  const input = document.querySelector(rule.upload);
  if (input) {
    input.click();
  } else {
    openPlusMenu(rule);
  }
};

const openPlusMenu = function (rule) {
  const menu = document.querySelector(rule.menu);
  if (menu) {
    menu.click();
  }
};

// Called by the app in the Profile tab (Home's circle): clicks Instagram's own avatar story button
// on your profile, waiting up to 8 s for the page. "none" = plain avatar (no active story).
window.__unreelOpenOwnStory = function () {
  const rule = config.observer.find(function (candidate) { return candidate.action === "ownStory"; });
  const started = performance.now();
  return new Promise(function (resolve) {
    const attempt = function () {
      const me = ownUsername();
      if (rule && me && location.pathname === "/" + me + "/") {
        const button = document.querySelector(rule.selector);
        if (button) {
          button.click();
          resolve("opened");
          return;
        }
        if (document.querySelector(rule.none)) {
          resolve("none");
          return;
        }
      }
      if (performance.now() - started > 8000) {
        resolve("timeout");
        return;
      }
      setTimeout(attempt, 200);
    };
    attempt();
  });
};

// Called by the app on Home when your story couldn't be opened from your profile.
window.__unreelOpenPlusMenu = function () {
  const rule = config.observer.find(function (candidate) { return candidate.action === "yourStory"; });
  if (rule) {
    openPlusMenu(rule);
  }
};

const ownAvatarSource = function () {
  const me = ownUsername();
  const avatar = me ? document.querySelector("[data-unreel-nav] a[href=\"/" + me + "/\"] img") : null;
  return avatar ? (avatar.currentSrc || avatar.getAttribute("src") || "") : "";
};

const makeYourStoryItem = function (rule) {
  const background = getComputedStyle(document.body).backgroundColor;

  const item = document.createElement("div");
  item.setAttribute(YOUR_STORY, "");
  item.setAttribute("role", "button");
  item.setAttribute("aria-label", config.yourStoryLabel);
  item.style.cssText = "display:flex;flex-direction:column;align-items:center;flex:0 0 auto;width:102px;cursor:pointer;";

  const circle = document.createElement("div");
  circle.style.cssText = "position:relative;width:87px;height:87px;border-radius:50%;display:flex;align-items:center;justify-content:center;";
  const picture = document.createElement("img");
  picture.alt = "";
  picture.style.cssText = "width:81px;height:81px;box-sizing:border-box;border:3px solid " + background + ";border-radius:50%;object-fit:cover;background-color:rgba(128,128,128,0.3);";
  const source = ownAvatarSource();
  if (source) {
    picture.src = source;
  }
  circle.appendChild(picture);

  const plus = document.createElement("div");
  plus.setAttribute(YOUR_STORY + "-plus", "");
  plus.textContent = "+";
  plus.style.cssText = "position:absolute;right:2px;bottom:2px;width:26px;height:26px;border-radius:50%;background:#0095f6;color:#fff;" +
    "font:600 21px/22px -apple-system,system-ui,sans-serif;text-align:center;box-sizing:border-box;border:2px solid " + background + ";";
  circle.appendChild(plus);
  item.appendChild(circle);

  const label = document.createElement("span");
  label.textContent = config.yourStoryLabel;
  label.style.cssText = "margin-top:6px;max-width:96px;font:12px -apple-system,system-ui,sans-serif;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;";
  item.appendChild(label);

  item.addEventListener("click", function (event) {
    event.preventDefault();
    event.stopPropagation();
    if (event.target.closest("[" + YOUR_STORY + "-plus]")) {
      openPlusMenu(rule);
    } else if (ownStoryActive === false) {
      openStoryPicker(rule);
    } else {
      postToApp({ type: "openOwnStory" });
    }
  });
  applyStoryRing(item);
  return item;
};

// Keeps our item first in the tray (re-added if Instagram re-renders it) and fills in the avatar
// once Instagram has loaded it. Only the tray is searched (whole-document queries cost 46–60 ms per
// 5 s on a 13k-node feed, build 48), and only after it changed: a mutation observer on the tray
// marks it; until then, with our item in place and its avatar set, there's nothing to do.
let storyTray = null;
let storyTrayChanged = true;
const storyTrayObserver = new MutationObserver(function () {
  storyTrayChanged = true;
});
const yourStory = function (rule) {
  if (!storyTray || !storyTray.isConnected) {
    storyTrayObserver.disconnect();
    storyTray = document.querySelector(rule.tray);
    if (!storyTray) {
      return;
    }
    storyTrayObserver.observe(storyTray, { childList: true, subtree: true });
    storyTrayChanged = true;
  }
  if (!storyTrayChanged) {
    return;
  }
  storyTrayChanged = false;
  if (rule.nativeItem && storyTray.querySelector(rule.nativeItem)) {
    for (const ours of document.querySelectorAll("[" + YOUR_STORY + "]")) {
      ours.remove();
    }
    return;
  }
  const first = storyTray.querySelector(rule.selector + ":not([" + YOUR_STORY + "])");
  if (!first) {
    storyTrayChanged = true;
    return;
  }
  const list = first.parentElement;
  const current = list.firstElementChild;
  if (current && current.hasAttribute(YOUR_STORY)) {
    const picture = current.querySelector("img");
    if (picture && !picture.getAttribute("src")) {
      const source = ownAvatarSource();
      if (source) {
        picture.src = source;
      } else {
        // Instagram hasn't loaded your avatar yet: look again on the next pass.
        storyTrayChanged = true;
      }
    }
    return;
  }
  for (const stale of document.querySelectorAll("[" + YOUR_STORY + "]")) {
    stale.remove();
  }
  list.insertBefore(makeYourStoryItem(rule), list.firstChild);
};

// Instagram's sheets and menus (Share, "+", post options) are [role="dialog"]; the app hides its
// tab bar while one is open. Reported once per page and then on every change.
let reportedDialog = null;
const reportDialog = function () {
  const open = document.querySelector('[role="dialog"]') !== null;
  if (open !== reportedDialog) {
    reportedDialog = open;
    postToApp({ type: "dialog", open: open });
  }
};

// Each matched element is handled once: walking ancestors with getComputedStyle forces a style
// recalculation, and the feed mutates on every video frame.
const processed = new WeakSet();

// Videos for the "silence" rules: those added to the page (from the mutation records) and kept until
// one of the rules matches or they leave the page (a reel's link can render after its video). The
// whole document isn't searched again (a querySelectorAll per pass cost up to 32 ms per 5 s on a
// 13k-node feed, build 48).
const videoCandidates = new Set();
const addVideoCandidates = function (node) {
  if (node.nodeType !== 1) {
    return;
  }
  if (node.tagName === "VIDEO") {
    videoCandidates.add(node);
  } else if (node.firstElementChild) {
    for (const video of node.getElementsByTagName("video")) {
      videoCandidates.add(video);
    }
  }
};
addVideoCandidates(document.documentElement);

const silenceCandidates = function (rule) {
  for (const video of videoCandidates) {
    if (!video.isConnected || processed.has(video)) {
      videoCandidates.delete(video);
    } else if (video.matches(rule.selector)) {
      processed.add(video);
      videoCandidates.delete(video);
      silence(video, rule.selector);
    }
  }
};

const applyObserverRules = function () {
  const batchStart = config.measure ? performance.now() : 0;
  reportContentReady();
  reportDialog();
  for (const rule of observerRules) {
    const ruleStart = config.measure ? performance.now() : 0;
    applyObserverRule(rule);
    if (config.measure) {
      const ruleMs = performance.now() - ruleStart;
      perf.ruleMs[rule.id] = (perf.ruleMs[rule.id] || 0) + ruleMs;
      recent.ruleMs[rule.id] = (recent.ruleMs[rule.id] || 0) + ruleMs;
    }
  }
  if (config.measure) {
    const batchMs = performance.now() - batchStart;
    perf.batches += 1;
    perf.observerMs += batchMs;
    perf.maxBatchMs = Math.max(perf.maxBatchMs, batchMs);
    recent.batches += 1;
    recent.observerMs += batchMs;
    recent.maxBatchMs = Math.max(recent.maxBatchMs, batchMs);
    const articles = document.getElementsByTagName("article").length;
    const last = perf.feed[perf.feed.length - 1];
    if (!last || last[1] !== articles) {
      perf.feed.push([Math.round(performance.now()), articles]);
    }
  }
};

const applyObserverRule = function (rule) {
  if (rule.pathPattern && !rule.pathPattern.test(location.pathname)) {
    return;
  }
  if (rule.action === "leave") {
    if (document.querySelector(rule.selector)) {
      leave(rule);
    }
    return;
  }
  if (rule.action === "click") {
    click(rule);
    return;
  }
  if (rule.action === "yourStory") {
    yourStory(rule);
    return;
  }
  if (rule.action === "ownStory") {
    ownStory(rule);
    return;
  }
  if (rule.action === "silence") {
    silenceCandidates(rule);
    return;
  }
  for (const match of document.querySelectorAll(rule.selector)) {
    if (processed.has(match)) {
      continue;
    }
    processed.add(match);
    if (match.closest("[" + HIDDEN + "]")) {
      continue;
    }
    const target = fixedAncestor(match);
    if (target) {
      target.setAttribute(HIDDEN, rule.id);
    }
  }
};

// At most one observer pass every 125 ms (hiding itself is instant, by CSS), and none while this
// tab's web view is hidden; one pass when it becomes visible again.
const OBSERVER_INTERVAL = 125;
let scheduled = false;
let lastRun = -Infinity;
const runObserver = function () {
  scheduled = false;
  lastRun = performance.now();
  applyObserverRules();
};
const schedule = function () {
  if (scheduled || document.visibilityState === "hidden") {
    return;
  }
  scheduled = true;
  const wait = Math.max(0, OBSERVER_INTERVAL - (performance.now() - lastRun));
  setTimeout(function () {
    requestAnimationFrame(runObserver);
  }, wait);
};
document.addEventListener("visibilitychange", schedule);
new MutationObserver(function (records) {
  updateStyle();
  checkReturnToFeed();
  for (const record of records) {
    for (const node of record.addedNodes) {
      addVideoCandidates(node);
      watchFeedArticles(node);
    }
  }
  if (config.measure) {
    perf.mutationCallbacks += 1;
    perf.mutationRecords += records.length;
    recent.mutations += records.length;
  }
  schedule();
}).observe(document.documentElement, { childList: true, subtree: true });
schedule();

// Frame times while the page is on screen (hidden tabs get no animation frames). A gap over
// 50 ms between frames is a main-thread stall; each is kept with its time and path.
if (config.measure) {
  let lastFrame = 0;
  // Frames stop while the page is hidden or the app is in the background: start over then, and
  // never count a gap over 5 s (a suspension, not a stall).
  document.addEventListener("visibilitychange", function () {
    lastFrame = 0;
  });
  const tick = function (now) {
    if (lastFrame && document.visibilityState === "visible" && now - lastFrame <= 5000) {
      const frameMs = now - lastFrame;
      perf.frames += 1;
      if (frameMs > 34) perf.slowFrames += 1;
      if (frameMs > 100) perf.longFrames += 1;
      perf.worstFrameMs = Math.max(perf.worstFrameMs, frameMs);
      if (frameMs > 50 && recent.stalls.length < 20) {
        recent.stalls.push(Math.round(frameMs) + "ms@" + (Math.round(now / 100) / 10) + "s " + location.pathname);
      }
    }
    lastFrame = now;
    requestAnimationFrame(tick);
  };
  requestAnimationFrame(tick);

  // Every 5 s, a summary line in this tab's URL log (only when something happened).
  let lastNav = { batches: 0, ms: 0 };
  setInterval(function () {
    const nav = window.__unreelNavPerfData || { batches: 0, ms: 0 };
    const navBatches = nav.batches - lastNav.batches;
    const navMs = nav.ms - lastNav.ms;
    lastNav = { batches: nav.batches, ms: nav.ms };
    if (!recent.batches && !recent.stalls.length && !navBatches) {
      return;
    }
    const round = function (value) { return Math.round(value * 10) / 10; };
    const topRules = Object.keys(recent.ruleMs)
      .sort(function (a, b) { return recent.ruleMs[b] - recent.ruleMs[a]; })
      .slice(0, 3)
      .map(function (id) { return id + " " + round(recent.ruleMs[id]); });
    postToApp({ type: "perf", text:
      location.pathname + " | observer " + recent.batches + " runs (" + round(recent.batches / 5) + "/s), " +
      round(recent.observerMs) + " ms, max " + round(recent.maxBatchMs) + " ms | top " + (topRules.join(", ") || "-") +
      " | nav " + navBatches + " runs, " + round(navMs) + " ms | mutations " + recent.mutations +
      " | stalls " + recent.stalls.length + (recent.stalls.length ? ": " + recent.stalls.join(", ") : "")
    });
    recent = newRecent();
  }, 5000);
}

// Debug tool (until Phase 7): page size for the URL log (memory). "Filtered" videos are inside an
// element our filters hide or collapse (content rules, CSS rules for this path, observer-hidden).
window.__unreelPageCounts = function () {
  const selectors = config.contentRuleSelectors.map(function (rule) { return rule.selector; })
    .concat(config.css.filter(function (rule) {
      return (rule.collapse || !rule.declarations) && (!rule.path || new RegExp(rule.path).test(location.pathname));
    }).map(function (rule) { return rule.selector; }))
    .concat(["[" + HIDDEN + "]"]);
  const start = performance.now();
  // Everything inside (or being) a filtered element, collected once per call.
  const inFiltered = new Set();
  for (const selector of selectors) {
    let roots = [];
    try {
      roots = document.querySelectorAll(selector);
    } catch (error) {}
    for (const root of roots) {
      inFiltered.add(root);
      for (const element of root.querySelectorAll("video, img, article")) {
        inFiltered.add(element);
      }
    }
  }
  const filtered = function (element) { return inFiltered.has(element); };
  const videos = Array.from(document.querySelectorAll("video"));
  const loaded = function (video) { return video.readyState > 0; };
  const filteredVideos = videos.filter(filtered);
  const articles = Array.from(document.querySelectorAll("article"));
  const images = Array.from(document.querySelectorAll("img"));
  const decoded = function (image) { return image.complete && image.naturalWidth > 0 && !releasedImages.has(image); };
  const megapixels = function (list) {
    const pixels = list.filter(decoded).reduce(function (sum, image) { return sum + image.naturalWidth * image.naturalHeight; }, 0);
    return Math.round(pixels / 1e5) / 10;
  };
  const filteredImages = images.filter(filtered);
  const median = function (values) {
    const sorted = values.slice().sort(function (a, b) { return a - b; });
    return sorted.length ? Math.round(sorted[Math.floor(sorted.length / 2)]) : 0;
  };
  const lateCollapses = feedStats.lateCollapses;
  return "collapse " + collapseVariant + " | seen posts " + seenPosts.size +
    " | late collapse " + lateCollapses.length +
    (lateCollapses.length ? " (median " + median(lateCollapses) + " ms)" : "") +
    ", hidden articles " + feedStats.hiddenFirstChild.length + " (first child median " + median(feedStats.hiddenFirstChild) + "px)" +
    ", list changes " + feedStats.listChanges + ", content shifts " + feedStats.contentShifts + ", scroll jumps " + feedStats.scrollJumps +
    " | released " + imageMemory.released + ", restored " + imageMemory.restored +
    ", restored by instagram " + imageMemory.restoredByInstagram + ", lost " + imageMemory.lost +
    ", marker lost " + imageMemory.markerLost + ", box changed " + imageMemory.boxChanged +
    ", pass max " + Math.round(imageMemory.maxPassMs) + " ms" +
    " | nodes " + document.getElementsByTagName("*").length +
    " | articles " + articles.length + " (in filtered " + articles.filter(filtered).length + ")" +
    " | img " + images.length + ", decoded " + images.filter(decoded).length + ", " + megapixels(images) + " MP" +
    " (in filtered " + filteredImages.length + ", decoded " + filteredImages.filter(decoded).length + ", " + megapixels(filteredImages) + " MP)" +
    " | videos " + videos.length + " (media loaded " + videos.filter(loaded).length + ")" +
    " | in filtered " + filteredVideos.length + " (media loaded " + filteredVideos.filter(loaded).length + ")" +
    " | " + Math.round(performance.now() - start) + " ms";
};

// Debug tool (until Phase 7): what Instagram's feed windowing does with collapse D, which jumped in
// build 47 (black screens, repeated posts). Measured on Home only, nothing changed:
// - every article's height when first laid out and later ("late collapse": first laid out at full
//   height and collapsed later, with the delay),
// - every change of the article list (Instagram removing or adding articles): the measured heights
//   of the articles removed/added at the top and bottom of the list, the list's padding and its
//   other children (whichever is the spacer), the spacer error (padding change minus those
//   heights; the bottom padding also holds Instagram's estimate for posts never shown, so only the
//   top is exact), and how far the first visible article moved on screen beyond what scrolling
//   explains ("content shift"),
// - each hidden (collapsed) article's first child and list item heights, once,
// - scroll jumps: scrollY changing by more than half a screen between two scroll events (one
//   frame) with no finger on the screen, with the page height before and after (a page that got
//   shorter than the scroll position clamps it).
// Detail lines are capped per page so the URL log keeps the rest.
const feedStats = { lateCollapses: [], hiddenFirstChild: [], listChanges: 0, contentShifts: 0, scrollJumps: 0 };
const watchFeedArticles = (function () {
  const COLLAPSED = 3;
  const SHIFT = 50;
  const lineBudget = { list: 15, shift: 30, jump: 30, hidden: 10 };
  const logLine = function (kind, text) {
    if (lineBudget[kind] > 0) {
      lineBudget[kind] -= 1;
      postToApp({ type: "log", text: text });
    }
  };
  const onFeed = function () {
    return location.pathname === "/";
  };
  const postId = function (article) {
    if (!article) {
      return "-";
    }
    for (const link of article.querySelectorAll('a[href*="/p/"], a[href*="/reel/"]')) {
      const match = /^\/(?:[^/]+\/)?(?:p|reel)\/([^/]+)\//.exec(link.getAttribute("href") || "");
      if (match) {
        return match[1];
      }
    }
    return "?";
  };
  const px = function (value) {
    return Math.round(value) + "px";
  };

  // The first visible (not collapsed) article and where it was on screen at the last check.
  let anchor = null;
  let anchorTop = 0;
  let anchorScrollY = 0;
  const pickAnchor = function () {
    anchor = null;
    for (const article of document.getElementsByTagName("article")) {
      const rect = article.getBoundingClientRect();
      if (rect.bottom > 0 && rect.height > COLLAPSED) {
        anchor = article;
        anchorTop = rect.top;
        anchorScrollY = window.scrollY;
        return;
      }
    }
  };
  const anchorShift = function () {
    if (!anchor || !anchor.isConnected) {
      return 0;
    }
    return anchor.getBoundingClientRect().top - (anchorTop - (window.scrollY - anchorScrollY));
  };
  const checkShift = function (cause) {
    const shift = anchorShift();
    if (Math.abs(shift) > SHIFT) {
      feedStats.contentShifts += 1;
      logLine("shift", "content shift " + px(shift) + " " + cause + " at y " + px(window.scrollY) + ", first visible " + postId(anchor));
    }
    pickAnchor();
    return shift;
  };

  const heights = new WeakMap();
  const resizeObserver = new ResizeObserver(function (entries) {
    const now = performance.now();
    for (const entry of entries) {
      const article = entry.target;
      if (!article.isConnected) {
        resizeObserver.unobserve(article);
        continue;
      }
      const height = entry.contentRect.height;
      let state = heights.get(article);
      if (!state) {
        state = { first: height, firstAt: now, height: height };
        heights.set(article, state);
      } else {
        if (height <= COLLAPSED && state.height > COLLAPSED && state.first > COLLAPSED && !state.lateCollapse) {
          state.lateCollapse = true;
          feedStats.lateCollapses.push(now - state.firstAt);
        }
        state.height = height;
      }
      if (height <= COLLAPSED && !state.innerMeasured && onFeed()) {
        state.innerMeasured = true;
        measureHidden(article, height);
      }
    }
    if (onFeed()) {
      checkShift("after a resize");
    }
  });
  // A hidden article's first child and Instagram's list item holding it (the list's child that
  // contains it, unless that's the article itself).
  const measureHidden = function (article, height) {
    const child = article.firstElementChild;
    const childHeight = child ? child.getBoundingClientRect().height : 0;
    feedStats.hiddenFirstChild.push(childHeight);
    let item = article;
    while (list && item.parentElement && item.parentElement !== list) {
      item = item.parentElement;
    }
    const itemText = !list || item.parentElement !== list ? "not in the list" :
      (item === article ? "the article itself" : px(item.getBoundingClientRect().height));
    logLine("hidden", "hidden article " + postId(article) + ": " + px(height) + ", first child " + px(childHeight) + ", list item " + itemText);
  };
  const measuredHeight = function (node) {
    const articles = node.tagName === "ARTICLE" ? [node] : Array.from(node.getElementsByTagName("article"));
    return articles.reduce(function (sum, article) {
      const state = heights.get(article);
      return sum + (state ? state.height : 0);
    }, 0);
  };

  // The element holding the articles (in the captures they're its direct children).
  let list = null;
  let listMetrics = null;
  const metrics = function () {
    const style = getComputedStyle(list);
    let others = 0;
    let otherCount = 0;
    for (const child of list.children) {
      if (child.tagName !== "ARTICLE" && child.getElementsByTagName("article").length === 0) {
        others += child.getBoundingClientRect().height;
        otherCount += 1;
      }
    }
    return { top: parseFloat(style.paddingTop) || 0, bottom: parseFloat(style.paddingBottom) || 0, others: others, otherCount: otherCount };
  };
  const listChanged = function (records) {
    if (!onFeed() || !list) {
      return;
    }
    const shift = anchorShift();
    // Instagram adds and removes at the ends of the list: a record with no previous sibling is at
    // the top, one with no next sibling at the bottom (the first visible article mislabelled items
    // at the edge in build 50).
    const removed = { top: 0, topHeight: 0, bottom: 0, bottomHeight: 0, middle: 0, middleHeight: 0 };
    const added = { top: 0, topHeight: 0, bottom: 0, bottomHeight: 0, middle: 0, middleHeight: 0 };
    const sideOf = function (record) {
      return !record.previousSibling ? "top" : (!record.nextSibling ? "bottom" : "middle");
    };
    const attributes = [];
    for (const record of records) {
      if (record.type === "attributes") {
        attributes.push(record.attributeName + " " + JSON.stringify((record.oldValue || "").slice(0, 80)) + " → " +
          JSON.stringify((list.getAttribute(record.attributeName) || "").slice(0, 80)));
        continue;
      }
      const side = sideOf(record);
      for (const node of record.removedNodes) {
        if (node.nodeType !== 1) {
          continue;
        }
        removed[side] += 1;
        removed[side + "Height"] += measuredHeight(node);
      }
      for (const node of record.addedNodes) {
        if (node.nodeType !== 1) {
          continue;
        }
        added[side] += 1;
        added[side + "Height"] += node.getBoundingClientRect().height;
      }
    }
    const before = listMetrics;
    listMetrics = metrics();
    feedStats.listChanges += 1;
    const topError = (listMetrics.top - before.top) - (removed.topHeight - added.topHeight);
    const bottomError = (listMetrics.bottom - before.bottom) - (removed.bottomHeight - added.bottomHeight);
    const counts = function (change) {
      return change.top + " at top (" + px(change.topHeight) + "), " + change.bottom + " at bottom (" + px(change.bottomHeight) + ")" +
        (change.middle ? ", " + change.middle + " in the middle (" + px(change.middleHeight) + ")" : "");
    };
    if (Math.abs(shift) > SHIFT) {
      feedStats.contentShifts += 1;
    }
    logLine(Math.abs(shift) > SHIFT ? "shift" : "list",
      "feed list: removed " + counts(removed) + ", added " + counts(added) +
      " | spacer error top " + px(topError) + ", bottom " + px(bottomError) +
      " | padding-top " + px(before.top) + " → " + px(listMetrics.top) + ", padding-bottom " + px(before.bottom) + " → " + px(listMetrics.bottom) +
      ", other children " + before.otherCount + " (" + px(before.others) + ") → " + listMetrics.otherCount + " (" + px(listMetrics.others) + ")" +
      (attributes.length ? " | " + attributes.join("; ") : "") +
      " | content shift " + px(shift) + " at y " + px(window.scrollY) + ", first visible " + postId(anchor));
    pickAnchor();
  };
  const listObserver = new MutationObserver(listChanged);
  const watchList = function (article) {
    const parent = article.parentElement;
    if (!parent || parent === list) {
      return;
    }
    listObserver.disconnect();
    list = parent;
    // For G's stylesheet rule (NO_SCROLL_ANCHORING).
    list.setAttribute(FEED_LIST, "");
    listObserver.observe(list, { childList: true, attributes: true, attributeOldValue: true, attributeFilter: ["style", "class"] });
    listMetrics = metrics();
    logLine("list", "feed list found: " + list.children.length + " children, " + list.getElementsByTagName("article").length + " articles" +
      ", padding-top " + px(listMetrics.top) + ", padding-bottom " + px(listMetrics.bottom) + ", other children " + listMetrics.otherCount + " (" + px(listMetrics.others) + ")");
  };

  // Scroll jumps: no finger on the screen and more than half a screen in one scroll event.
  let touching = false;
  let lastScrollY = window.scrollY;
  let lastAbove = 0;
  let lastFirst = null;
  let lastPageHeight = 0;
  const articlesAbove = function () {
    let count = 0;
    for (const article of document.getElementsByTagName("article")) {
      if (article.getBoundingClientRect().bottom > 0) {
        break;
      }
      count += 1;
    }
    return count;
  };
  window.addEventListener("touchstart", function () { touching = true; }, { passive: true, capture: true });
  window.addEventListener("touchend", function () { touching = false; }, { passive: true, capture: true });
  window.addEventListener("touchcancel", function () { touching = false; }, { passive: true, capture: true });
  // Scroll API calls from Instagram's code, reported by WebTab's scroll probe in the page's world (at
  // most 30 per page), so every jump can be matched with its caller; a jump without one is WebKit.
  document.addEventListener("unreel-scroll-call", function (event) {
    postToApp({ type: "log", text: "scroll call " + event.detail });
  });
  window.addEventListener("scroll", function () {
    if (!onFeed()) {
      return;
    }
    const y = window.scrollY;
    const above = articlesAbove();
    const pageHeight = document.documentElement.scrollHeight;
    checkShift("while scrolling");
    if (!touching && Math.abs(y - lastScrollY) > window.innerHeight / 2) {
      feedStats.scrollJumps += 1;
      const maxY = pageHeight - window.innerHeight;
      logLine("jump", "scroll jump " + px(y - lastScrollY) + " at y " + px(lastScrollY) + ", articles above " + lastAbove + " → " + above +
        ", first visible " + postId(lastFirst) + " → " + postId(anchor) +
        ", page height " + px(lastPageHeight) + " → " + px(pageHeight) + (y >= maxY - 1 ? " (at the end: clamped)" : ""));
    }
    lastPageHeight = pageHeight;
    lastScrollY = y;
    lastAbove = above;
    lastFirst = anchor;
  }, { passive: true });

  // Called with every node added to the page.
  return function (node) {
    if (node.nodeType !== 1) {
      return;
    }
    const articles = node.tagName === "ARTICLE" ? [node] : (node.firstElementChild ? node.getElementsByTagName("article") : []);
    for (const article of articles) {
      resizeObserver.observe(article);
      if (onFeed()) {
        watchList(article);
      }
    }
  };
})();

watchFeedArticles(document.documentElement);

// Debug tool (until Phase 7): a "page" line 1 s after returning to the feed from another in-page
// route (comments, a profile, a post), when Instagram remounts the feed.
let feedPathname = location.pathname;
const checkReturnToFeed = function () {
  const pathname = location.pathname;
  if (pathname === feedPathname) {
    return;
  }
  const from = feedPathname;
  feedPathname = pathname;
  if (pathname === "/") {
    setTimeout(function () {
      postToApp({ type: "log", text: "page 1 s after returning from " + from + ": " + window.__unreelPageCounts() });
    }, 1000);
  }
};

// Home's feed never removes old posts (collapse A and F), so their decoded images would pile up
// until iOS kills the page (build 46: 220 MP decoded). Images in articles more than 3 screen heights
// above the viewport are released (src/srcset kept in `releasedImages`, a 1x1 placeholder shown) and restored
// once they're within 2 screen heights again. Nothing below the viewport is released: Instagram
// renders articles well below it, and build 48 released those before they were ever seen.
// Restore checks every released image on every pass by the position of the article holding it now,
// so it doesn't depend on our marker attribute or the article it was released in (build 48 restored
// none: 435 releases with only 246 images on the page, so Instagram replaced or re-rendered released
// images). The article's box, not the image's: with F the article's contents are skipped while off
// screen, and asking for a box inside them makes WebKit lay them out.
// The image's rendered size is locked inline while released (the captures strip styles, so how
// Instagram sizes the media box isn't known) and unlocked once the real image has loaded again.
// The placeholder's own load event is kept from Instagram's code, which only expects its images.
// Videos are left alone (their media isn't loaded). Only with collapse A and F: with D and E,
// Instagram removes old posts itself.
const RELEASED_SRC = "data-unreel-src";
const PLACEHOLDER = "data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7";
const releasedImages = new Map();
// Debug counters (until Phase 7): restored by us / by Instagram (it set its own src meanwhile),
// lost (removed from the page while released), marker lost (our attribute removed while released),
// articles whose height differed at restore (should stay 0), and the slowest pass.
const imageMemory = { released: 0, restored: 0, restoredByInstagram: 0, lost: 0, markerLost: 0, boxChanged: 0, maxPassMs: 0 };
(function () {
  const heightAtRelease = new WeakMap();
  // Original style of a restored image still loading (its size lock is removed once it has loaded).
  const pendingStyle = new WeakMap();

  window.addEventListener("load", function (event) {
    const target = event.target;
    if (target && target.tagName === "IMG" && target.getAttribute("src") === PLACEHOLDER) {
      event.stopImmediatePropagation();
    }
  }, true);

  const release = function (article) {
    for (const image of article.getElementsByTagName("img")) {
      const src = image.getAttribute("src");
      if (releasedImages.has(image) || !src || src === PLACEHOLDER) {
        continue;
      }
      const rect = image.getBoundingClientRect();
      const style = pendingStyle.has(image) ? pendingStyle.get(image) : image.getAttribute("style");
      pendingStyle.delete(image);
      releasedImages.set(image, { src: src, srcset: image.getAttribute("srcset"), style: style, article: article });
      if (!heightAtRelease.has(article)) {
        heightAtRelease.set(article, article.getBoundingClientRect().height);
      }
      image.setAttribute(RELEASED_SRC, "");
      image.style.setProperty("width", rect.width + "px", "important");
      image.style.setProperty("height", rect.height + "px", "important");
      image.removeAttribute("srcset");
      image.setAttribute("src", PLACEHOLDER);
      imageMemory.released += 1;
    }
  };

  const unlock = function (image, style) {
    if (style) {
      image.setAttribute("style", style);
    } else {
      image.removeAttribute("style");
    }
  };

  // The size lock goes once the image shown now has loaded (at once if it already has).
  const unlockAfterLoad = function (image, style) {
    if (image.complete) {
      unlock(image, style);
      return;
    }
    pendingStyle.set(image, style);
    const done = function () {
      // Released again before it loaded: the lock stays (release kept the original style).
      if (pendingStyle.get(image) === style && !releasedImages.has(image)) {
        pendingStyle.delete(image);
        unlock(image, style);
      }
    };
    image.addEventListener("load", done, { once: true });
    image.addEventListener("error", done, { once: true });
  };

  const finish = function (image, saved) {
    releasedImages.delete(image);
    image.removeAttribute(RELEASED_SRC);
    const height = heightAtRelease.get(saved.article);
    if (height !== undefined) {
      heightAtRelease.delete(saved.article);
      if (Math.abs(saved.article.getBoundingClientRect().height - height) > 1) {
        imageMemory.boxChanged += 1;
      }
    }
  };

  const restore = function (image, saved) {
    finish(image, saved);
    imageMemory.restored += 1;
    if (saved.srcset) {
      image.setAttribute("srcset", saved.srcset);
    }
    image.setAttribute("src", saved.src);
    unlockAfterLoad(image, saved.style);
  };

  const pass = function () {
    if ((collapseVariant !== "A" && collapseVariant !== "F") || location.pathname !== "/" || document.visibilityState !== "visible") {
      return;
    }
    const start = performance.now();
    const screen = window.innerHeight;
    for (const [image, saved] of releasedImages) {
      if (!image.isConnected) {
        releasedImages.delete(image);
        imageMemory.lost += 1;
        continue;
      }
      if (!saved.markerLost && !image.hasAttribute(RELEASED_SRC)) {
        saved.markerLost = true;
        imageMemory.markerLost += 1;
      }
      if (image.getAttribute("src") !== PLACEHOLDER) {
        finish(image, saved);
        imageMemory.restoredByInstagram += 1;
        unlockAfterLoad(image, saved.style);
        continue;
      }
      const rect = (image.closest("article") || image).getBoundingClientRect();
      if (rect.bottom > -2 * screen && rect.top < 3 * screen) {
        restore(image, saved);
      }
    }
    // Articles are in feed order: stop at the first one that isn't far above the viewport.
    for (const article of document.getElementsByTagName("article")) {
      if (article.getBoundingClientRect().bottom >= -3 * screen) {
        break;
      }
      release(article);
    }
    imageMemory.maxPassMs = Math.max(imageMemory.maxPassMs, performance.now() - start);
  };

  // While scrolling at most every 200 ms, otherwise once a second (new posts load without scrolling).
  let scheduled = false;
  window.addEventListener("scroll", function () {
    if (scheduled) {
      return;
    }
    scheduled = true;
    setTimeout(function () {
      scheduled = false;
      pass();
    }, 200);
  }, { passive: true });
  setInterval(pass, 1000);
})();

// Debug tool (until Phase 7): the collapse experiment must keep infinite scroll working. Logged
// once per stall when Home's feed gets no new article for 10 s of continuous scrolling.
// "seen posts" counts distinct post ids ever linked from an article on this page (reels included),
// so it keeps growing while Instagram removes old articles.
const seenPosts = new Set();
(function () {
  const seenArticles = new WeakSet();
  let lastNewArticle = performance.now();
  let lastScroll = -Infinity;
  let scrollingSince = 0;
  let stallLogged = false;
  window.addEventListener("scroll", function () {
    const now = performance.now();
    if (now - lastScroll > 1000) {
      scrollingSince = now;
    }
    lastScroll = now;
  }, { passive: true });
  setInterval(function () {
    if (location.pathname !== "/" || document.visibilityState !== "visible") {
      return;
    }
    const now = performance.now();
    for (const link of document.querySelectorAll('article a[href*="/p/"], article a[href*="/reel/"]')) {
      const match = /^\/(?:[^/]+\/)?(?:p|reel)\/([^/]+)\//.exec(link.getAttribute("href") || "");
      if (match) {
        seenPosts.add(match[1]);
      }
    }
    for (const article of document.querySelectorAll("article")) {
      if (!seenArticles.has(article)) {
        seenArticles.add(article);
        lastNewArticle = now;
        stallLogged = false;
      }
    }
    if (!stallLogged && now - lastScroll < 1000 && now - scrollingSince > 10000 && now - lastNewArticle > 10000) {
      stallLogged = true;
      postToApp({ type: "log", text: "feed stalled (no new articles 10 s while scrolling)" });
    }
  }, 1000);
})();

window.__unreelPerfReport = function () {
  if (!config.measure) {
    return "Measure performance is off.";
  }
  const round = function (value) { return Math.round(value * 10) / 10; };
  const rules = Object.keys(perf.ruleMs).map(function (id) { return id + " " + round(perf.ruleMs[id]) + " ms"; });
  return [
    "page " + location.pathname + ", " + Math.round(performance.now() / 1000) + " s since load",
    "frames " + perf.frames + ", slow (>34 ms) " + perf.slowFrames + ", long (>100 ms) " + perf.longFrames + ", worst " + round(perf.worstFrameMs) + " ms",
    "mutation callbacks " + perf.mutationCallbacks + ", records " + perf.mutationRecords,
    "filter observer: " + perf.batches + " batches, " + round(perf.observerMs) + " ms total, max batch " + round(perf.maxBatchMs) + " ms",
    "per rule: " + (rules.join(", ") || "-"),
    "articles over time (ms since load, count): " + perf.feed.map(function (p) { return p[0] + ":" + p[1]; }).join(" ")
  ].join("\n");
};

// Debug tool (until Phase 7): how many elements each rule matches on this page.
window.__unreelFilterReport = function () {
  const count = function (selector) {
    try {
      return String(document.querySelectorAll(selector).length);
    } catch (error) {
      return "invalid";
    }
  };
  const lines = [location.pathname];
  for (const rule of config.contentRuleSelectors.concat(config.css)) {
    lines.push(rule.id + ": " + count(rule.selector));
  }
  for (const rule of config.observer) {
    const selector = rule.action === "hideFixedAncestor" ? "[" + HIDDEN + "=\"" + rule.id + "\"]" : rule.selector;
    lines.push(rule.id + ": " + count(selector));
  }
  return lines.join("\n");
};

// Debug tool (until Phase 7): structure-only copy of the page for test fixtures.
// Keeps tags, role, href, data-*, svg shapes (d, points) and input type/accept/multiple/capture;
// text becomes "x"; no scripts, images or other attributes; usernames in links become "user"
// (your own: "me"). Fixed/sticky elements get their
// box (top,height) and containing-block makers are flagged, to debug misplaced fixed headers.
const knownFirstSegments = new Set([
  "", "p", "reel", "reels", "explore", "direct", "stories", "accounts", "tv", "about",
  "legal", "developer", "web", "emails", "challenge", "session", "privacy", "help", "api",
  "notifications", "create"
]);
const knownStorySegments = new Set(["highlights", "create", "archive"]);

// Your own username (the profile link in Instagram's hidden bottom nav) becomes "me", others "user".
const ownUsername = function () {
  for (const link of document.querySelectorAll("[data-unreel-nav] a[href]")) {
    const path = new URL(link.getAttribute("href"), location.href).pathname;
    if (/^\/[A-Za-z0-9._]+\/$/.test(path) && path !== "/explore/" && path !== "/reels/") {
      return path.slice(1, -1);
    }
  }
  return null;
};
const voidTags = new Set(["area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr"]);
const skippedTags = new Set(["script", "style", "noscript", "link", "meta", "template"]);

const sanitizeHref = function (href, me) {
  let url;
  try {
    url = new URL(href, location.href);
  } catch (error) {
    return "#";
  }
  if (url.protocol !== "http:" && url.protocol !== "https:") {
    return url.protocol + "//";
  }
  if (url.origin !== location.origin) {
    return url.origin + "/";
  }
  const parts = url.pathname.split("/");
  if (parts[1] && !knownFirstSegments.has(parts[1])) {
    parts[1] = parts[1] === me ? "me" : "user";
  }
  if (parts[1] === "stories" && parts[2] && !knownStorySegments.has(parts[2])) {
    parts[2] = parts[2] === me ? "me" : "user";
  }
  const isAbsolute = /^[a-z][a-z0-9+.-]*:/i.test(href);
  return (isAbsolute ? url.origin : "") + parts.join("/");
};

const escapeAttribute = function (value) {
  return value.replace(/&/g, "&amp;").replace(/"/g, "&quot;").replace(/</g, "&lt;");
};

window.__unreelCapture = function () {
  const me = ownUsername();
  const out = [];
  const walk = function (node) {
    if (node.nodeType === Node.TEXT_NODE) {
      if (node.textContent.trim()) {
        out.push("x");
      }
      return;
    }
    if (node.nodeType !== Node.ELEMENT_NODE) {
      return;
    }
    const tag = node.tagName.toLowerCase();
    if (skippedTags.has(tag)) {
      return;
    }
    let attributes = "";
    for (const attribute of node.attributes) {
      if (attribute.name === "href") {
        attributes += " href=\"" + escapeAttribute(sanitizeHref(attribute.value, me)) + "\"";
      } else if (attribute.name === "role" || attribute.name.startsWith("data-") || attribute.name === "d" || attribute.name === "points"
        || (tag === "input" && ["type", "accept", "multiple", "capture"].includes(attribute.name))) {
        attributes += " " + attribute.name + "=\"" + escapeAttribute(attribute.value) + "\"";
      }
    }
    const computed = getComputedStyle(node);
    const position = computed.position;
    if (position === "fixed" || position === "sticky") {
      const rect = node.getBoundingClientRect();
      attributes += " data-unreel-position=\"" + position + "\"";
      attributes += " data-unreel-rect=\"" + Math.round(rect.top) + "," + Math.round(rect.height) + "\"";
    }
    // Anything that makes an element the containing block of its fixed descendants.
    const containing = [];
    if (computed.transform !== "none") containing.push("transform");
    if (computed.filter !== "none") containing.push("filter");
    if (computed.perspective !== "none") containing.push("perspective");
    if (computed.contain && computed.contain !== "none") containing.push("contain:" + computed.contain);
    if (/transform|filter|perspective/.test(computed.willChange)) containing.push("will-change:" + computed.willChange);
    if (containing.length) {
      attributes += " data-unreel-containing=\"" + containing.join(" ") + "\"";
    }
    out.push("<" + tag + attributes + ">");
    if (voidTags.has(tag)) {
      return;
    }
    for (const child of node.childNodes) {
      walk(child);
    }
    out.push("</" + tag + ">");
  };
  walk(document.documentElement);
  return "<!doctype html>\n<!-- " + sanitizeHref(location.pathname, me) + " -->\n" + out.join("");
};
