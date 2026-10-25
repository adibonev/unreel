// Filter engine body; FilterEngine wraps it in `(function (config) { … })(filters)`.
// Runs at documentStart in an isolated content world. Matches by href, data-*, role and
// structure only, never by visible text or aria-label (they are localized).

const HIDDEN = "data-unreel-hidden";
const SKIPPING = "data-unreel-skipping";

// Debug measurements (until Phase 7), only with the "Measure performance" switch on.
const perf = {
  mutationCallbacks: 0, mutationRecords: 0, batches: 0, observerMs: 0, maxBatchMs: 0, ruleMs: {},
  frames: 0, slowFrames: 0, longFrames: 0, worstFrameMs: 0, feed: []
};

// Items in Instagram's scrolling lists stay in the layout (1px, invisible, zero width in a row):
// display:none on them stops infinite scroll, which waits for those items to come into view.
const COLLAPSE = [
  "height: 1px", "min-height: 0", "max-height: 1px", "flex: 0 0 0px", "width: 0", "min-width: 0", "max-width: 0",
  "margin: 0", "padding: 0", "border: 0", "overflow: hidden", "visibility: hidden", "opacity: 0", "pointer-events: none"
].map(function (declaration) { return declaration + " !important;"; }).join(" ");

// CSS layer: one rule per selector, so an unsupported selector only drops its own rule.
const style = document.createElement("style");
style.textContent = config.css
  .map(function (rule) {
    const declarations = rule.collapse ? COLLAPSE : (rule.declarations || "display: none !important;");
    return rule.selector + " { " + declarations + " }";
  })
  .concat([
    "[" + HIDDEN + "] { display: none !important; }",
    "[" + SKIPPING + "] video { visibility: hidden !important; }"
  ])
  .join("\n");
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
const leave = function (rule) {
  const handler = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.unreelFilter;
  if (handler) {
    handler.postMessage({ type: "leave", rule: rule.id, path: location.pathname });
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

// "skipStory": this story segment is a reshared reel (its header links to the reel, with the reel
// icon). Mute, pause and hide its video, then tap the viewer's "next" area. The URL changes per
// segment; a segment is retried after 1.5 s if it didn't advance, at most 3 times.
const skipAttempts = {};
const skipStory = function (rule) {
  const link = document.querySelector(rule.selector);
  if (!link) {
    return;
  }
  const segment = location.pathname;
  const attempt = skipAttempts[segment] || { count: 0, at: -Infinity };
  if (attempt.count >= 3 || performance.now() - attempt.at < 1500) {
    return;
  }
  let viewer = link.parentElement;
  while (viewer && !viewer.querySelector(rule.next)) {
    viewer = viewer.parentElement;
  }
  if (!viewer) {
    return;
  }
  skipAttempts[segment] = { count: attempt.count + 1, at: performance.now() };
  viewer.setAttribute(SKIPPING, segment);
  for (const video of viewer.querySelectorAll("video")) {
    video.muted = true;
    video.pause();
  }
  const next = viewer.querySelector(rule.next);
  next.setAttribute("data-unreel-clicked", rule.id);
  next.click();
};

// The story viewer is reused for the next segment: show its video again once the segment changed.
const clearSkipping = function () {
  for (const viewer of document.querySelectorAll("[" + SKIPPING + "]")) {
    if (viewer.getAttribute(SKIPPING) !== location.pathname) {
      viewer.removeAttribute(SKIPPING);
    }
  }
};

// Each matched element is handled once: walking ancestors with getComputedStyle forces a style
// recalculation, and the feed mutates on every video frame.
const processed = new WeakSet();

const applyObserverRules = function () {
  const batchStart = config.measure ? performance.now() : 0;
  clearSkipping();
  for (const rule of observerRules) {
    const ruleStart = config.measure ? performance.now() : 0;
    applyObserverRule(rule);
    if (config.measure) {
      perf.ruleMs[rule.id] = (perf.ruleMs[rule.id] || 0) + performance.now() - ruleStart;
    }
  }
  if (config.measure) {
    const batchMs = performance.now() - batchStart;
    perf.batches += 1;
    perf.observerMs += batchMs;
    perf.maxBatchMs = Math.max(perf.maxBatchMs, batchMs);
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
  if (rule.action === "skipStory") {
    skipStory(rule);
    return;
  }
  for (const match of document.querySelectorAll(rule.selector)) {
    if (processed.has(match)) {
      continue;
    }
    processed.add(match);
    if (rule.action === "silence") {
      silence(match, rule.selector);
      continue;
    }
    if (match.closest("[" + HIDDEN + "]")) {
      continue;
    }
    const target = fixedAncestor(match);
    if (target) {
      target.setAttribute(HIDDEN, rule.id);
    }
  }
};

let scheduled = false;
const schedule = function () {
  if (scheduled) {
    return;
  }
  scheduled = true;
  requestAnimationFrame(function () {
    scheduled = false;
    applyObserverRules();
  });
};
new MutationObserver(function (records) {
  if (config.measure) {
    perf.mutationCallbacks += 1;
    perf.mutationRecords += records.length;
  }
  schedule();
}).observe(document.documentElement, { childList: true, subtree: true });
schedule();

// Frame times while the page is on screen (hidden tabs get no animation frames).
if (config.measure) {
  let lastFrame = 0;
  const tick = function (now) {
    if (lastFrame) {
      const frameMs = now - lastFrame;
      perf.frames += 1;
      if (frameMs > 34) perf.slowFrames += 1;
      if (frameMs > 100) perf.longFrames += 1;
      perf.worstFrameMs = Math.max(perf.worstFrameMs, frameMs);
    }
    lastFrame = now;
    requestAnimationFrame(tick);
  };
  requestAnimationFrame(tick);
}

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
// Keeps tags, role, href, data-* and svg shapes (d, points); text becomes "x"; no scripts,
// images or other attributes; usernames in links become "user". Fixed/sticky elements get their
// box (top,height) and containing-block makers are flagged, to debug misplaced fixed headers.
const knownFirstSegments = new Set([
  "", "p", "reel", "reels", "explore", "direct", "stories", "accounts", "tv", "about",
  "legal", "developer", "web", "emails", "challenge", "session", "privacy", "help", "api"
]);
const voidTags = new Set(["area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr"]);
const skippedTags = new Set(["script", "style", "noscript", "link", "meta", "template"]);

const sanitizeHref = function (href) {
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
    parts[1] = "user";
  }
  if (parts[1] === "stories" && parts[2] && parts[2] !== "highlights") {
    parts[2] = "user";
  }
  const isAbsolute = /^[a-z][a-z0-9+.-]*:/i.test(href);
  return (isAbsolute ? url.origin : "") + parts.join("/");
};

const escapeAttribute = function (value) {
  return value.replace(/&/g, "&amp;").replace(/"/g, "&quot;").replace(/</g, "&lt;");
};

window.__unreelCapture = function () {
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
        attributes += " href=\"" + escapeAttribute(sanitizeHref(attribute.value)) + "\"";
      } else if (attribute.name === "role" || attribute.name.startsWith("data-") || attribute.name === "d" || attribute.name === "points") {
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
  return "<!doctype html>\n<!-- " + sanitizeHref(location.pathname) + " -->\n" + out.join("");
};
