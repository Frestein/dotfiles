// Per-window chrome customizations for the qutebrowser-like Firefox theme.
(() => {
  "use strict";

  if (window.__quteFirefoxThemeLoaded) {
    return;
  }
  window.__quteFirefoxThemeLoaded = true;

  const { CustomizableUI } = ChromeUtils.importESModule(
    "moz-src:///browser/components/customizableui/CustomizableUI.sys.mjs",
  );

  const TOOLBAR_ID = "PersonalToolbar";
  const TOGGLE_ID = "qute-bookmarks-toggle";
  const CONTAINER_ID = "qute-tabs-row-right";
  const EXTENSIONS_ID = "qute-pinned-extensions";
  const EXTENSIONS_INNER_ID = "qute-pinned-extensions-inner";
  const EXTENSIONS_TOGGLE_ID = "qute-extensions-toggle";
  const ACTIONS_ID = "qute-tabs-row-actions";
  const BOOKMARKS_PREF = "browser.toolbars.bookmarks.visibility";
  const EXTENSIONS_COLLAPSED_PREF = "qute.theme.pinned-extensions.collapsed";
  const ACTION_IDS = ["downloads-button"];
  const EXTENSIONS_MENU_ID = "unified-extensions-button";
  const ERROR_URI_RE = /^about:(neterror|certerror|blocked|httpsonlyerror)/;
  const DEFAULT_TOOLTIP_STYLE = {
    appearance: "none",
    background: "#282828",
    color: "#bdae93",
    border: "1px solid #3c3836",
    "border-radius": "0",
    "box-shadow": "none",
    "-moz-window-shadow": "none",
    padding: "4px 6px",
    "font-family": '"Noto Sans", sans-serif',
    "font-size": "12px",
    "line-height": "1.4",
    "text-shadow": "none",
  };
  const injectedShadowSheets = new WeakSet();
  let sidebarSyncFrame = 0;
  let sidebarDocumentObserver = null;
  let observedSidebarDocument = null;
  const TAB_ROW_SHADOW_CSS = `
    :host([current]),
    :host([selected]) {
      background-color: #222222 !important;
      color: #b8bb26 !important;
    }
    :host([current]) #fxview-tab-row-main,
    :host([current]) #fxview-tab-row-main:hover,
    :host([selected]) #fxview-tab-row-main,
    :host([selected]) #fxview-tab-row-main:hover {
      background-color: #222222 !important;
      color: #b8bb26 !important;
    }
    :host([current]) .fxview-tab-row-button::part(button),
    :host([selected]) .fxview-tab-row-button::part(button) {
      background-color: transparent !important;
      color: #b8bb26 !important;
    }
    :host([current]) .fxview-tab-row-button::part(button):hover,
    :host([current]) .fxview-tab-row-button::part(button):active,
    :host([selected]) .fxview-tab-row-button::part(button):hover,
    :host([selected]) .fxview-tab-row-button::part(button):active {
      background-color: #222222 !important;
      color: #b8bb26 !important;
    }
  `;
  const TAB_LIST_SHADOW_CSS = `
    sidebar-tab-row[current],
    sidebar-tab-row[selected] {
      background-color: #222222 !important;
      color: #b8bb26 !important;
    }
  `;
  const OPENTABS_SHADOW_CSS = `
    .pinned-tabs moz-button.selected::part(button) {
      background-color: #222222 !important;
      color: #b8bb26 !important;
    }
  `;
  const SIDEBAR_MAIN_SHADOW_CSS = `
    moz-button::part(button) {
      --button-icon-fill: currentColor !important;
    }
  `;

  function syncTabError(tab) {
    if (!tab || !tab.linkedBrowser) {
      return;
    }
    // The browser's currentURI stays at the failed URL for error pages; the
    // documentURI is the actual about:neterror/certerror/blocked page.
    const browser = tab.linkedBrowser;
    const uri = browser.documentURI?.spec || browser.currentURI?.spec || "";
    if (ERROR_URI_RE.test(uri)) {
      tab.setAttribute("qute-error", "true");
    } else {
      tab.removeAttribute("qute-error");
    }
  }

  function syncTabErrors() {
    const browser = window.gBrowser;
    if (!browser) {
      return;
    }
    for (const tab of browser.tabs) {
      syncTabError(tab);
    }
  }

  function syncDefaultTooltipStyle() {
    if (typeof InspectorUtils === "undefined") {
      return;
    }
    let children;
    try {
      children = InspectorUtils.getChildrenForNode(
        document.documentElement,
        true,
        false,
      );
    } catch {
      return;
    }
    for (const child of children) {
      if (child.localName !== "tooltip" || !child.hasAttribute("default")) {
        continue;
      }
      for (const [property, value] of Object.entries(DEFAULT_TOOLTIP_STYLE)) {
        child.style.setProperty(property, value, "important");
      }
    }
  }

  function disableTabSizingLock(tabContainer) {
    if (!tabContainer || tabContainer.__quteNoTabSizingLock) {
      return;
    }
    tabContainer.__quteNoTabSizingLock = true;
    tabContainer._lockTabSizing = function () {
      this._unlockTabSizing();
    };
  }

  function syncTabLabels() {
    const browser = window.gBrowser;
    if (!browser) {
      return;
    }
    const tabContainer = browser.tabContainer;
    const tabs = Array.from(browser.tabs).filter(
      (tab) => !tab.hidden && !tab.closing,
    );
    let pinnedCount = 0;
    tabs.forEach((tab, index) => {
      if (tab.pinned) {
        pinnedCount += 1;
      }
      const isEven = index % 2 === 1;
      if (tab.hasAttribute("qute-even") !== isEven) {
        if (isEven) {
          tab.setAttribute("qute-even", "true");
        } else {
          tab.removeAttribute("qute-even");
        }
      }
      const label = tab.querySelector(".tab-label");
      if (!label) {
        return;
      }
      const audio = tab.hasAttribute("muted")
        ? "[M] "
        : tab.hasAttribute("soundplaying")
          ? "[A] "
          : "";
      const text = `${audio}${index + 1}: ${tab.label || ""}`;
      if (label.textContent !== text) {
        label.textContent = text;
      }
    });

    if (!tabContainer) {
      return;
    }
    const unpinnedCount = tabs.length - pinnedCount;
    tabContainer.style.setProperty("--qute-pinned-tabs", String(pinnedCount));
    tabContainer.style.setProperty(
      "--qute-unpinned-tabs",
      String(unpinnedCount),
    );
    // The flex attribute on the tab scrollboxes overrides CSS flex-grow; drop
    // it so the per-container grow factors above can divide the tab strip.
    for (const id of ["pinned-tabs-container", "tabbrowser-arrowscrollbox"]) {
      document.getElementById(id)?.removeAttribute("flex");
    }
  }

  function isStylusDocument(doc) {
    return doc?.documentElement?.id === "stylus";
  }

  function shadowCssForHost(host) {
    switch (host.localName) {
      case "sidebar-tab-row":
        return TAB_ROW_SHADOW_CSS;
      case "sidebar-tab-list":
        return TAB_LIST_SHADOW_CSS;
      case "sidebar-opentabs":
        return OPENTABS_SHADOW_CSS;
      case "sidebar-main":
      case "panel":
        if (
          host.localName === "sidebar-main" ||
          host.id === "sidebar-tools-overflow"
        ) {
          return SIDEBAR_MAIN_SHADOW_CSS;
        }
        return "";
      default:
        return "";
    }
  }

  function ensureShadowStyle(host, shadowRoot) {
    const css = shadowCssForHost(host);
    if (!css) {
      return;
    }
    const currentSheets = shadowRoot.adoptedStyleSheets || [];
    const alreadyInjected = currentSheets.some((sheet) =>
      injectedShadowSheets.has(sheet),
    );
    if (alreadyInjected) {
      return;
    }
    try {
      const Sheet =
        host.ownerDocument.defaultView?.CSSStyleSheet || CSSStyleSheet;
      const sheet = new Sheet();
      sheet.replaceSync(css);
      shadowRoot.adoptedStyleSheets = [...currentSheets, sheet];
      injectedShadowSheets.add(sheet);
    } catch (error) {
      console.error("qute-firefox: sidebar shadow style failed", error);
    }
  }

  function injectShadowStyle(root) {
    for (const element of root.querySelectorAll("*")) {
      const shadowRoot = element.shadowRoot;
      if (!shadowRoot) {
        continue;
      }
      ensureShadowStyle(element, shadowRoot);
      injectShadowStyle(shadowRoot);
    }
  }

  function scheduleSidebarSync() {
    if (sidebarSyncFrame) {
      return;
    }
    sidebarSyncFrame = window.requestAnimationFrame(() => {
      sidebarSyncFrame = 0;
      syncSidebarShadowStyles();
    });
  }

  function updateSidebarDocumentObserver() {
    let sidebarDocument = null;
    try {
      sidebarDocument =
        window.SidebarController?.browser?.contentDocument ||
        document.getElementById("sidebar")?.contentDocument ||
        null;
    } catch {
      // The sidebar browser can be between documents.
    }
    if (sidebarDocument === observedSidebarDocument) {
      return;
    }
    sidebarDocumentObserver?.disconnect();
    observedSidebarDocument = sidebarDocument;
    sidebarDocumentObserver = null;
    if (sidebarDocument && !isStylusDocument(sidebarDocument)) {
      sidebarDocumentObserver = new MutationObserver(scheduleSidebarSync);
      sidebarDocumentObserver.observe(
        sidebarDocument.documentElement || sidebarDocument,
        { childList: true, subtree: true },
      );
    }
  }

  function disconnectSidebarObservers() {
    sidebarDocumentObserver?.disconnect();
    sidebarDocumentObserver = null;
    observedSidebarDocument = null;
    if (sidebarSyncFrame) {
      window.cancelAnimationFrame(sidebarSyncFrame);
      sidebarSyncFrame = 0;
    }
  }

  function syncSidebarShadowStyles() {
    updateSidebarDocumentObserver();
    const roots = new Set();
    const sidebarBrowser = window.SidebarController?.browser;
    for (const browser of [
      sidebarBrowser,
      document.getElementById("sidebar"),
    ]) {
      try {
        if (browser?.contentDocument) {
          roots.add(browser.contentDocument);
        }
      } catch {
        // The sidebar browser can be between documents.
      }
    }
    for (const root of roots) {
      if (!isStylusDocument(root)) {
        injectShadowStyle(root);
      }
    }
    for (const host of [
      document.querySelector("sidebar-main"),
      document.getElementById("sidebar-tools-overflow"),
    ]) {
      if (host?.shadowRoot) {
        ensureShadowStyle(host, host.shadowRoot);
      }
    }
  }

  function handleTabWheel(event) {
    if (
      event.defaultPrevented ||
      event.ctrlKey ||
      event.altKey ||
      event.metaKey ||
      event.deltaY === 0
    ) {
      return;
    }
    const target = event.target;
    if (
      target instanceof Element &&
      target.closest(
        "#qute-tabs-row-right, .titlebar-buttonbox-container, .titlebar-button",
      )
    ) {
      return;
    }
    const browser = window.gBrowser;
    if (!browser) {
      return;
    }
    const tabs = Array.from(browser.tabs).filter(
      (tab) => !tab.hidden && !tab.closing,
    );
    if (tabs.length < 2) {
      return;
    }
    const index = tabs.indexOf(browser.selectedTab);
    if (index === -1) {
      return;
    }
    const step = event.deltaY > 0 ? 1 : -1;
    const nextIndex = Math.max(0, Math.min(tabs.length - 1, index + step));
    if (nextIndex !== index) {
      browser.selectedTab = tabs[nextIndex];
    }
    event.preventDefault();
    event.stopPropagation();
  }

  function getToolbar() {
    return document.getElementById(TOOLBAR_ID);
  }

  function syncBookmarksToggle() {
    const button = document.getElementById(TOGGLE_ID);
    const toolbar = getToolbar();
    if (!button || !toolbar) {
      return;
    }
    const visible = !toolbar.collapsed && !toolbar.hidden;
    button.setAttribute("qute-visible", visible ? "true" : "false");
  }

  function toggleBookmarksToolbar() {
    const toolbar = getToolbar();
    if (!toolbar) {
      return;
    }
    const nextState = toolbar.collapsed ? "always" : "never";
    Services.prefs.setCharPref(BOOKMARKS_PREF, nextState);
    CustomizableUI.setToolbarVisibility(TOOLBAR_ID, nextState, false);
    syncBookmarksToggle();
  }

  function syncExtensionsToggle() {
    const extensions = document.getElementById(EXTENSIONS_ID);
    const button = document.getElementById(EXTENSIONS_TOGGLE_ID);
    if (!extensions || !button) {
      return;
    }
    const collapsed = Services.prefs.getBoolPref(
      EXTENSIONS_COLLAPSED_PREF,
      false,
    );
    extensions.toggleAttribute("qute-collapsed", collapsed);
    button.setAttribute("qute-collapsed", collapsed ? "true" : "false");
    button.setAttribute(
      "tooltiptext",
      collapsed ? "Show pinned extensions" : "Hide pinned extensions",
    );
  }

  function createExtensionsToggle() {
    const button = document.createXULElement("toolbarbutton");
    button.id = EXTENSIONS_TOGGLE_ID;
    button.classList.add("toolbarbutton-1", "qute-toolbarbutton");
    button.setAttribute("aria-label", "Toggle pinned extensions");
    button.setAttribute("tooltiptext", "Hide pinned extensions");
    button.addEventListener("command", (event) => {
      event.preventDefault();
      event.stopPropagation();
      const collapsed = Services.prefs.getBoolPref(
        EXTENSIONS_COLLAPSED_PREF,
        false,
      );
      Services.prefs.setBoolPref(EXTENSIONS_COLLAPSED_PREF, !collapsed);
      syncExtensionsToggle();
    });
    return button;
  }

  function createBookmarksToggle() {
    const button = document.createXULElement("toolbarbutton");
    button.id = TOGGLE_ID;
    button.classList.add("toolbarbutton-1", "qute-toolbarbutton");
    button.setAttribute("aria-label", "Bookmarks toolbar");
    button.setAttribute("tooltiptext", "Bookmarks toolbar (Ctrl+Shift+B)");
    button.addEventListener("command", (event) => {
      event.preventDefault();
      event.stopPropagation();
      toggleBookmarksToolbar();
    });
    return button;
  }

  function ensureContainer() {
    let container = document.getElementById(CONTAINER_ID);
    if (container) {
      return container;
    }

    const buttonBox = document.querySelector(
      "#TabsToolbar .titlebar-buttonbox-container",
    );
    if (!buttonBox) {
      return null;
    }

    container = document.createXULElement("hbox");
    container.id = CONTAINER_ID;
    container.setAttribute("align", "center");

    const extensions = document.createXULElement("hbox");
    extensions.id = EXTENSIONS_ID;
    extensions.setAttribute("align", "center");

    const extensionsInner = document.createXULElement("hbox");
    extensionsInner.id = EXTENSIONS_INNER_ID;
    extensionsInner.setAttribute("align", "center");
    extensions.appendChild(extensionsInner);

    const actions = document.createXULElement("hbox");
    actions.id = ACTIONS_ID;
    actions.setAttribute("align", "center");

    container.append(
      extensions,
      createExtensionsToggle(),
      actions,
      createBookmarksToggle(),
    );
    buttonBox.parentNode.insertBefore(container, buttonBox);
    return container;
  }

  function isPinnedExtension(node) {
    return (
      node &&
      node.nodeType === Node.ELEMENT_NODE &&
      (node.hasAttribute("data-extensionid") ||
        (node.getAttribute("widget-id") || "").endsWith("-browser-action"))
    );
  }

  function getExtensionsInner(extensions) {
    if (!extensions) {
      return null;
    }
    let inner = document.getElementById(EXTENSIONS_INNER_ID);
    if (!inner) {
      inner = document.createXULElement("hbox");
      inner.id = EXTENSIONS_INNER_ID;
      inner.setAttribute("align", "center");
      extensions.appendChild(inner);
    }
    return inner;
  }

  function moveActionButtons() {
    const actions = document.getElementById(ACTIONS_ID);
    const extensions = document.getElementById(EXTENSIONS_ID);
    const extensionsInner = getExtensionsInner(extensions);
    if (!actions || !extensions || !extensionsInner) {
      return;
    }

    const extensionsMenu = document.getElementById(EXTENSIONS_MENU_ID);
    if (extensionsMenu) {
      // Keep the extensions menu as the rightmost item of the collapsible
      // pinned-extension group.
      extensionsInner.appendChild(extensionsMenu);
    }

    for (const id of ACTION_IDS) {
      const button = document.getElementById(id);
      if (!button) {
        continue;
      }
      if (button.parentNode !== actions) {
        actions.appendChild(button);
      }
    }
  }

  function movePinnedExtensions() {
    const extensions = document.getElementById(EXTENSIONS_ID);
    const extensionsInner = getExtensionsInner(extensions);
    const target = document.getElementById("nav-bar-customization-target");
    if (!extensions || !extensionsInner || !target) {
      return;
    }

    for (const child of Array.from(target.children)) {
      if (!isPinnedExtension(child)) {
        continue;
      }
      if (child.parentNode !== extensionsInner) {
        extensionsInner.appendChild(child);
      }
    }
  }

  function moveChromeButtons() {
    movePinnedExtensions();
    moveActionButtons();
  }

  function initWindow() {
    const container = ensureContainer();
    if (!container) {
      return;
    }

    syncDefaultTooltipStyle();
    const initialTooltipStyleTimer = window.setTimeout(
      syncDefaultTooltipStyle,
      0,
    );
    document.addEventListener("popupshowing", syncDefaultTooltipStyle, true);

    moveChromeButtons();
    syncExtensionsToggle();
    syncBookmarksToggle();
    syncTabErrors();
    syncTabLabels();

    const tabContainer = window.gBrowser.tabContainer;
    disableTabSizingLock(tabContainer);
    const onTabChange = (event) => {
      const tab = event.target;
      if (tab && tab.localName === "tab") {
        syncTabError(tab);
        // Error pages can commit just after the last tab attribute change.
        window.setTimeout(() => syncTabError(tab), 0);
      }
      syncTabLabels();
      window.setTimeout(syncTabLabels, 0);
    };
    const tabEvents = [
      "TabAttrModified",
      "TabOpen",
      "TabSelect",
      "SSTabRestored",
      "TabMove",
      "TabClose",
      "TabPinned",
      "TabUnpinned",
    ];
    for (const name of tabEvents) {
      tabContainer.addEventListener(name, onTabChange);
    }

    // Closing tabs are removed after their width transition finishes; make
    // sure the flex counts and numbering update when the DOM actually changes.
    const tabsObserver = new MutationObserver(() => {
      syncTabLabels();
    });
    for (const id of ["pinned-tabs-container", "tabbrowser-arrowscrollbox"]) {
      const container = document.getElementById(id);
      if (container) {
        tabsObserver.observe(container, { childList: true });
      }
    }

    const toolbar = getToolbar();
    const target = document.getElementById("nav-bar-customization-target");
    if (!target) {
      return;
    }

    const tabsToolbar = document.getElementById("TabsToolbar");
    if (tabsToolbar) {
      tabsToolbar.addEventListener("wheel", handleTabWheel, {
        capture: true,
        passive: false,
      });
    }

    syncSidebarShadowStyles();
    const sidebarBrowsers = new Set(
      [
        window.SidebarController?.browser,
        document.getElementById("sidebar"),
      ].filter(Boolean),
    );
    const onSidebarLoad = () => {
      updateSidebarDocumentObserver();
      scheduleSidebarSync();
    };
    for (const browser of sidebarBrowsers) {
      browser.addEventListener("load", onSidebarLoad, true);
    }
    const sidebarChromeObserver = new MutationObserver(scheduleSidebarSync);
    for (const element of [
      document.getElementById("sidebar-container"),
      document.getElementById("sidebar-box"),
      document.querySelector("sidebar-main"),
      document.getElementById("sidebar-tools-overflow"),
    ]) {
      if (element) {
        sidebarChromeObserver.observe(element, { attributes: true });
      }
    }
    const onPopupShowing = () => scheduleSidebarSync();
    document.addEventListener("popupshowing", onPopupShowing, true);
    const sidebarInitialSyncTimer = window.setTimeout(scheduleSidebarSync, 500);

    const targetObserver = new MutationObserver(() => {
      moveChromeButtons();
      syncExtensionsToggle();
      syncBookmarksToggle();
    });
    targetObserver.observe(target, { childList: true });

    const toolbarObserver = new MutationObserver(syncBookmarksToggle);
    if (toolbar) {
      toolbarObserver.observe(toolbar, {
        attributes: true,
        attributeFilter: ["collapsed", "hidden"],
      });
    }

    const prefObserver = {
      observe() {
        syncExtensionsToggle();
        syncBookmarksToggle();
      },
    };
    Services.prefs.addObserver(BOOKMARKS_PREF, prefObserver);
    Services.prefs.addObserver(EXTENSIONS_COLLAPSED_PREF, prefObserver);

    const onCustomization = () => {
      moveChromeButtons();
      syncExtensionsToggle();
      syncBookmarksToggle();
    };
    window.addEventListener("aftercustomization", onCustomization);

    window.addEventListener(
      "unload",
      () => {
        targetObserver.disconnect();
        toolbarObserver.disconnect();
        tabsObserver.disconnect();
        sidebarChromeObserver.disconnect();
        disconnectSidebarObservers();
        window.clearTimeout(initialTooltipStyleTimer);
        window.clearTimeout(sidebarInitialSyncTimer);
        for (const browser of sidebarBrowsers) {
          browser.removeEventListener("load", onSidebarLoad, true);
        }
        document.removeEventListener(
          "popupshowing",
          syncDefaultTooltipStyle,
          true,
        );
        document.removeEventListener("popupshowing", onPopupShowing, true);
        if (tabsToolbar) {
          tabsToolbar.removeEventListener("wheel", handleTabWheel, {
            capture: true,
          });
        }
        for (const name of tabEvents) {
          tabContainer.removeEventListener(name, onTabChange);
        }
        Services.prefs.removeObserver(BOOKMARKS_PREF, prefObserver);
        Services.prefs.removeObserver(EXTENSIONS_COLLAPSED_PREF, prefObserver);
        window.removeEventListener("aftercustomization", onCustomization);
      },
      { once: true },
    );
  }

  if (document.readyState === "complete") {
    initWindow();
  } else {
    window.addEventListener("load", initWindow, { once: true });
  }
})();
