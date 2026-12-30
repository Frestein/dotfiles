# Imagus extension theme

Imagus is styled through its exported preferences file, not through Firefox
chrome CSS. Source state is `home/dot_config/imagus/config.json`; target is
`~/.config/imagus/config.json`. Follow the chezmoi skill for source-state
rules and never edit the deployed target.

After updating the source state, the user imports the JSON through Imagus
Options (menu next to Save → Import settings). Editing the dotfile alone does
not update the extension.

## Where the CSS is injected

- `hz.customCss` is injected into the popup shadow root after Imagus's own
  `content/styles.css` (`content.js` → `injectCss`). Style popup elements only
  through this field; page CSS cannot reach the shadow DOM.
- `hz.customCssOptions` is injected into the options page as author CSS
  (`options-init.js` / `options.js`). It styles the normal document, not a
  shadow root.

Do not move popup rules into `userContent.css` or options rules into
`customCss`.

## Options page and `userContent.css`

`userContent.css` has a generic `@-moz-document url-prefix("moz-extension://")`
block with user-origin `!important` rules (for example
`a { color: #83a598 !important; }`). User-origin `!important` beats author
`!important` from `customCssOptions`, so normal extension-page selectors cannot
override those colors.

- The Imagus options page has an explicit user-origin exception keyed by
  `#nav_menu`; its links use gruvbox `fg2` (`#d5c4a1`), matching the Activation
  label in Preferences. Keep that exception keyed to `html:has(#nav_menu)`.
- Keep the `#nav_menu > a` `-webkit-text-fill-color: var(--fg2) !important`
  fallback in `customCssOptions`: Firefox still honors `color` from a stale
  `userContent.css`, while `-webkit-text-fill-color` updates immediately after
  importing the config.
- `userContent.css` is read only when Firefox starts. After `chezmoi apply`, a
  full Firefox restart is required; reloading the options tab is not enough.

## Gallery layout invariant

Imagus calculates gallery dimensions in JavaScript, not from CSS. In
`content.js`:

- `GRID_SIZE = galleryGridSize + 8`
- container width/height are `n * GRID_SIZE + 16` for `n` columns/rows
  (clamped to viewport limits)
- `--gallery-grid-size` is set to `galleryGridSize` (currently 150px)

The current theme matches that formula:

```css
#imagus-gallery {
  gap: 8px;
  padding: 12px;
}
#imagus-gallery > * {
  width: var(--gallery-grid-size);
  height: var(--gallery-grid-size);
}
```

For `n` tiles across: `n * grid + (n - 1) * 8 + 2 * 12` equals
`n * (grid + 8) + 16`, so columns and rows fit without holes or wrapping.
Changing `padding`, `gap`, tile size, or adding popup padding independently
breaks this invariant. Re-derive the combination and verify multiple `n × h`
grids (for example 2×1, 4×3, 6×3) with padding equal on all four sides.

## Intentional hidden upstream UI

- Cursor hints are disabled on purpose: `#imagus-cursor` is hidden with
  `display: none !important` in `customCss`, and both `cursorHints` and
  `cursorHintsOnHovered` are false. Upstream reimplemented the cursor on
  `#imagus-cursor::after`; do not restyle or re-enable it after updates.
- The caption stays hidden in fullscreen through
  `#imagus-popup.fs #imagus-caption { display: none !important; }`. This is
  deliberate, not a missing style.
- Gallery hides the caption badge and the toolbar Save button via `:has()` on
  the visible `#imagus-gallery`. Video tiles use a 38% square badge with a
  smaller triangle; keep those relative to `--gallery-grid-size`.

## Toolbar placement

`#imagus-toolbar` sits flush with the popup's inner top-right corner using
`top: 0` and `right: 0`, with the popup's `1px` border forming the outer frame
and the toolbar's `border-left`/`border-bottom` drawing the inner divider. Do
not add a `-1px` offset to compensate for the border; in fullscreen the popup
border is removed and the same offsets keep the toolbar flush with the
viewport corner.

## Options-page Sieve markup and Ace popups

The Sieve rule name and action buttons live under
`#sieve_container > div > .rule-header`, and regex/code fields sit inside
`.regex-editor-field`. Keep the options selectors updated for this wrapper.

Ace's autocomplete popup (`.ace_autocomplete`) and its `#doc-tooltip` are
appended to `body`, outside `#sieve_container`. Style them in
`customCssOptions` with enough specificity or `!important` to beat Ace's
built-in light `autocompletion.css`.

## Loader

Style `#imagus-loader` as one SVG image containing the dark badge and the
five-arm spinner, with gray (`#808080`) spinner arms. Color changes use CSS
`filter` transitions on the same function list:

- loading: the `filter` maps the spinner arms to `fg1` (`#ebdbb2`);
- `R_load` error (`[style*="255, 204, 204"]`): maps arms to `bright_red`
  (`#fb4934`).

Do not swap `content` images or rely on SVG SMIL animations for the color
transition; CSS interpolates the matching `filter` lists reliably and repeats
on each state change. Rotation is a CSS `transform` animation around the
center of the badge, not an SVG `<animateTransform>`.
