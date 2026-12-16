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
  const form = document.getElementById("qute-newtab-form");
  const input = document.getElementById("qute-newtab-input");
  const list = document.getElementById("qute-recent-list");
  const empty = document.getElementById("qute-recent-empty");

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
      return {
        id: session.window.sessionId,
        title: count > 1 ? `${base} +${count - 1}` : base,
        url: tab.url || "",
      };
    }
    return null;
  }

  async function loadRecentlyClosed() {
    try {
      const sessions = await tri.browserBg.sessions.getRecentlyClosed();
      const items = (sessions || [])
        .map((session) => {
          const info = sessionInfo(session);
          return info && info.id
            ? { ...info, lastModified: session.lastModified }
            : null;
        })
        .filter(Boolean)
        .slice(0, 6);

      list.replaceChildren();
      empty.hidden = items.length > 0;

      for (const item of items) {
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
        time.textContent = relativeTime(item.lastModified);

        button.append(dot, title, time);
        button.addEventListener("click", async () => {
          button.disabled = true;
          try {
            await tri.browserBg.sessions.restore(item.id);
          } catch (error) {
            console.error("qute newtab restore:", error);
            button.disabled = false;
          }
        });
        list.appendChild(button);
      }
    } catch (error) {
      console.error("qute newtab recently closed:", error);
      empty.hidden = false;
    }
  }

  loadRecentlyClosed();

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

  window.addEventListener("pageshow", loadRecentlyClosed);
}
