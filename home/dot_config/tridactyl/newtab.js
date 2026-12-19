// Injected into Tridactyl's newtab page by the DocStart/DocLoad autocmds in
// tridactylrc. The local HTML and CSS are read through the native messenger,
// so the page needs no local web server.
(async () => {
  if (window.__quteNewtabLoadStarted) {
    return;
  }
  window.__quteNewtabLoadStarted = true;
  document.title = "New Tab";

  try {
    await waitForReady();
    if (!window.tri) {
      throw new Error("Tridactyl content script is not ready");
    }
    const rc = await tri.native.getrcpath("unix");
    const dir = rc.replace(/[\\/][^\\/]*$/, "");
    const [html, css] = await Promise.all([
      tri.native.read(`${dir}/newtab.html`),
      tri.native.read(`${dir}/newtab.css`),
    ]);

    if (html.code !== 0 || !html.content) {
      throw new Error(html.error || "could not read newtab.html");
    }
    if (css.code !== 0 || !css.content) {
      throw new Error(css.error || "could not read newtab.css");
    }

    const style = document.createElement("style");
    style.id = "qute-newtab-style";
    style.textContent = css.content;
    document.head.appendChild(style);
    document.title = "New Tab";
    setFavicon();
    document.body.innerHTML = html.content;

    initNewtab();
  } catch (error) {
    console.error("qute newtab:", error);
  }
})();

function setFavicon() {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 28 28"><rect x="0.5" y="0.5" width="27" height="27" fill="#282828" stroke="#928374"/><rect x="8" y="8" width="12" height="12" fill="#83a598"/></svg>`;
  for (const link of document.querySelectorAll('link[rel~="icon"]')) {
    link.remove();
  }
  const link = document.createElement("link");
  link.rel = "icon";
  link.type = "image/svg+xml";
  link.href = "data:image/svg+xml," + encodeURIComponent(svg);
  document.head.appendChild(link);
}

function waitForReady() {
  return new Promise((resolve) => {
    const started = Date.now();
    const check = () => {
      if (window.tri && document.body && document.readyState !== "loading") {
        resolve();
        return;
      }
      if (Date.now() - started > 5000) {
        resolve();
        return;
      }
      setTimeout(check, 25);
    };
    check();
  });
}

