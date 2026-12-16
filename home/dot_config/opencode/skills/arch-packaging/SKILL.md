---
name: arch-packaging
description: >-
  Use when writing or reviewing Arch PKGBUILDs and `.SRCINFO`: `license=()` and
  SPDX identifiers, 0BSD package-source licensing with `REUSE.toml`,
  `pkgctl license`, `pkgrel` and `.SRCINFO` rules, `makedepends`, `namcap`,
  checksums, AUR publishing safety, and single-version bumping with
  `pkgctl version` or `git ls-remote` plus `vercmp`.
---

# Arch packaging

PKGBUILD maintenance and AUR packaging. Project-specific workflows stay in the
project's own documentation; this skill covers the Arch-wide rules and the
pitfalls that are easy to get wrong.

## PKGBUILD fields

- `license=()` is the **upstream** license, in SPDX form. `namcap` rejects
  legacy names: use `BSL-1.0`, not `Boost`; `GPL-3.0-or-later` or
  `GPL-3.0-only`, not `GPL3`.
- `-only` versus `-or-later` must follow the upstream text. Use `-or-later`
  when the license text says "either version 3 of the License, or (at your
  option) any later version"; when in doubt ask upstream instead of widening
  the license.
- Do not list `base-devel` members (`make`, `gcc`, `binutils`, `pkgconf`, ...)
  in `makedepends`; `makepkg` assumes they are installed.
- Do not add `$pkgname` to `provides` or `conflicts`; it is implicit.
- `pkgrel` resets to `1` on a version bump and increments on packaging-only
  changes.
- Regenerate metadata after every change: `makepkg --printsrcinfo > .SRCINFO`.

## Licensing of the packaging files

The PKGBUILD, `.SRCINFO`, patches and helper scripts are a separate work from
the packaged software.

- Arch recommends 0BSD for package sources (RFC 40) and REUSE for the metadata
  (RFC 52). `pkgctl license setup` scaffolds it and `pkgctl license check`
  verifies it.
- Layout per package: `LICENSE` with the exact Arch 0BSD text,
  `LICENSES/0BSD.txt` as a symlink to `../LICENSE`, and `REUSE.toml`
  annotating every tracked file.
- `reuse lint` and `pkgctl license check` resolve the project root from the
  enclosing VCS checkout. In a monorepo, validate each package on an isolated
  copy (or its published repository), not from the monorepo root; otherwise
  the per-package `LICENSES/` directory is not found.
- `pkgctl license check` compares `LICENSE` with the Arch text ("Copyright
  Arch Linux Contributors") and fails on a personal copyright line, even
  though `reuse lint` passes. Choose deliberately: Arch 0BSD keeps the package
  eligible for promotion to the official repositories; a personal notice does
  not.
- `REUSE.toml` annotations use globs; any tracked file left uncovered makes
  `reuse lint` fail. Keep the config inside each package directory that is
  published separately, otherwise it never reaches the repository.

## Installing upstream licenses

- MIT, BSD and similar licenses embed a copyright line, so ship the upstream
  file: `install -Dm644 LICENSE -t "$pkgdir/usr/share/licenses/$pkgname/"`.
  Check for unusual names such as `LICENCE`.
- GPL, Apache and BSL texts are unmodified and ship in the `licenses` package;
  a copy inside the package is optional.

## Adopted packages

- Keep earlier maintainers as `# Contributor:` lines and preserve their
  copyright notices.
- Do not relicense someone else's packaging files without their consent; add a
  license only for your own additions.

## VCS packages

- `pkgver()` computes the real version at build time; the static `pkgver=` is
  only a seed. Never commit a bare version bump for such a package.
- `pkgver()` rewrites the PKGBUILD and resets `pkgrel`, so build from a copy
  outside the repository.

## Version bumps

- `pkgctl version check` and `pkgctl version upgrade` always target the latest
  release and read per-package `.nvchecker.toml`. The API token comes from
  `$XDG_CONFIG_HOME/nvchecker/keyfile.toml`; never commit tokens or keyfile
  settings.
- `use_latest_tag` in nvchecker needs the GitHub GraphQL API and therefore a
  token; `use_max_tag` works over REST without one.
- One version at a time: nvchecker reports only the latest, so enumerate tags
  with `git ls-remote --tags --refs <url>`, apply the nvchecker `prefix`,
  `include_regex` and `exclude_regex`, order with `vercmp`, and take the lowest
  version above the current one.
- `updpkgsums` honors `SRCDEST`; point it at a temporary directory so
  downloads do not land next to the PKGBUILD.

## Verification

```sh
bash -n PKGBUILD
shellcheck -s bash -e SC2034,SC2154,SC2164 PKGBUILD
namcap PKGBUILD
makepkg --printsrcinfo > .SRCINFO
namcap <pkgname>-<pkgver>-<pkgrel>-<arch>.pkg.tar.zst
```

Build the package and smoke-test the built or installed executable; `makepkg`
success and static metadata checks do not catch embedded build paths, missing
native libraries or missing runtime resources. When a built binary loads
bundled shared libraries or looks up resources at build time, hide the
build-tree copy and run a command that exercises that runtime path. `--version`
may exit before a GUI frontend initializes or loads resources, so start the
frontend headlessly (for example with a dummy video driver and a staged
resource directory) or at least call the resource-loading path. For SBCL/CFFI
images, loading a foreign library during the build records its absolute build
path in the dumped image; defer loading to runtime from the installed directory.
Add a `check()` function when the package can detect the regression.

## AUR publishing

- The AUR is git over SSH, `master` only and fast-forward only: never
  force-push and never rewrite published history.
- Commit `PKGBUILD`, `.SRCINFO` and every local file the build needs. A push
  whose `.SRCINFO` did not change does not update the package database.
- After publishing, compare the AUR checkout with the source tree. The RPC and
  cgit views may lag behind the per-package git repository.

## Upstream collaboration

- Check the project's contribution policy, including any rules about
  AI-assisted changes, before sending patches.
- Ask upstream about ambiguous licenses instead of guessing.
