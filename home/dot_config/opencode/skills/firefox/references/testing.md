# Headless Firefox testing

Use this recipe to test the Firefox theme, AutoConfig `window.js`, Tridactyl
integration and extension pages without touching the real profile.

## Harness setup

- Create a temporary directory with `home/`, `profile/` and a local HTTP
  document root. Copy:
  - `userChrome.css` and `userContent.css` to `<profile>/chrome/`;
  - `user.js` to `<profile>/user.js`;
  - `home/dot_config/firefox-autoconfig/` to `<home>/.config/firefox-autoconfig/`;
  - `tridactylrc`, `commandline-layout.js`, `open-completion.js`,
    `delete-completion.js` and `newtab.*` to `<home>/.config/tridactyl/`.
- Append test-only prefs to `<profile>/user.js`:
  - `marionette.port = 2829`
  - `toolkit.legacyUserProfileCustomizations.stylesheets = true`
  - `browser.shell.checkDefaultBrowser = false`
  - `browser.startup.page = 0`
  - `browser.newtabpage.enabled = false`
- For Tridactyl's native messenger, copy `native_main.py` to
  `<home>/.local/share/tridactyl/native_main.py`, make it executable, and write
  `<home>/.mozilla/native-messaging-hosts/tridactyl.json` pointing at that
  script. The extension must be installed temporarily with
  `AddonManager.installTemporaryAddon()`.
- Launch Firefox with environment `HOME=<home>`, `XDG_CONFIG_HOME=<home>/.config`,
  `MOZ_HEADLESS=1`, `MOZ_REMOTE_ALLOW_SYSTEM_ACCESS=1` and arguments
  `firefox --headless --marionette --no-remote --profile <profile> <url>`.
  `XDG_CONFIG_HOME` is required: without it the native messenger resolves
  `js -r` from the real user config instead of the temporary copy.
- Start fixtures with `python3 -m http.server 8765 --bind 127.0.0.1 --directory
<document-root>` and use local `http://127.0.0.1:8765/...` URLs. Do not rely
  on external network pages.
- Run one Firefox test process at a time. Marionette uses fixed port 2829;
  terminate Firefox and the HTTP server in a `finally` block and use unique
  temporary directories.

For a temporary Tridactyl config, replace `colors gruvbox-dark` and
`source_quiet ...searchengines` in the copied rc with:
`jsb tri.config.set("customthemes", "gruvbox-dark", "<css>")`,
`set theme gruvbox-dark`, and set `keyboardlayoutforce false` so synthetic key
events resolve predictably. Source the rc from Tridactyl after startup, then
reload the page so `DocStart` autocmds run against the copied files.

## Marionette recipes

Use the Marionette WebDriver protocol over its socket on port 2829. Typical
calls:

```python
m.send("WebDriver:NewSession", {"capabilities": {}})
m.send("Marionette:SetContext", {"value": "chrome"})  # or "content"
m.send("WebDriver:ExecuteScript", {
    "script": "return Boolean(gBrowser);",
    "args": [],
    "awaitPromise": True,
})
m.send("WebDriver:PerformActions", {"actions": [{"type": "key", "id": "keyboard", "actions": [
    {"type": "keyDown", "value": "\ue009"},
    {"type": "keyDown", "value": "\ue007"},
    {"type": "keyUp", "value": "\ue007"},
    {"type": "keyUp", "value": "\ue009"},
]}]})  # Ctrl-Return
```

- Set `awaitPromise` for async scripts such as `PlacesUtils` inserts.
- `chrome` context exposes `gBrowser`, `Services`, `SidebarController`,
  `CustomizableUI`, `InspectorUtils` and AddonManager; use `content` for page
  DOM.
- Switch into the Tridactyl command line with `WebDriver:SwitchToFrame` using
  `WebDriver:FindElement` on `#cmdline_iframe`, then evaluate its
  `#tridactyl-input` and `#completions`. Switch back to the parent frame after
  each inspection.
- Useful key values: `\ue00c` Escape, `\ue004` Tab, `\ue007` Return,
  `\ue009` Ctrl. For sub-20ms Escape timing, send key actions without the usual
  20ms helper delay.
- Resize with `WebDriver:SetWindowRect`; compare against `window.innerHeight`
  (browser chrome makes it smaller than the requested outer height).

## Fixtures and example data

- Seed completion history in `chrome` context:
  `PlacesUtils.history.insert({url, title, visits: [{date: new Date()}]})`.
- Open test tabs with `gBrowser.addTab(url, {triggeringPrincipal:
Services.scriptSecurityManager.getSystemPrincipal()})`.
- For New Tab isolation, open a local HTTP page and execute `newtab.js` with a
  `window.tri` stub exposing `native.getrcpath/read`, `browserBg.topSites`,
  `history.search`, `sessions.getRecentlyClosed`, `tabs.create`, and
  `excmds.open`. Remember that `localStorage` throws on `about:blank`; test
  settings persistence on an HTTP or real extension page. UI setting changes
  reload data asynchronously, so wait briefly before asserting list lengths.
- Build a small temporary extension XPI with MV2 manifest, a fixed
  `browser_specific_settings.gecko.id` and optional `sidebar_action`. Install
  with `AddonManager.installTemporaryAddon`, get its hostname with
  `WebExtensionPolicy.getByID(addon.id).mozExtensionHostname`, and navigate to
  `moz-extension://<host>/<page>`.
- To test Stylus exclusion, install the real Stylus XPI and open both
  `options.html?sidebar` (`html#stylus`, `body#stylus-options`) and
  `sidepanel.html` (`body#stylus-sidepanel`). Verify the qute extension
  variables (`--background-color-canvas`, `--text-color`) are not applied,
  background/color stay Stylus-controlled, and `scrollbar-color` is `auto`.

## Scenario checks

- Command line: open `o`/`O` with seeded history, confirm
  `data-qute-pending` hides the iframe before candidates, candidates stay
  visible, iframe height is at most half of `window.innerHeight`, and both
  normal/small/tiny resize and reopen remain capped. Send Escape 1–60ms after
  `o`/`O`/`:` and assert the iframe ends hidden and cleared.
- `Ctrl-Return`: focus a completion with Tab (the preview bind uses
  `fillcmdline_nofocus`), then send Ctrl-Return. For `tabopen` assert a new
  background tab is created, the original tab remains selected, and the command
  line stays open; for `open` assert current-tab navigation and no extra tab.
- Tab closing: call `gBrowser.removeTab(tab, {animate: true})`, listen for
  `transitionend` with `propertyName === "max-width"`, and assert
  `gBrowser._removingTabs.size === 0` and the tab leaves `gBrowser.tabs`
  promptly. Repeat rapid closes without waiting for the 3-second fallback and
  verify remaining tabs keep equal width.
- Toolbar/sidebar: change bookmark visibility with `Services.prefs` and
  `CustomizableUI.setToolbarVisibility`, sample widths/opacity with
  `requestAnimationFrame`, and check sidebar motion custom properties after
  setting `sessionrestored`. For sidebar shadow styles, inspect the sidebar
  content document and its shadow-root `adoptedStyleSheets`; extension sidebars
  are wrapped in `chrome://browser/content/webext-panels.xhtml`.
- Tooltip/scrollbar checks: inspect computed style of chrome tooltips and the
  anonymous default tooltip children via `InspectorUtils.getChildrenForNode`;
  verify `#completions` and page scrollbar computed colors/widths and that
  `pointer-events` keeps the 6px completion scrollbar stable.
