// Filter engine body; FilterEngine wraps it in `(function (config) { … })(filters)`.
// Runs at documentStart in an isolated content world. Matches by href, data-*, role and
// structure only, never by visible text or aria-label (they are localized).

const HIDDEN = "data-unreel-hidden";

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
  .concat(["[" + HIDDEN + "] { display: none !important; }"])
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

// Each matched element is handled once: walking ancestors with getComputedStyle forces a style
// recalculation, and the feed mutates on every video frame.
const processed = new WeakSet();

const applyObserverRules = function () {
  for (const rule of observerRules) {
    if (rule.pathPattern && !rule.pathPattern.test(location.pathname)) {
      continue;
    }
    if (rule.action === "leave") {
      if (document.querySelector(rule.selector)) {
        leave(rule);
      }
      continue;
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
new MutationObserver(schedule).observe(document.documentElement, { childList: true, subtree: true });
schedule();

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
// images or other attributes; usernames in links become "user".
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
    const position = getComputedStyle(node).position;
    if (position === "fixed" || position === "sticky") {
      attributes += " data-unreel-position=\"" + position + "\"";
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
