// Filter engine body; FilterEngine wraps it in `(function (config) { … })(filters)`.
// Runs at documentStart in an isolated content world. Matches by href, data-*, role and
// structure only, never by visible text or aria-label (they are localized).

// Nothing of ours on Instagram's login pages or on any other site (owner, 2026-11-14: our code on
// /auth_platform/recaptcha/ made Instagram's reCAPTCHA fail and the login looped): no <style>, no
// data-unreel-* marks, no observer. The app loads the next page fresh when one of them is left in-page.
if (!/(^|\.)instagram\.com$/.test(location.hostname) || new RegExp(config.authPathPattern).test(location.pathname)) {
  return;
}

const HIDDEN = "data-unreel-hidden";

// Debug measurements (until Phase 7), only with the "Measure performance" switch on.
// `perf` is cumulative (performance report), `recent` covers the last 5 s (URL log).
const perf = {
  mutationCallbacks: 0, mutationRecords: 0, batches: 0, observerMs: 0, maxBatchMs: 0, ruleMs: {},
  frames: 0, slowFrames: 0, longFrames: 0, worstFrameMs: 0, feed: [], costMs: {}
};
const newRecent = function () {
  return { mutations: 0, batches: 0, observerMs: 0, maxBatchMs: 0, ruleMs: {}, stalls: [], costMs: {} };
};
let recent = newRecent();
// Our own main-thread time outside the observer pass (the feed's measuring code, Hidden today's
// loops), by name; measured only with the switch on.
const addCost = function (name, start) {
  const ms = performance.now() - start;
  perf.costMs[name] = (perf.costMs[name] || 0) + ms;
  recent.costMs[name] = (recent.costMs[name] || 0) + ms;
};

// Items in Instagram's scrolling lists stay in the layout (2px, invisible) with every child
// display:none: display:none on the item itself stops infinite scroll, which waits for those items
// to come into view. Instagram's feed then removes old posts and keeps their space as exact top
// padding. WebKit's scroll anchoring (new in iOS 27) moved the page back about a post each time
// (builds 47–52: repeated posts), so it's off for the page, Home's feed list and every collapsed
// item (build 53). Tried and dropped: zero width (Instagram never removes posts; iOS killed Home,
// builds 46–49) and content-visibility on every post (nodes and stalls still grow, build 52).
const COLLAPSE = [
  "height: 2px", "min-height: 0", "max-height: 2px", "margin: 0", "padding: 0", "border: 0", "overflow: hidden",
  "opacity: 0", "pointer-events: none", "overflow-anchor: none"
].map(function (declaration) { return declaration + " !important;"; }).join(" ");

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
// No scroll anchoring on the page and Home's feed list either (collapsed items: in COLLAPSE). The
// feed list is the articles' parent (in the captures they're its direct children), marked as
// articles are added, so a new list (e.g. when Instagram remounts the feed) is marked too.
const FEED_LIST = "data-unreel-feed-list";
const NO_SCROLL_ANCHORING = "html, body, [" + FEED_LIST + "] { overflow-anchor: none !important; }";
const markFeedList = function (node) {
  if (node.nodeType !== 1 || location.pathname !== "/") {
    return;
  }
  const articles = node.tagName === "ARTICLE" ? [node] : (node.firstElementChild ? node.getElementsByTagName("article") : []);
  for (const article of articles) {
    const list = article.parentElement;
    if (list && !list.hasAttribute(FEED_LIST)) {
      list.setAttribute(FEED_LIST, "");
    }
  }
};

