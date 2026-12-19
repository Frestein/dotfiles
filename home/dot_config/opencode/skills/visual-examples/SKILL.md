---
name: Visual examples
description: >-
  Use when the user asks for design examples, mockups, visual variants,
  diagrams, or local image generation. Triggers include "визуальные примеры",
  "примеры дизайна", "сгенерируй примеры", "макет", "mockup", "варианты
  оформления", and "нарисуй схему".
---

# Visual examples

Create visual examples locally from real project context. Do not call
provider `generate_image` or `generate_video` tools.

## Ground the work in reality

1. Inspect the actual source of truth before drawing: existing theme and
   design tokens, CSS variables, color palette, typography and font files,
   spacing, component styles, assets, real content and data, screenshots, and
   the running UI when available.
2. Use the real values found. Do not invent colors, fonts, copy, numbers, or
   layout conventions.
3. If needed details are missing or unclear, research them first: read more
   of the repository, run the app or dev server, inspect the rendered page
   with local tools, or fetch the referenced external source. State any
   remaining assumptions before generating an approximation.

## Generate locally

Choose the simplest reliable renderer available in the environment:

- UI, layout, cards, and typography examples: HTML/CSS or SVG rendered to PNG
  through a local renderer such as a headless browser or `rsvg-convert`.
- Icons, logos, and vector illustrations: hand-written SVG converted with
  `rsvg-convert` or ImageMagick; keep the SVG source alongside the preview.
- Charts and data visuals: matplotlib, gnuplot, or another local plotting
  tool driven by actual project data, never invented numbers.
- Diagrams: use existing local skills such as `d2`, `mermaid`, `plantuml`,
  `matplotlib`, or `gnuplot` when they fit.

For multiple variants, keep shared real tokens/content and vary a small
number of explicit dimensions (layout, palette, typography, density). Create a
unique task directory under `/tmp/opencode`, for example
`mktemp -d "/tmp/opencode/visual-${OPENCODE_SESSION_ID:-agent}-XXXXXX"`, and
save source files and rendered PNGs there unless the user asks for a project
path. Remove the directory when the previews are no longer needed.

## Verify and present

- Check the renderer exit status, output file existence, and image
  dimensions (`magick identify` or equivalent). Sample colors/fonts or
  compare expected values when useful.
- If a render fails, report the failed step and fall back to a simpler local
  format instead of stopping or invoking a provider tool.
- If the model cannot visually inspect the result, say so instead of claiming
  visual accuracy without evidence; let the user review the inline preview.
- Embed successful images as standalone Markdown images on their own line,
  with concise alt text in the user's language, and mention the source file
  path so variants can be adjusted.
