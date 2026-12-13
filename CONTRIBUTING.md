# Contributing to BowlingBox Yocto

## Setup

Builds run in the crops/poky container (Ubuntu 22.04), so the host only needs Docker:

```bash
scripts/run-docker.sh
# inside the container:
source scripts/setup.sh                                              # QEMU
MACHINE=jetson-nano-devkit BUILD_DIR=build/nano source scripts/setup.sh  # Jetson Nano
bitbake kiosk-image
```

`setup.sh` clones poky, meta-lts-mixins and meta-tegra into `layers/` at the pinned commits. Build output goes only under `build/`. See [Building](docs/manual/content/en/building.md).

Turn on the pre-commit check once per clone:

```bash
git config core.hooksPath scripts/hooks
```

## Checks

CI runs these on every pull request. Run them before you push:

```bash
bash scripts/tests/test-check-no-ids.sh
python3 -m unittest scripts/tests/test_new_app.py
scripts/check-no-ids.sh --all
scripts/check-docs.sh
scripts/render-diagrams.sh --check
```

CI also runs `bitbake -p` for QEMU and the Nano. It does not build the image: if you change a recipe, a layer or `setup.sh`, build `kiosk-image` yourself and say so in the pull request.

## No IDs

The repo is public. Commits, files and pictures must not identify a board or a person: no serial numbers, real MAC addresses, ECIDs, UUIDs, image checksums, home paths, private email addresses or dates. Commit with your GitHub noreply address. The hook and CI reject these; fake values for tests go only in `scripts/tests/fixtures/ids/`.

## Style

- Shell: bash, `set -e` (or `set -euo pipefail` for new scripts), and `scripts/setup.sh` is sourced, so it uses `return`, never `exit`.
- Python: 3.11 or later, standard library only.
- BitBake: board settings go in `meta-jetson-kiosk`, app settings in the app's `conf/app.conf`. A new app gets its layer from `scripts/new-app.sh` ([Adding an app](docs/manual/content/en/add-an-app.md)).
- Docs are in English, one line per paragraph or list item: no hard wrapping. Diagrams are Mermaid sources in `docs/diagrams/`, rendered to SVG with `scripts/render-diagrams.sh`; commit both.

## Commits

Conventional Commits: `<type>(optional-scope): <description>`, lower case after the colon, no trailing period, at most 72 characters. Types: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `revert`.

## Pull requests

The default branch is `main` and the flow is direct: a feature branch goes to `main` by pull request. `main` is protected: both CI jobs must pass and the branch must be up to date.

Do not commit secrets or machine-local paths.