function initNewtab() {
  if (!document.getElementById("qute-frequent-sites")) {
    const section = document.createElement("section");
    section.id = "qute-frequent-sites";
    section.setAttribute("aria-live", "polite");
    section.innerHTML =
      '<h2>FREQUENT SITES</h2><div id="qute-frequent-list"></div><p id="qute-frequent-empty" hidden>No frequent sites</p>';
    const recent = document.getElementById("qute-recently-closed");
    if (recent) {
      recent.before(section);
    } else {
      document.getElementById("qute-newtab")?.appendChild(section);
    }
  }

  if (!document.getElementById("qute-newtab-settings-toggle")) {
    const container = document.getElementById("qute-newtab") || document.body;
    const template = document.createElement("div");
    template.innerHTML = `
      <button
        id="qute-newtab-settings-toggle"
        type="button"
        aria-label="New tab settings"
        title="Settings"
        aria-expanded="false"
        aria-controls="qute-newtab-settings-panel"
      >
        <svg viewBox="0 0 24 24" aria-hidden="true">
          <path
            fill="currentColor"
            d="M19.14 12.94c.04-.3.06-.61.06-.94s-.02-.64-.07-.94l2.03-1.58a.5.5 0 0 0 .12-.64l-1.92-3.32a.5.5 0 0 0-.61-.22l-2.39.96a7.05 7.05 0 0 0-1.62-.94l-.36-2.54a.5.5 0 0 0-.5-.42h-3.84a.5.5 0 0 0-.5.42l-.36 2.54c-.58.24-1.12.55-1.62.94l-2.39-.96a.5.5 0 0 0-.61.22L2.74 8.84a.5.5 0 0 0 .12.64l2.03 1.58c-.05.3-.07.63-.07.94s.02.64.07.94l-2.03 1.58a.5.5 0 0 0-.12.64l1.92 3.32c.14.24.42.34.66.22l2.39-.96c.5.39 1.04.7 1.62.94l.36 2.54c.04.24.25.42.5.42h3.84c.25 0 .46-.18.5-.42l.36-2.54c.58-.24 1.12-.55 1.62-.94l2.39.96c.24.12.52.02.66-.22l1.92-3.32a.5.5 0 0 0-.12-.64l-2.03-1.58zM12 15.5A3.5 3.5 0 1 1 12 8.5a3.5 3.5 0 0 1 0 7z"
          />
        </svg>
      </button>
      <section
        id="qute-newtab-settings-panel"
        aria-label="New tab settings"
        hidden
      >
        <header class="qute-newtab-settings-header">
          <h2>NEW TAB SETTINGS</h2>
          <button
            id="qute-newtab-settings-close"
            type="button"
            aria-label="Close settings"
            title="Close"
          >
            ×
          </button>
        </header>
        <div class="qute-newtab-setting-row">
          <label for="qute-newtab-show-frequent">Frequent sites</label>
          <input id="qute-newtab-show-frequent" type="checkbox" />
        </div>
        <div class="qute-newtab-setting-row qute-newtab-setting-sub">
          <label for="qute-newtab-frequent-limit">Items</label>
          <input
            id="qute-newtab-frequent-limit"
            type="number"
            min="1"
            max="30"
            step="1"
          />
        </div>
        <div class="qute-newtab-setting-row">
          <label for="qute-newtab-show-recent">Recently closed</label>
          <input id="qute-newtab-show-recent" type="checkbox" />
        </div>
        <div class="qute-newtab-setting-row qute-newtab-setting-sub">
          <label for="qute-newtab-recent-limit">Items</label>
          <input
            id="qute-newtab-recent-limit"
            type="number"
            min="1"
            max="30"
            step="1"
          />
        </div>
      </section>
    `;
    container.append(...template.children);
  }

  const form = document.getElementById("qute-newtab-form");
  const input = document.getElementById("qute-newtab-input");
  const list = document.getElementById("qute-recent-list");
  const empty = document.getElementById("qute-recent-empty");
  const frequentList = document.getElementById("qute-frequent-list");
  const frequentEmpty = document.getElementById("qute-frequent-empty");
  const frequentSection = document.getElementById("qute-frequent-sites");
  const recentSection = document.getElementById("qute-recently-closed");
  const settingsToggle = document.getElementById("qute-newtab-settings-toggle");
  const settingsPanel = document.getElementById("qute-newtab-settings-panel");
  const settingsClose = document.getElementById("qute-newtab-settings-close");
  const showFrequentInput = document.getElementById(
    "qute-newtab-show-frequent",
  );
  const frequentLimitInput = document.getElementById(
    "qute-newtab-frequent-limit",
  );
  const showRecentInput = document.getElementById("qute-newtab-show-recent");
  const recentLimitInput = document.getElementById("qute-newtab-recent-limit");

  const SETTINGS_KEY = "qute.newtab.settings";
  const MAX_ITEMS = 30;
  let dataRequestId = 0;
  const DEFAULT_SETTINGS = {
    showFrequent: true,
    frequentLimit: 9,
    showRecent: true,
    recentLimit: 9,
  };
  let settingsPanelOpen = false;

  function clampLimit(value, fallback) {
    const parsed = Number.parseInt(value, 10);
    if (!Number.isFinite(parsed)) {
      return fallback;
    }
    return Math.min(MAX_ITEMS, Math.max(1, parsed));
  }

  function loadSettings() {
    let stored = {};
    try {
      stored = JSON.parse(localStorage.getItem(SETTINGS_KEY) || "{}") || {};
    } catch (error) {
      console.error("qute newtab settings load:", error);
    }
    return {
      showFrequent: stored.showFrequent !== false,
      frequentLimit: clampLimit(
        stored.frequentLimit,
        DEFAULT_SETTINGS.frequentLimit,
      ),
      showRecent: stored.showRecent !== false,
      recentLimit: clampLimit(stored.recentLimit, DEFAULT_SETTINGS.recentLimit),
    };
  }

  const settings = loadSettings();

  function saveSettings() {
    try {
      localStorage.setItem(SETTINGS_KEY, JSON.stringify(settings));
    } catch (error) {
      console.error("qute newtab settings save:", error);
    }
  }

  function syncSettingsControls() {
    if (showFrequentInput) {
      showFrequentInput.checked = settings.showFrequent;
    }
    if (frequentLimitInput) {
      frequentLimitInput.value = String(settings.frequentLimit);
      frequentLimitInput.disabled = !settings.showFrequent;
    }
    if (showRecentInput) {
      showRecentInput.checked = settings.showRecent;
    }
    if (recentLimitInput) {
      recentLimitInput.value = String(settings.recentLimit);
      recentLimitInput.disabled = !settings.showRecent;
    }
  }

  function applySettings() {
    if (frequentSection) {
      frequentSection.hidden = !settings.showFrequent;
    }
    if (recentSection) {
      recentSection.hidden = !settings.showRecent;
    }
    syncSettingsControls();
    loadNewtabData();
  }

  function relativeTime(timestamp) {
    if (!timestamp) {
      return "";
    }
    const seconds = Math.max(0, Math.round((Date.now() - timestamp) / 1000));
    if (seconds < 60) {
      return `${seconds}s`;
    }
    const minutes = Math.round(seconds / 60);
    if (minutes < 60) {
      return `${minutes}m`;
    }
    const hours = Math.round(minutes / 60);
    if (hours < 24) {
      return `${hours}h`;
    }
    return `${Math.round(hours / 24)}d`;
  }

  function isIgnoredTab(tab) {
    const url = (tab?.url || "").trim();
    if (!url) {
      return true;
    }
    const lower = url.toLowerCase();
    return lower.startsWith("about:") || lower.startsWith("moz-extension:");
  }

  function sessionInfo(session) {
    if (session.tab) {
      const tab = session.tab;
      if (isIgnoredTab(tab)) {
        return null;
      }
      return {
        id: session.tab.sessionId,
        title: tab.title || tab.url || "Untitled tab",
        url: tab.url || "",
        urls: [tab.url || ""],
      };
    }
    if (session.window) {
      const tabs = session.window.tabs
        .filter((tab) => !isIgnoredTab(tab))
        .sort((a, b) => (b.lastAccessed || 0) - (a.lastAccessed || 0));
      if (!tabs.length) {
        return null;
      }
      const tab = tabs[0];
      const count = tabs.length;
      const base = tab.title || tab.url || "Window";
      const urls = tabs.map((item) => item.url || "").filter(Boolean);
      return {
        id: session.window.sessionId,
        title: count > 1 ? `${base} +${count - 1}` : base,
        url: urls[0] || "",
        urls,
      };
    }
    return null;
  }

  function itemUrls(item) {
    if (Array.isArray(item.urls) && item.urls.length) {
      return item.urls;
    }
    return item.url ? [item.url] : [];
  }

  async function openItemInCurrentTab(item) {
    const urls = itemUrls(item);
    if (!urls.length) {
      return;
    }
    for (const url of urls.slice(1)) {
      await tri.browserBg.tabs.create({ url, active: false });
    }
    await tri.excmds.open(urls[0]);
  }

  async function openItemInNewTabs(item) {
    for (const url of itemUrls(item)) {
      await tri.browserBg.tabs.create({ url, active: false });
    }
  }

  function makeSectionItem(item, trailingText) {
    const button = document.createElement("button");
    button.type = "button";
    button.className = "qute-recent-item";
    button.title = item.url ? `${item.title}\n${item.url}` : item.title;

    const dot = document.createElement("span");
    dot.className = "qute-recent-dot";

    const title = document.createElement("span");
    title.className = "qute-recent-title";
    title.textContent = item.title;

    const time = document.createElement("span");
    time.className = "qute-recent-time";
    time.textContent = trailingText;

    button.append(dot, title, time);
    button.addEventListener("click", async (event) => {
      if (event.button !== 0) {
        return;
      }
      event.preventDefault();
      try {
        await openItemInCurrentTab(item);
      } catch (error) {
        console.error("qute newtab open:", error);
      }
    });
    button.addEventListener("mousedown", (event) => {
      if (event.button === 1) {
        event.preventDefault();
      }
    });
    button.addEventListener("auxclick", async (event) => {
      if (event.button !== 1) {
        return;
      }
      event.preventDefault();
      try {
        await openItemInNewTabs(item);
      } catch (error) {
        console.error("qute newtab open in new tab:", error);
      }
    });
    return button;
  }

  async function loadRecentlyClosed(requestId) {
    try {
      const sessions = await tri.browserBg.sessions.getRecentlyClosed();
      if (requestId !== dataRequestId) {
        return;
      }
      const items = (sessions || [])
        .map((session) => {
          const info = sessionInfo(session);
          return info && info.id
            ? { ...info, lastModified: session.lastModified }
            : null;
        })
        .filter(Boolean)
        .slice(0, settings.recentLimit);

      list.replaceChildren();
      empty.hidden = items.length > 0;

      for (const item of items) {
        list.appendChild(
          makeSectionItem(item, relativeTime(item.lastModified)),
        );
      }
    } catch (error) {
      if (requestId !== dataRequestId) {
        return;
      }
      console.error("qute newtab recently closed:", error);
      empty.hidden = false;
    }
  }

  function siteInfo(site) {
    const url = (site?.url || "").trim();
    if (!url || isIgnoredTab({ url })) {
      return null;
    }
    return {
      title: site.title || url,
      url,
    };
  }

  async function loadFrequentSites(requestId) {
    try {
      const [topSites, history] = await Promise.all([
        tri.browserBg.topSites.get().catch(() => []),
        tri.browserBg.history
          .search({ text: "", maxResults: 1000, startTime: 0 })
          .catch(() => []),
      ]);
      if (requestId !== dataRequestId) {
        return;
      }
      const historyByUrl = new Map(
        (history || []).map((entry) => [entry.url, entry]),
      );
      const candidates = new Map();
      const addCandidate = (site) => {
        const info = siteInfo(site);
        if (!info) {
          return;
        }
        const entry = historyByUrl.get(info.url);
        const previous = candidates.get(info.url);
        candidates.set(info.url, {
          ...info,
          visits: Math.max(
            previous?.visits || 0,
            entry?.visitCount || site.visitCount || 0,
          ),
          lastVisitTime: Math.max(
            previous?.lastVisitTime || 0,
            entry?.lastVisitTime || site.lastVisitTime || 0,
          ),
        });
      };
      for (const site of topSites || []) {
        addCandidate(site);
      }
      for (const entry of history || []) {
        addCandidate(entry);
      }
      const items = [...candidates.values()].sort(
        (a, b) => b.visits - a.visits || b.lastVisitTime - a.lastVisitTime,
      );

      const visible = items.slice(0, settings.frequentLimit);
      frequentList.replaceChildren();
      frequentEmpty.hidden = visible.length > 0;

      for (const item of visible) {
        frequentList.appendChild(
          makeSectionItem(
            item,
            item.visits
              ? `${item.visits}\u00d7`
              : relativeTime(item.lastVisitTime),
          ),
        );
      }
    } catch (error) {
      if (requestId !== dataRequestId) {
        return;
      }
      console.error("qute newtab frequent sites:", error);
      frequentEmpty.hidden = false;
    }
  }

  function loadNewtabData() {
    dataRequestId += 1;
    const requestId = dataRequestId;
    if (settings.showFrequent) {
      loadFrequentSites(requestId);
    }
    if (settings.showRecent) {
      loadRecentlyClosed(requestId);
    }
  }

  function setSettingsPanelOpen(open) {
    if (!settingsToggle || !settingsPanel) {
      return;
    }
    settingsPanelOpen = open;
    settingsPanel.hidden = !open;
    settingsToggle.setAttribute("aria-expanded", open ? "true" : "false");
    if (open) {
      settingsToggle.classList.add("visible");
    }
  }

  function initSettings() {
    syncSettingsControls();

    if (settingsToggle && settingsPanel) {
      settingsToggle.addEventListener("click", (event) => {
        event.stopPropagation();
        setSettingsPanelOpen(!settingsPanelOpen);
      });
      settingsClose?.addEventListener("click", () => {
        setSettingsPanelOpen(false);
      });
      document.addEventListener("pointerdown", (event) => {
        if (!settingsPanelOpen) {
          return;
        }
        if (
          settingsPanel.contains(event.target) ||
          settingsToggle.contains(event.target)
        ) {
          return;
        }
        setSettingsPanelOpen(false);
      });
      document.addEventListener("keydown", (event) => {
        if (event.key === "Escape" && settingsPanelOpen) {
          setSettingsPanelOpen(false);
        }
      });
      document.addEventListener("pointermove", (event) => {
        if (settingsPanelOpen) {
          return;
        }
        const dx = window.innerWidth - event.clientX;
        const dy = event.clientY;
        const near = Math.hypot(dx, dy) <= 180;
        settingsToggle.classList.toggle("visible", near);
      });
      document.addEventListener("pointerleave", () => {
        if (!settingsPanelOpen) {
          settingsToggle.classList.remove("visible");
        }
      });
      settingsToggle.addEventListener("focus", () => {
        settingsToggle.classList.add("visible");
      });
      settingsToggle.addEventListener("blur", () => {
        if (!settingsPanelOpen) {
          settingsToggle.classList.remove("visible");
        }
      });
    }

    showFrequentInput?.addEventListener("change", () => {
      settings.showFrequent = showFrequentInput.checked;
      saveSettings();
      applySettings();
    });
    frequentLimitInput?.addEventListener("change", () => {
      settings.frequentLimit = clampLimit(
        frequentLimitInput.value,
        settings.frequentLimit,
      );
      frequentLimitInput.value = String(settings.frequentLimit);
      saveSettings();
      applySettings();
    });
    showRecentInput?.addEventListener("change", () => {
      settings.showRecent = showRecentInput.checked;
      saveSettings();
      applySettings();
    });
    recentLimitInput?.addEventListener("change", () => {
      settings.recentLimit = clampLimit(
        recentLimitInput.value,
        settings.recentLimit,
      );
      recentLimitInput.value = String(settings.recentLimit);
      saveSettings();
      applySettings();
    });
  }

  initSettings();
  applySettings();

  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    const value = input.value.trim();
    if (!value) {
      input.focus();
      return;
    }
    try {
      await tri.excmds.open(value);
    } catch (error) {
      console.error("qute newtab open:", error);
    }
  });

  input.addEventListener("keydown", (event) => {
    if (event.key === "Escape") {
      input.value = "";
      input.blur();
    }
  });

  window.addEventListener("pageshow", loadNewtabData);
}
