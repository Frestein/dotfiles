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
  const EXTENSIONS_TOGGLE_ID = "qute-extensions-toggle";
  const ACTIONS_ID = "qute-tabs-row-actions";
  const BOOKMARKS_PREF = "browser.toolbars.bookmarks.visibility";
  const EXTENSIONS_COLLAPSED_PREF = "qute.theme.pinned-extensions.collapsed";
  const ACTION_IDS = ["downloads-button", "sidebar-button"];
  const EXTENSIONS_MENU_ID = "unified-extensions-button";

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

  function moveActionButtons() {
    const actions = document.getElementById(ACTIONS_ID);
    const extensions = document.getElementById(EXTENSIONS_ID);
    if (!actions || !extensions) {
      return;
    }

    const extensionsMenu = document.getElementById(EXTENSIONS_MENU_ID);
    if (extensionsMenu) {
      // Keep the extensions menu as the rightmost item of the collapsible
      // pinned-extension group.
      extensions.appendChild(extensionsMenu);
    }

    for (const id of ACTION_IDS) {
      const button = document.getElementById(id);
      if (!button) {
        continue;
      }
      if (id === "sidebar-button") {
        button.removeAttribute("hidden");
      }
      if (button.parentNode !== actions) {
        actions.appendChild(button);
      }
    }
  }

  function movePinnedExtensions() {
    const extensions = document.getElementById(EXTENSIONS_ID);
    const target = document.getElementById("nav-bar-customization-target");
    if (!extensions || !target) {
      return;
    }

    for (const child of Array.from(target.children)) {
      if (!isPinnedExtension(child)) {
        continue;
      }
      if (child.parentNode !== extensions) {
        extensions.appendChild(child);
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

    moveChromeButtons();
    syncExtensionsToggle();
    syncBookmarksToggle();

    const toolbar = getToolbar();
    const target = document.getElementById("nav-bar-customization-target");
    if (!target) {
      return;
    }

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
