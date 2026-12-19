---
name: Visual diff
description: >-
  Use when comparing a UI or visual change before and after an edit, or when
  the user asks for before/after screenshots, a visual diff, or screenshot
  comparison. Triggers include "до/после", "before/after", "visual diff",
  "визуальный diff", "сравни как выглядит", and "покажи изменение интерфейса".
---

# Visual diff

Verify visual changes locally using real captures from the same state. Do not
call provider image generation tools and do not upload screenshots to external
services.

## Workflow

1. **Define the comparison.** State what changed and which visual properties
   matter (layout, colors, typography, spacing, icons, theme). Decide how to
   capture both states with the same method, viewport/window size, theme,
   zoom, content, and starting state.
2. **Capture the baseline before editing** when possible. If a valid existing
   baseline or user-provided screenshot already shows the right before state,
   reuse it. Never fabricate a before screenshot or compare mismatched states.
3. **Capture the after state** using the same method and state after the
   change is rendered or applied. If the live UI cannot be captured from the
   session, ask the user for the screenshot instead of guessing.
4. **Store captures in a unique task directory** under `/tmp/opencode`, for
   example `mktemp -d "/tmp/opencode/visual-${OPENCODE_SESSION_ID:-agent}-XXXXXX"`,
   as `before.png` and `after.png`. Keep optional source files there too
   unless the user asks for a project path. See
   [references/capture.md](references/capture.md) for capture options.
5. **Compare objectively and visually.** Check dimensions and files, optionally
   create a side-by-side image and a difference image; see
   [references/compare.md](references/compare.md). Ignore dynamic regions or
   explain why a pixel diff is not meaningful.
6. **Present the result.** Embed the successful images using the global
   Markdown image rules, label them as before/after, mention paths and what
   was verified, and state any remaining visual assumptions. If the model
   cannot inspect the images, say so and let the user judge the preview.
7. **Clean up** the task directory when the captures are no longer needed.

## Boundaries

- Do not switch branches, stash another task's changes, or modify the running
  layout just to get a capture. Use an isolated worktree or the user's normal
  reload flow when needed.
- Do not capture unrelated windows, private content, or secrets; crop to the
  relevant region or redact the image.
- This skill verifies an implemented change; use `visual-examples` when
  generating new design proposals and `visual-diff` when comparing an existing
  state with a changed state.
