# Comparing before and after images

## Basic checks

Run local checks on the pair before presenting it:

```sh
magick identify before.png after.png
```

If the images have the same dimensions, optional local artifacts can help the
user see the change:

```sh
magick before.png after.png +append side-by-side.png
magick compare -metric AE before.png after.png diff.png 2>&1 || true
```

`+append` places the images left to right; `-append` stacks them vertically.
For a difference visualization, ImageMagick `compare` or a difference
composite can highlight changed pixels. Report the metric only when it is
useful; antialiasing, animation, timestamps, and dynamic content can produce
noise.

If only part of the image matters, crop both images to the same region first
so unrelated content does not dominate the comparison.

## Interpretation

- A nonzero pixel difference is evidence to inspect, not proof of a bug.
- Confirm the intended change is visible and that unrelated regions remain
  unchanged when that matters.
- If the model cannot visually inspect the images, say so clearly. Present the
  before/after or side-by-side images inline and let the user make the final
  visual judgment.
- Do not claim visual correctness from the command exit status alone; report
  what was checked and what remains unverified.