const style = document.createElement("style");
let stylePath = null;
const updateStyle = function () {
  if (stylePath === location.pathname) {
    return;
  }
  stylePath = location.pathname;
  const text = cssRules
    .filter(function (rule) { return !rule.pathPattern || rule.pathPattern.test(stylePath); })
    .flatMap(function (rule) {
      const text = rule.selector + " { " + (rule.collapse ? COLLAPSE : rule.declarations) + " }";
      return rule.collapse ? [text, collapsedChildren(rule)] : [text];
    })
    .concat([NO_SCROLL_ANCHORING, "[" + HIDDEN + "] { display: none !important; }"])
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

const leave = function (rule) {
  postToApp({ type: "leave", rule: rule.id, path: location.pathname });
};

// Instagram's Cancel next to the search field goes to the Explore grid (blocked); the app goes back
// to the search page and calls this: the field emptied and the keyboard closed, so the page shows
// recent searches. Instagram focuses its field when the search page mounts, so this waits for that
// (at most 300 ms after the field is back) before blurring. Resolves whether the field was found.
window.__unreelClearSearch = function () {
  return new Promise(function (resolve) {
    const start = performance.now();
    let foundAt = null;
    const check = function () {
      const now = performance.now();
      const input = location.pathname === "/explore/search/" ?
        document.querySelector('input[type="search"], input[type="text"], input:not([type])') : null;
      if (input && foundAt === null) {
        foundAt = now;
      }
      if (input && (document.activeElement === input || now - foundAt >= 300)) {
        // Set from this world, the value bypasses React's value tracker, so the input event reaches
        // Instagram's onChange with the empty value.
        input.value = "";
        input.dispatchEvent(new Event("input", { bubbles: true }));
        input.blur();
        resolve(true);
      } else if (now - start > 1500) {
        resolve(false);
      } else {
        requestAnimationFrame(check);
      }
    };
    requestAnimationFrame(check);
  });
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

// "toProfile" (Stories off): an avatar with a story ring opens the person's profile, like tapping
// their name, instead of the story, so Instagram never pushes /stories/ (build 70 flashed the story
// viewer; the route guard stays the safety net). On a profile itself the tap does nothing. Our
// listeners are on window in the capture phase, ahead of Instagram's on its root, and also hold back
// the press events in case Instagram opens the story on those rather than on the click.
const PROFILE_PATH = /^\/[^/]+\/$/;
const storyAvatar = function (rule, event) {
  if (!(event.target instanceof Element) || (rule.pathPattern && !rule.pathPattern.test(location.pathname))) {
    return null;
  }
  return event.target.closest(rule.selector);
};
const toProfile = function (rule) {
  for (const type of ["pointerdown", "pointerup", "mousedown", "mouseup", "touchstart", "touchend"]) {
    window.addEventListener(type, function (event) {
      if (storyAvatar(rule, event)) {
        event.stopPropagation();
      }
    }, true);
  }
  window.addEventListener("click", function (event) {
    const avatar = storyAvatar(rule, event);
    if (!avatar) {
      return;
    }
    event.preventDefault();
    event.stopPropagation();
    const container = rule.container ? avatar.closest(rule.container) : null;
    const link = container && Array.from(container.querySelectorAll('a[href^="/"]')).find(function (a) {
      return PROFILE_PATH.test(a.getAttribute("href"));
    });
    postToApp({ type: "log", text: "story avatar tap (stories off) → " + (link ? link.getAttribute("href") : "stays") });
    if (link) {
      link.click();
    }
  }, true);
};
for (const rule of observerRules) {
  if (rule.action === "toProfile") {
    toProfile(rule);
  }
}

// "markSuggested" (Home's ranked feed, a test until the owner decides): a post from an account you
// don't follow has a Follow button in its header row (avatar, name, "…"): a div[role="button"] with
// only text. It's the only one in any header of the captures (home-foryou-suggested.html's suggested
// post vs 74 posts from followed accounts and ads; ads have none and stay). Marked for the collapse
// rule ("suggestedPost"); every pass, in case Instagram reuses an article for another post. A header
// is looked at once it has its three parts.
const SUGGESTED = "data-unreel-suggested";
// True or false once the post's header row has its three parts, null before.
const hasFollowButton = function (article, headerSelector) {
  const header = article.querySelector(headerSelector);
  if (!header || header.childElementCount < 3) {
    return null;
  }
  return Array.from(header.querySelectorAll('div[role="button"]')).some(function (button) {
    return button.childElementCount === 0 && button.textContent.trim() !== "";
  });
};
const markArticle = function (article, headerSelector) {
  const follow = hasFollowButton(article, headerSelector);
  if (follow === null) {
    return;
  }
  if (follow !== article.hasAttribute(SUGGESTED)) {
    if (follow) {
      article.setAttribute(SUGGESTED, "");
    } else {
      article.removeAttribute(SUGGESTED);
    }
  }
};
const markSuggested = function (rule) {
  for (const article of document.getElementsByTagName("article")) {
    markArticle(article, rule.header);
  }
};

// The same marking before the post is painted (owner, 2026-11-11; build 110: 6 suggested posts were
// drawn and then collapsed on screen, moving it 560–740 px, the same post up to 3 times as Instagram's
// feed windowing re-mounted it above the screen without our attribute). From the MutationObserver
// callback, which runs after Instagram's DOM change and before the next paint, for the posts whose
// header row changed (or that were just added). A post Home already counted as suggested (by its id,
// in feedPosts) is marked at once, even before its header is complete. Reels need none of this: their
// CSS rule matches the reel link as soon as it is in the page.
const markSuggestedRule = observerRules.find(function (rule) { return rule.action === "markSuggested"; });
const POST_LINK = 'a[href*="/p/"], a[href*="/reel/"]';
const feedPostId = function (article) {
  const link = article.querySelector(POST_LINK);
  const match = link && /^\/(?:[^/]+\/)?(?:p|reel)\/([^/]+)\//.exec(link.getAttribute("href") || "");
  return match ? match[1] : null;
};
const markSuggestedNow = function (records) {
  const rule = markSuggestedRule;
  if (!rule || (rule.pathPattern && !rule.pathPattern.test(location.pathname))) {
    return;
  }
  const touched = new Set();
  const changesHeaderOrId = function (article, target, addedNodes) {
    const header = article.querySelector(rule.header);
    if (header && (header.contains(target) || target.contains(header))) {
      return true;
    }
    for (const node of addedNodes) {
      if (node.nodeType === 1 && (node.matches(POST_LINK) || (node.firstElementChild && node.querySelector(POST_LINK)))) {
        return true;
      }
    }
    return false;
  };
  for (const record of records) {
    for (const node of record.addedNodes) {
      if (node.nodeType !== 1) {
        continue;
      }
      if (node.tagName === "ARTICLE") {
        touched.add(node);
      } else if (node.firstElementChild) {
        for (const article of node.getElementsByTagName("article")) {
          touched.add(article);
        }
      }
    }
    const target = record.target;
    const article = target.nodeType === 1 && target.closest ? target.closest("article") : null;
    if (article && !touched.has(article) && changesHeaderOrId(article, target, record.addedNodes)) {
      touched.add(article);
    }
  }
  for (const article of touched) {
    if (!article.hasAttribute(SUGGESTED) && feedPosts.get(feedPostId(article)) === "suggested") {
      article.setAttribute(SUGGESTED, "");
      continue;
    }
    markArticle(article, rule.header);
  }
};

// "yourStory": exactly one "Your story" circle first in the tray. Instagram's own when it has one
// (see ownTrayItem), else ours: your avatar (from your profile link in Instagram's hidden bottom nav)
// with a "+" badge, sized like the native items. Our "+" badge opens Instagram's own "+" menu
// (Post / Story). Our avatar: without an active story it opens the story photo picker directly from
// the tap; with one (the circle then has the story ring) or while unknown, the app opens it in the
// Profile tab with Instagram's own avatar story button (Instagram's router ignores in-page navigation
// started by us, and a document load plays as a standalone page), then comes back to Home when it
// closes. Instagram's own item keeps its own tap (its story); when it has no "+" of its own (an
// active story), it gets ours as an overlay that adds a story like our avatar's tap does.
const YOUR_STORY = "data-unreel-your-story";
const STORY_RING = "linear-gradient(45deg, #feda75, #fa7e1e, #d62976, #962fbf, #4f5bd5)";
let ownStoryActive = null;

window.__unreelSetOwnStory = function (active) {
  ownStoryActive = active;
  for (const item of document.querySelectorAll("[" + YOUR_STORY + "]")) {
    applyStoryRing(item);
  }
  // The tray's item may follow from it while your avatar has no source yet (see ownTrayItem).
  storyTrayChanged = true;
  schedule();
};

// Asked as the page starts (Home answers), so the circle has its ring from the first draw; handed
// over only when the load finished, it came up to 0.5 s after the first draw.
postToApp({ type: "getOwnStory" });

// The ring only around a picture: until your avatar has a source our circle stays a plain neutral
// one, like Instagram's placeholders (build 113 showed an empty ring for a moment on launch).
const applyStoryRing = function (item) {
  const circle = item.firstElementChild;
  const picture = item.querySelector("img");
  if (circle) {
    circle.style.background = ownStoryActive === true && picture && picture.getAttribute("src") ? STORY_RING : "transparent";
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

// Our "+" badge: on our item (kind "") and as the overlay on Instagram's own item (kind "overlay").
const PLUS = YOUR_STORY + "-plus";
const OVERLAY_PLUS = "[" + PLUS + "=\"overlay\"]";
const makePlusBadge = function (background, kind) {
  const plus = document.createElement("div");
  plus.setAttribute(PLUS, kind);
  plus.textContent = "+";
  plus.style.cssText = "position:absolute;right:2px;bottom:2px;z-index:1;width:26px;height:26px;border-radius:50%;background:#0095f6;color:#fff;" +
    "font:600 21px/22px -apple-system,system-ui,sans-serif;text-align:center;box-sizing:border-box;border:2px solid " + background + ";";
  return plus;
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
  circle.appendChild(makePlusBadge(background, ""));
  item.appendChild(circle);

  const label = document.createElement("span");
  label.textContent = config.yourStoryLabel;
  label.style.cssText = "margin-top:6px;max-width:96px;font:12px -apple-system,system-ui,sans-serif;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;";
  item.appendChild(label);

  item.addEventListener("click", function (event) {
    event.preventDefault();
    event.stopPropagation();
    if (event.target.closest("[" + PLUS + "]")) {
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

// Instagram's own "Your story" item, by structure and picture only (never its label: localized).
// Without an active story it holds the upload form (nativeItem in filters.json, as before). With one
// it's a plain first item like a friend's (owner's capture, 2026-11-14: canvas ring and picture, no
// form, no link), told apart by its picture: the same file as your avatar in Instagram's hidden nav
// (the path's last part; the host, size and signature in the query differ), and on no other item.
// While a picture has no source yet (your avatar comes a moment after the tray on launch, build 113),
// the app's last known story state decides: active means Instagram shows its own item first, without
// the form. The picture check confirms it, or brings ours back, as soon as both pictures have one.
// Returns { native, by } for Instagram's item ("form", "image" or "cached"), or { native: null,
// ambiguous } for ours (ambiguous when your avatar's file is on more than one item); waiting while a
// picture has no source yet (the answer may still change).
const fileName = function (source) {
  try {
    const url = new URL(source, location.href);
    return url.protocol === "http:" || url.protocol === "https:" ? url.pathname.split("/").pop() : "";
  } catch (error) {
    return "";
  }
};
const ownTrayItem = function (rule, tray) {
  const withForm = rule.nativeItem ? tray.querySelector(rule.nativeItem) : null;
  if (withForm) {
    return { native: withForm, by: "form" };
  }
  const first = tray.querySelector(rule.selector + ":not([" + YOUR_STORY + "])");
  const picture = first ? first.querySelector("img") : null;
  const theirs = picture ? fileName(picture.getAttribute("src") || picture.currentSrc || "") : "";
  // Your avatar is looked up across the page, so only once there's a picture to compare.
  const mine = theirs ? fileName(ownAvatarSource()) : "";
  if (theirs && mine && theirs === mine) {
    // Instagram's default picture (no profile picture) is the same file for everyone: on two or more
    // items, the first may be a friend's, so ours stays (owner, 2026-11-14).
    let same = 0;
    for (const item of tray.querySelectorAll(rule.selector + ":not([" + YOUR_STORY + "])")) {
      const other = item.querySelector("img");
      if (other && fileName(other.getAttribute("src") || other.currentSrc || "") === mine) {
        same += 1;
      }
    }
    return same > 1 ? { native: null, waiting: false, ambiguous: true } : { native: first, by: "image" };
  }
  if (theirs && mine) {
    return { native: null, waiting: false };
  }
  if (first && ownStoryActive === true) {
    return { native: first, by: "cached", waiting: true };
  }
  return { native: null, waiting: true };
};

// Our "+" on Instagram's own item when it has none (an active story): in the circle with the ring and
// the picture, at the same place as on our item. Any other overlay (an item that stopped matching)
// goes.
const placePlusOverlay = function (item) {
  for (const stale of storyTray.querySelectorAll(OVERLAY_PLUS)) {
    if (!item.contains(stale)) {
      stale.remove();
    }
  }
  if (item.querySelector(OVERLAY_PLUS) || item.querySelector('form[role="presentation"], svg line')) {
    return;
  }
  const picture = item.querySelector("img");
  const circle = picture ? (picture.closest('span[role="link"]') || picture).parentElement : null;
  if (!circle) {
    return;
  }
  if (getComputedStyle(circle).position === "static") {
    circle.style.position = "relative";
  }
  circle.appendChild(makePlusBadge(getComputedStyle(document.body).backgroundColor, "overlay"));
};

// Keeps exactly one "Your story" item first in the tray: Instagram's when it has one, else ours
// (re-added if Instagram re-renders the tray), and fills in our avatar once Instagram has loaded it.
// Only the tray is searched (whole-document queries cost 46–60 ms per 5 s on a 13k-node feed, build
// 48), and only after it changed: a mutation observer on the tray marks it, also when a picture gets
// its source (pictures load late), and asks for a pass; until then there's nothing to do.
let storyTray = null;
let storyTrayChanged = true;
const storyTrayObserver = new MutationObserver(function () {
  storyTrayChanged = true;
  schedule();
});
const yourStory = function (rule) {
  if (!storyTray || !storyTray.isConnected) {
    storyTrayObserver.disconnect();
    storyTray = document.querySelector(rule.tray);
    if (!storyTray) {
      return;
    }
    storyTrayObserver.observe(storyTray, { childList: true, subtree: true, attributes: true, attributeFilter: ["src"] });
    storyTrayChanged = true;
  }
  if (!storyTrayChanged) {
    return;
  }
  storyTrayChanged = false;
  const own = ownTrayItem(rule, storyTray);
  if (own.waiting) {
    // A picture hasn't loaded yet: look again on the next pass.
    storyTrayChanged = true;
  }
  if (own.native) {
    for (const ours of document.querySelectorAll("[" + YOUR_STORY + "]")) {
      ours.remove();
    }
    placePlusOverlay(own.native);
    return;
  }
  for (const stale of storyTray.querySelectorAll(OVERLAY_PLUS)) {
    stale.remove();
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
        applyStoryRing(current);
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

// A tap on the overlay "+" adds a story (as our avatar's tap does without one) and never reaches
// Instagram: our listeners are on window in the capture phase, ahead of Instagram's on its root, and
// hold back the press events too. A tap anywhere else on Instagram's item is Instagram's (its story).
const yourStoryRule = observerRules.find(function (rule) { return rule.action === "yourStory"; });
if (yourStoryRule) {
  const onOverlayPlus = function (event) {
    return event.target instanceof Element && event.target.closest(OVERLAY_PLUS) !== null;
  };
  for (const type of ["pointerdown", "pointerup", "mousedown", "mouseup", "touchstart", "touchend"]) {
    window.addEventListener(type, function (event) {
      if (onOverlayPlus(event)) {
        event.stopPropagation();
      }
    }, true);
  }
  window.addEventListener("click", function (event) {
    if (!onOverlayPlus(event)) {
      return;
    }
    event.preventDefault();
    event.stopPropagation();
    openStoryPicker(yourStoryRule);
  }, true);
}

// Debug tool (until Phase 7): which "Your story" item the tray shows.
const yourStoryReport = function () {
  const tray = yourStoryRule ? document.querySelector(yourStoryRule.tray) : null;
  if (!tray) {
    return "no tray";
  }
  const own = ownTrayItem(yourStoryRule, tray);
  return own.native ? "Instagram's (" + own.by + ")" : own.ambiguous ? "ours (ambiguous avatar)" : "ours";
};

// Instagram's cookie consent (Fixtures/home-cookie-consent-dialog.html), by structure only (its labels
// are localized): a [role="dialog"] with the cookie settings link and its choice buttons. Never
// clicked or answered for the user.
const COOKIE_DIALOG = '[role="dialog"]:has(a[href*="/legal/cookies/"])';
window.__unreelCookieDialog = function () {
  for (const dialog of document.querySelectorAll(COOKIE_DIALOG)) {
    if (dialog.querySelectorAll("button").length >= 2) {
      return true;
    }
  }
  return false;
};

// Instagram's sheets and menus (Share, "+", post options) are [role="dialog"]; the app hides its
// tab bar while one is open. Reported once per page and then on every change, with whether it's the
// cookie consent. Each tab's web view shows that one on its own: once it goes from a page that showed
// it, the user answered it here, and the app reloads the other tabs still showing it. A reload is a
// new page that never saw it, so it never counts as an answer.
let reportedDialog = null;
let reportedCookies = null;
let sawCookieDialog = false;
const reportDialog = function () {
  const open = document.querySelector('[role="dialog"]') !== null;
  const cookies = open && window.__unreelCookieDialog();
  if (open !== reportedDialog || cookies !== reportedCookies) {
    reportedDialog = open;
    reportedCookies = cookies;
    postToApp({ type: "dialog", open: open, cookies: cookies });
  }
  if (cookies) {
    sawCookieDialog = true;
  } else if (sawCookieDialog) {
    sawCookieDialog = false;
    postToApp({ type: "cookiesAnswered" });
  }
};

// Unreel's Messages tab badge: Instagram's own unread DM count, from its hidden nav's /direct/inbox/
// link, structurally (Fixtures/home-dm-unread.html): an unread count adds a div with a span next to
// the link's div[data-visualcompletion="ignore"]. The span's text is shown only if it's a number,
// otherwise a dot. Pages without Instagram's nav (the inbox, a chat, stories) have no reading.
// Each page reports only its own changes, so the app takes the latest report: a page that missed
// a change (a chat read in another tab) never overrides one that saw it. Also every 2 s while
// hidden: Home is always loaded and keeps the badge current while you're in Messages.
const DM_LINK = '[data-unreel-nav] a[href="/direct/inbox/"]';
window.__unreelDmBadge = function () {
  const link = document.querySelector(DM_LINK);
  if (!link) {
    return null;
  }
  const badge = link.querySelector('div[data-visualcompletion="ignore"] ~ div span');
  const text = badge ? badge.textContent.trim() : "";
  return !text ? "none" : (/^\d+\+?$/.test(text) ? text : "dot");
};
const reportDmBadge = (function () {
  let reported = "none";
  let reportedOnce = false;
  let shownSince = 0;
  return function () {
    const badge = window.__unreelDmBadge();
    const now = performance.now();
    shownSince = badge !== null && document.visibilityState === "visible" ? (shownSince || now) : 0;
    if (badge === null) {
      return;
    }
    // A page's first "none" can come before Instagram has its count: it's reported only after the
    // page has been on screen with its nav for 3 s. So a reloaded page still clears a badge read
    // elsewhere, and a hidden preloaded page never clears a real one.
    if (badge === reported && (reportedOnce || !shownSince || now - shownSince < 3000)) {
      return;
    }
    reported = badge;
    reportedOnce = true;
    postToApp({ type: "dmBadge", badge: badge });
  };
})();
setInterval(reportDmBadge, 2000);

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
  reportDmBadge();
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
  // Listeners only, installed once.
  if (rule.action === "toProfile") {
    return;
  }
  if (rule.action === "markSuggested") {
    markSuggested(rule);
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
      markFeedList(node);
      watchFeedArticles(node);
    }
  }
  // Never in the way of the pass below: an error here only skips the early marking.
  const markStart = config.measure ? performance.now() : 0;
  try {
    markSuggestedNow(records);
  } catch (error) {}
  if (config.measure) {
    addCost("mark in callback", markStart);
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
    const costs = Object.keys(recent.costMs).map(function (name) { return name + " " + round(recent.costMs[name]); });
    postToApp({ type: "perf", text:
      location.pathname + " | observer " + recent.batches + " runs (" + round(recent.batches / 5) + "/s), " +
      round(recent.observerMs) + " ms, max " + round(recent.maxBatchMs) + " ms | top " + (topRules.join(", ") || "-") +
      " | nav " + navBatches + " runs, " + round(navMs) + " ms | other costs " + (costs.join(", ") || "-") + " ms" +
      " | mutations " + recent.mutations +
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
  const decoded = function (image) { return image.complete && image.naturalWidth > 0; };
  const megapixels = function (list) {
    const pixels = list.filter(decoded).reduce(function (sum, image) { return sum + image.naturalWidth * image.naturalHeight; }, 0);
    return Math.round(pixels / 1e5) / 10;
  };
  const filteredImages = images.filter(filtered);
  const drawn = feedStats.hiddenAfterDrawn;
  const blank = feedStats.blank;
  return "seen posts " + seenPosts.size + feedSummary() +
    " | list changes " + feedStats.listChanges + ", content shifts " + feedStats.contentShifts + ", scroll jumps " + feedStats.scrollJumps +
    " | hidden after drawn " + (drawn.above + drawn.onScreen + drawn.below) + " (on screen " + drawn.onScreen + ", above " + drawn.above +
    ", below " + drawn.below + "; reels " + drawn.reel + ", suggested " + drawn.suggested + ", other " + drawn.other + ")" +
    " | blank posts " + blank.count + " (over 0.5 s " + blank.slow + ", longest " + blank.maxMs + " ms)" +
    " | nodes " + document.getElementsByTagName("*").length +
    " | articles " + articles.length + " (in filtered " + articles.filter(filtered).length + ")" +
    " | img " + images.length + ", decoded " + images.filter(decoded).length + ", " + megapixels(images) + " MP" +
    " (in filtered " + filteredImages.length + ", decoded " + filteredImages.filter(decoded).length + ", " + megapixels(filteredImages) + " MP)" +
    " | videos " + videos.length + " (media loaded " + videos.filter(loaded).length + ")" +
    " | in filtered " + filteredVideos.length + " (media loaded " + filteredVideos.filter(loaded).length + ")" +
    " | " + Math.round(performance.now() - start) + " ms";
};

// Debug tool (until Phase 7): what Instagram's feed windowing does around the short scroll wobbles
// left with scroll anchoring off (build 53: 3 jumps in 0.3 s, twice in 2.5 min). Measured on Home
// only, nothing changed:
// - every change of the article list (Instagram removing or adding articles): the measured heights
//   of the articles removed/added at the top and bottom of the list, the list's padding and its
//   other children (whichever is the spacer), the spacer error (padding change minus those
//   heights; the bottom padding also holds Instagram's estimate for posts never shown, so only the
//   top is exact), and how far the first visible article moved on screen beyond what scrolling
//   explains ("content shift"),
// - scroll jumps: scrollY changing by more than half a screen between two scroll events (one
//   frame) with no finger on the screen, with the page height before and after (a page that got
//   shorter than the scroll position clamps it).
// - posts hidden after they were drawn (a height over 3 px in at least one layout, then collapsed):
//   which rule hid them, how long they were on show, where they were (above the screen, on it, below)
//   and how far that moved what's on screen (scroll anchoring is off) (owner, 2026-11-11: the feed
//   jumps now and then, build 109).
// Detail lines are capped per page so the URL log keeps the rest, except list lines within 500 ms
// of a logged scroll jump: those before it are held back and logged with the jump.
// Only with the "Measure performance" switch on (owner, 2026-11-11): it reads layout on every scroll
// event and watches every post, which a normal session doesn't need.
const feedStats = {
  listChanges: 0, contentShifts: 0, scrollJumps: 0,
  hiddenAfterDrawn: { above: 0, onScreen: 0, below: 0, reel: 0, suggested: 0, other: 0 },
  blank: { count: 0, slow: 0, maxMs: 0 }
};
// Scroll API calls from Instagram's code, reported by WebTab's scroll probe in the page's world (at
// most 30 per page), so every jump can be matched with its caller; a jump without one is WebKit.
document.addEventListener("unreel-scroll-call", function (event) {
  postToApp({ type: "log", text: "scroll call " + event.detail });
});
document.addEventListener("unreel-history", function (event) {
  postToApp({ type: "log", text: event.detail });
});
const watchFeedArticles = (function () {
  if (!config.measure) {
    return function () {};
  }
  const COLLAPSED = 3;
  const SHIFT = 50;
  const NEAR_JUMP = 500;
  const lineBudget = { list: 15, shift: 30, jump: 30, hidden: 30 };
  const logLine = function (kind, text) {
    if (lineBudget[kind] > 0) {
      lineBudget[kind] -= 1;
      postToApp({ type: "log", text: text });
    }
  };
  // List lines over the cap from the last 500 ms ({at, text}), and when the last logged jump was.
  let heldLines = [];
  let lastJumpAt = -Infinity;
  const logListLine = function (kind, text) {
    const now = performance.now();
    if (now - lastJumpAt <= NEAR_JUMP) {
      postToApp({ type: "log", text: text + " (" + Math.round(now - lastJumpAt) + " ms after a scroll jump)" });
    } else if (lineBudget[kind] > 0) {
      logLine(kind, text);
    } else {
      heldLines = heldLines.filter(function (line) { return now - line.at <= NEAR_JUMP; });
      heldLines.push({ at: now, text: text });
    }
  };
  const logJump = function (text) {
    if (lineBudget.jump <= 0) {
      return;
    }
    const now = performance.now();
    for (const line of heldLines) {
      if (now - line.at <= NEAR_JUMP) {
        postToApp({ type: "log", text: line.text + " (" + Math.round(now - line.at) + " ms before the next scroll jump)" });
      }
    }
    heldLines = [];
    lastJumpAt = now;
    logLine("jump", text);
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

  // A post that had a height and then collapsed: the rule that hid it, how long it was on show, where.
  const reelRule = config.css.find(function (rule) { return rule.id === "feedReelPost"; });
  const drawnAt = new WeakMap();
  const hiddenAfterDrawn = function (article, before, height) {
    const rect = article.getBoundingClientRect();
    const where = rect.top < 0 ? "above" : (rect.top < window.innerHeight ? "onScreen" : "below");
    let kind = "other";
    try {
      if (reelRule && article.matches(reelRule.selector)) {
        kind = "reel";
      } else if (article.hasAttribute(SUGGESTED)) {
        kind = "suggested";
      }
    } catch (error) {}
    feedStats.hiddenAfterDrawn[where] += 1;
    feedStats.hiddenAfterDrawn[kind] += 1;
    const shownMs = drawnAt.has(article) ? Math.round(performance.now() - drawnAt.get(article)) + " ms" : "?";
    const place = where === "above" ? "above the screen" : (where === "onScreen" ? "on screen at " + px(rect.top) : "below the screen");
    logLine("hidden", "hidden after drawn: " + kind + ", on show " + shownMs + ", " + place +
      ", what's on screen moved " + px(where === "below" ? 0 : before - height) + " | at y " + px(window.scrollY) + ", post " + postId(article));
  };

  // Every article's last laid-out height (a removed one can't be measured anymore).
  const heights = new WeakMap();
  const resizeObserver = new ResizeObserver(function (entries) {
    const start = performance.now();
    for (const entry of entries) {
      if (!entry.target.isConnected) {
        resizeObserver.unobserve(entry.target);
        continue;
      }
      const before = heights.get(entry.target);
      const height = entry.contentRect.height;
      heights.set(entry.target, height);
      if (height > COLLAPSED && !drawnAt.has(entry.target)) {
        drawnAt.set(entry.target, start);
      }
      if (before > COLLAPSED && height <= COLLAPSED && onFeed()) {
        hiddenAfterDrawn(entry.target, before, height);
      }
    }
    if (onFeed()) {
      checkShift("after a resize");
    }
    addCost("resize watcher", start);
  });
  const measuredHeight = function (node) {
    const articles = node.tagName === "ARTICLE" ? [node] : Array.from(node.getElementsByTagName("article"));
    return articles.reduce(function (sum, article) {
      return sum + (heights.get(article) || 0);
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
    logListLine(Math.abs(shift) > SHIFT ? "shift" : "list",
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
    listObserver.observe(list, { childList: true, attributes: true, attributeOldValue: true, attributeFilter: ["style", "class"] });
    listMetrics = metrics();
    logListLine("list", "feed list found: " + list.children.length + " children, " + list.getElementsByTagName("article").length + " articles" +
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
  window.addEventListener("scroll", function () {
    if (!onFeed()) {
      return;
    }
    const start = performance.now();
    const y = window.scrollY;
    const above = articlesAbove();
    const pageHeight = document.documentElement.scrollHeight;
    checkShift("while scrolling");
    if (!touching && Math.abs(y - lastScrollY) > window.innerHeight / 2) {
      feedStats.scrollJumps += 1;
      const maxY = pageHeight - window.innerHeight;
      logJump("scroll jump " + px(y - lastScrollY) + " at y " + px(lastScrollY) + ", articles above " + lastAbove + " → " + above +
        ", first visible " + postId(lastFirst) + " → " + postId(anchor) +
        ", page height " + px(lastPageHeight) + " → " + px(pageHeight) + (y >= maxY - 1 ? " (at the end: clamped)" : ""));
    }
    lastPageHeight = pageHeight;
    lastScrollY = y;
    lastAbove = above;
    lastFirst = anchor;
    addCost("scroll watcher", start);
  }, { passive: true });

  // Called with every node added to the page, from the filter's MutationObserver: a measuring error
  // must never stop that callback (it schedules the filter pass).
  return function (node) {
    try {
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
    } catch (error) {}
  };
})();

watchFeedArticles(document.documentElement);

// Debug tool (until Phase 7), only with the "Measure performance" switch on (owner, 2026-11-11: posts
// load a bit slowly, build 109). Checked every 100 ms while Home's feed is on screen:
// - the load timeline: from the start of the navigation (performance.now()'s zero) to the first post
//   in the page and to the first post whose image (or video frame) is loaded and on screen; after an
//   in-page return to the feed (comments, a profile), the same from the return;
// - blank posts: posts that came on screen (not collapsed) before their image was loaded, and how long
//   until it was.
// A post's media: an image at least 100 px wide that is loaded, or a video with a frame.
const feedLoad = (function () {
  if (!config.measure) {
    return null;
  }
  const hasMedia = function (article) {
    for (const image of article.getElementsByTagName("img")) {
      if (image.complete && image.naturalWidth > 0 && image.getBoundingClientRect().width >= 100) {
        return true;
      }
    }
    for (const video of article.getElementsByTagName("video")) {
      if (video.readyState >= 2) {
        return true;
      }
    }
    return false;
  };
  const isShown = function (rect) {
    return rect.height > 3 && rect.top < window.innerHeight && rect.bottom > 0;
  };
  const ms = function (value) {
    return Math.round(value) + " ms";
  };

  let timeline = location.pathname === "/" ? { label: "home load", start: 0, firstArticle: null } : null;
  const observed = new Set();
  const blankSince = new Map();
  const intersections = new IntersectionObserver(function (entries) {
    const start = performance.now();
    for (const entry of entries) {
      const article = entry.target;
      if (entry.isIntersecting && entry.boundingClientRect.height > 3 && location.pathname === "/" &&
          !blankSince.has(article) && !hasMedia(article)) {
        blankSince.set(article, start);
      }
    }
    addCost("feed load watcher", start);
  });

  setInterval(function () {
    if (location.pathname !== "/" || document.visibilityState !== "visible") {
      return;
    }
    const start = performance.now();
    const articles = document.getElementsByTagName("article");
    for (const article of observed) {
      if (!article.isConnected) {
        intersections.unobserve(article);
        observed.delete(article);
        blankSince.delete(article);
      }
    }
    for (const article of articles) {
      if (!observed.has(article)) {
        observed.add(article);
        intersections.observe(article);
      }
    }

    if (timeline) {
      if (timeline.firstArticle === null && articles.length) {
        timeline.firstArticle = start;
      }
      const shown = Array.from(articles).some(function (article) {
        return isShown(article.getBoundingClientRect()) && hasMedia(article);
      });
      if (shown || start - timeline.start > 30000) {
        const navigation = timeline.start === 0 && performance.getEntriesByType ? performance.getEntriesByType("navigation")[0] : null;
        postToApp({ type: "log", text: timeline.label + ": first post in the page after " +
          (timeline.firstArticle === null ? "-" : ms(timeline.firstArticle - timeline.start)) +
          ", first post image on screen after " + (shown ? ms(start - timeline.start) : "more than 30 s") +
          (navigation ? " (since the navigation started; DOMContentLoaded " + ms(navigation.domContentLoadedEventEnd) + ")" : "") });
        timeline = null;
      }
    }

    for (const [article, since] of blankSince) {
      if (article.getBoundingClientRect().height <= 3) {
        blankSince.delete(article);
      } else if (hasMedia(article)) {
        const wait = Math.round(start - since);
        blankSince.delete(article);
        feedStats.blank.count += 1;
        feedStats.blank.maxMs = Math.max(feedStats.blank.maxMs, wait);
        if (wait > 500) {
          feedStats.blank.slow += 1;
        }
      }
    }
    addCost("feed load watcher", start);
  }, 100);

  return {
    returned: function (from) {
      timeline = { label: "home after returning from " + from, start: performance.now(), firstArticle: null };
    }
  };
})();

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
  if (pathname === "/" && feedLoad) {
    feedLoad.returned(from);
  }
  if (pathname === "/") {
    setTimeout(function () {
      postToApp({ type: "log", text: "page 1 s after returning from " + from + ": " + window.__unreelPageCounts() });
    }, 1000);
  }
};

// Debug tool (until Phase 7): collapsing must keep infinite scroll working. Logged
// once per stall when Home's feed gets no new article for 10 s of continuous scrolling.
// "seen posts" counts distinct post ids ever linked from an article on this page (reels included),
// so it keeps growing while Instagram removes old articles.
const seenPosts = new Set();

// Home's posts by what the filters did with them, each post once per page, in the order the feed
// showed them (positions from 1). Each Reel and suggested post hidden goes to the app ("feedHidden",
// with its post id) for the Unreel tab's "Hidden today", which counts an id once a day (owner,
// 2026-11-09). Debug tool (until Phase 7): the page line ("feed …") and a line for each suggested post
// hidden (at most 30 per page).
const feedPosts = new Map();
const recordFeedPosts = (function () {
  const reelRule = config.css.find(function (rule) { return rule.id === "feedReelPost"; });
  const markRule = observerRules.find(function (rule) { return rule.action === "markSuggested"; });
  let suggestedLines = 30;
  return function () {
    for (const article of document.getElementsByTagName("article")) {
      const link = article.querySelector('a[href*="/p/"], a[href*="/reel/"]');
      const match = link && /^\/(?:[^/]+\/)?(?:p|reel)\/([^/]+)\//.exec(link.getAttribute("href") || "");
      if (!match || feedPosts.has(match[1])) {
        continue;
      }
      const reel = reelRule ? article.matches(reelRule.selector) : false;
      const suggested = !reel && markRule ? hasFollowButton(article, markRule.header) : false;
      if (suggested === null) {
        continue;
      }
      feedPosts.set(match[1], reel ? "reel" : (suggested ? "suggested" : "shown"));
      if (reel || suggested) {
        postToApp({ type: "feedHidden", kind: reel ? "reel" : "suggested", id: match[1] });
      }
      if (suggested && suggestedLines > 0) {
        suggestedLines -= 1;
        postToApp({ type: "log", text: "feed: suggested post hidden, post " + feedPosts.size + " in the feed" });
      }
    }
  };
})();
// Every second while Home's feed is on screen (Friends first and Newest first are both "/").
setInterval(function () {
  if (location.pathname === "/" && document.visibilityState === "visible") {
    const start = config.measure ? performance.now() : 0;
    recordFeedPosts();
    if (config.measure) {
      addCost("recordFeedPosts", start);
    }
  }
}, 1000);
const feedSummary = function () {
  if (!feedPosts.size) {
    return "";
  }
  const counts = { reel: 0, suggested: 0, shown: 0 };
  const positions = [];
  let position = 0;
  for (const kind of feedPosts.values()) {
    position += 1;
    counts[kind] += 1;
    if (kind === "suggested") {
      positions.push(position);
    }
  }
  return " | feed " + feedPosts.size + " posts: " + counts.reel + " hidden as Reels, " + counts.suggested + " hidden as suggested" +
    (positions.length ? " (at " + positions.join(", ") + ")" : "") + ", " + counts.shown + " shown";
};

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
    if (config.measure) {
      addCost("seen posts", now);
    }
  }, 1000);
})();

// Home's feed when hidden posts leave it shorter than the screen (build 65: the first 3 posts of
// Following were all Reels, so nothing showed under the stories and Instagram never loaded more).
// Instagram loads the next posts when its loader after the feed list comes into view, and the list's
// bottom padding (its room for posts not shown yet) keeps that loader below the screen. So the page
// scrolls down to the loader the way a user would, waits for new articles (at most 3 s) and scrolls
// back. Only once the feed has been still for 2 s with no finger on the screen, at most 5 times per
// page.
const FEED_LOADER = '[role="progressbar"][data-visualcompletion="loading-state"]';
(function () {
  const MAX = 5;
  const WAIT = 3000;
  const SETTLE = 500;
  let nudges = 0;
  let capLogged = false;
  let busy = false;
  let touching = false;
  let lastTouch = -Infinity;
  let lastCount = -1;
  let stillTicks = 0;
  const touched = function (down) {
    return function () {
      touching = down;
      lastTouch = performance.now();
    };
  };
  window.addEventListener("touchstart", touched(true), { passive: true, capture: true });
  window.addEventListener("touchend", touched(false), { passive: true, capture: true });
  window.addEventListener("touchcancel", touched(false), { passive: true, capture: true });

  // The feed list's articles, Instagram's loader after the list, and where the posts on show end in
  // page coordinates (the list's top if none is on show).
  const feed = function () {
    if (location.pathname !== "/") {
      return null;
    }
    const list = document.querySelector("[" + FEED_LIST + "]");
    if (!list) {
      return null;
    }
    const loader = Array.from(document.querySelectorAll(FEED_LOADER)).find(function (candidate) {
      return !list.contains(candidate) && (list.compareDocumentPosition(candidate) & Node.DOCUMENT_POSITION_FOLLOWING);
    });
    if (!loader) {
      return null;
    }
    const articles = Array.from(list.getElementsByTagName("article"));
    let contentBottom = list.getBoundingClientRect().top;
    for (const article of articles) {
      const rect = article.getBoundingClientRect();
      if (rect.height > 3) {
        contentBottom = Math.max(contentBottom, rect.bottom);
      }
    }
    return { articles: articles, loader: loader, contentBottom: contentBottom + window.scrollY };
  };
  // At the top of the page the posts on show would end above the screen's bottom, and the loader is
  // off screen (a hidden loader has no box: never short).
  const isShort = function (state) {
    if (!state || state.contentBottom >= window.innerHeight) {
      return false;
    }
    return state.loader.getBoundingClientRect().top >= window.innerHeight;
  };
  // For the fixture test.
  window.__unreelFeedNeedsMore = function () {
    return isShort(feed());
  };

  const nudge = function (state) {
    busy = true;
    nudges += 1;
    const number = nudges;
    const before = new Set(state.articles);
    const fromY = window.scrollY;
    const start = performance.now();
    window.scrollTo(0, fromY + state.loader.getBoundingClientRect().bottom - window.innerHeight + 1);
    const scrolled = Math.round(window.scrollY - fromY);
    let firstArrival = 0;
    const poll = setInterval(function () {
      const now = performance.now();
      const current = feed();
      const arrived = current ? current.articles.filter(function (article) { return !before.has(article); }) : [];
      if (arrived.length && !firstArrival) {
        firstArrival = now;
      }
      const userTookOver = touching || lastTouch > start;
      const done = userTookOver || now - start >= WAIT || (firstArrival && now - firstArrival >= SETTLE);
      if (!done) {
        return;
      }
      clearInterval(poll);
      if (!userTookOver) {
        window.scrollTo(0, fromY);
      }
      const shown = arrived.filter(function (article) { return article.getBoundingClientRect().height > 3; }).length;
      postToApp({ type: "log", text: "feed nudge " + number + "/" + MAX + ": scrolled " + scrolled + "px to Instagram's loader → " +
        (arrived.length ? arrived.length + " new articles (" + shown + " shown)" : "no new articles") +
        " after " + Math.round(now - start) + " ms" + (userTookOver ? " (a finger on the screen: left where it is)" : "") });
      busy = false;
      lastCount = -1;
      stillTicks = 0;
    }, 100);
  };

  setInterval(function () {
    if (busy || document.visibilityState !== "visible" || touching || performance.now() - lastTouch < 1500) {
      return;
    }
    if (nudges >= MAX) {
      if (!capLogged && isShort(feed())) {
        capLogged = true;
        postToApp({ type: "log", text: "feed nudge: still short after " + MAX + " nudges, stopped" });
      }
      return;
    }
    const state = feed();
    if (!state) {
      return;
    }
    // Instagram adds its first posts in steps: wait until the count has held for 2 checks.
    if (state.articles.length !== lastCount) {
      lastCount = state.articles.length;
      stillTicks = 0;
      return;
    }
    stillTicks += 1;
    if (stillTicks >= 2 && isShort(state)) {
      nudge(state);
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
    "other costs: " + (Object.keys(perf.costMs).map(function (name) { return name + " " + round(perf.costMs[name]) + " ms"; }).join(", ") || "-"),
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
  const lines = [location.pathname, "your story: " + yourStoryReport()];
  for (const rule of config.contentRuleSelectors.concat(config.css)) {
    lines.push(rule.id + ": " + count(rule.selector));
  }
  for (const rule of config.observer) {
    const selector = rule.action === "hideFixedAncestor" ? "[" + HIDDEN + "=\"" + rule.id + "\"]" : rule.selector;
    lines.push(rule.id + ": " + count(selector));
  }
  return lines.join("\n");
};

// Debug tool (until Phase 7): what makes the page wider than the screen (build 111: Home moved
// sideways under a finger). The page's width against the window's, then up to 5 outermost boxes that
// reach past an edge with no clipping or scrolling parent to stop them, each with the innermost box
// inside it that still does. Our own noSidewaysPan clip doesn't count as a parent here, so they still
// show with it on. Structure only: tag, role, data-pagelet and our own marks.
window.__unreelOverflowReport = function () {
  const width = document.documentElement.clientWidth;
  const ownClip = (config.css.find(function (rule) { return rule.id === "noSidewaysPan"; }) || {}).selector;
  const label = function (element) {
    let text = element.tagName.toLowerCase();
    const role = element.getAttribute("role");
    if (role) {
      text += " role=" + role;
    }
    for (const attribute of element.attributes) {
      if (attribute.name === "data-pagelet" || attribute.name.startsWith("data-unreel")) {
        text += " " + attribute.name + (attribute.value ? "=" + attribute.value : "");
      }
    }
    return text;
  };
  // Page coordinates, so a page already moved sideways reads the same.
  const edges = function (element) {
    const rect = element.getBoundingClientRect();
    return { left: rect.left + window.scrollX, right: rect.right + window.scrollX, width: rect.width, height: rect.height };
  };
  const reachesPast = function (element) {
    const box = edges(element);
    return (box.width > 0 || box.height > 0) && (box.right > width + 0.5 || box.left < -0.5);
  };
  const clips = function (element, style) {
    return style.overflowX !== "visible" && !(ownClip && element.matches(ownClip));
  };
  const found = [];
  let visited = 0;
  const walk = function (element) {
    for (const child of element.children) {
      if (++visited > 30000) {
        return;
      }
      const style = getComputedStyle(child);
      // Fixed boxes don't make the page wider.
      if (style.display === "none" || style.position === "fixed") {
        continue;
      }
      if (reachesPast(child)) {
        found.push(child);
      } else if (!clips(child, style)) {
        walk(child);
      }
    }
  };
  walk(document.body);

  const innermost = function (element) {
    let node = element;
    while (!clips(node, getComputedStyle(node))) {
      let next = null;
      for (const child of node.children) {
        if (getComputedStyle(child).position !== "fixed" && reachesPast(child) && (!next || edges(child).right > edges(next).right)) {
          next = child;
        }
      }
      if (!next) {
        break;
      }
      node = next;
    }
    return node;
  };
  const landmark = function (element) {
    for (let node = element.parentElement; node && node !== document.body; node = node.parentElement) {
      if (node.hasAttribute("role") || node.hasAttribute("data-pagelet") || /^(ARTICLE|MAIN|HEADER|NAV|SECTION)$/.test(node.tagName)) {
        return label(node);
      }
    }
    return "body";
  };
  const describe = function (element) {
    const box = edges(element);
    return label(element) + ", " + Math.round(box.width) + " wide at " + Math.round(box.left) + "…" + Math.round(box.right);
  };

  const root = document.documentElement;
  const lines = [
    "overflow: page " + root.scrollWidth + " wide, window " + width + ", x " + Math.round(window.scrollX)
      + (visited > 30000 ? " (stopped after 30000 elements)" : "")
  ];
  found.sort(function (a, b) { return edges(b).right - edges(a).right; });
  if (!found.length) {
    lines.push("nothing reaches past the edges");
  }
  found.slice(0, 5).forEach(function (element, index) {
    const inner = innermost(element);
    lines.push((index + 1) + ". " + describe(element) + " in " + landmark(element)
      + (inner !== element ? "; inside: " + describe(inner) + " in " + landmark(inner) : ""));
  });
  if (found.length > 5) {
    lines.push("and " + (found.length - 5) + " more");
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
