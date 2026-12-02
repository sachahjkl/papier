# Development

## Setup

```sh
git clone --recurse-submodules https://github.com/sachahjkl/papier
cd papier
nix develop        # the pinned Odin, prebuilt gt_native, sway and wl-clipboard for the live test, the git hooks
```

Without Nix: Odin `dev-2026-11a` (`odin.version`), clang and lld, fontconfig (`tk build_native` fetches the toolkit's
prebuilt native library; cargo is needed only to rebuild it locally with `GT_NATIVE_BUILD_LOCAL=1`); sway and wl-clipboard
for `papiertool live`.

## papiertool

Every step is a command of `tools/papiertool`. `./build.sh` is its shortcut for `build`.

```sh
odin run tools/papiertool -collection:gt=ext/gui_toolkit/src -out:build/papiertool -keep-executable -- help
```

| Command | What it does |
|---|---|
| `build [release]` | the toolkit's text library and SQLite (when their sources changed), then `build/papier` (debug, unoptimised; `release`: optimised, what ships) |
| `test [names]` | the unit tests of `src` and `src/history`; `names` (`papier.test_a,papier.test_b`): those tests of `src` alone |
| `check` | the changelog's fragments and the roadmap, the scopes, the catalogues of `i18n/`, `odin check` of the program for this system, Windows and macOS and of the tool (`-vet`), the tests, a release build (on Windows, its launcher) |
| `changelog new <type> <text>`, `check`, `preview` | a fragment of `changelog.d/`, their check, what the next version brings |
| `live [--keep]` | the real program in a headless sway, driven through wl-clipboard and the DevTools protocol |
| `shots [--out folder]` | the pictures of the README and the site, the program's own frames |
| `logo` | `assets/logo*.png`, drawn by the toolkit's paint package |
| `package [version]` | `build/dist`: the archive of a release build and its SHA-256, the program alone and, with `$UPDATE_SIGNING_KEY`, its signed update manifest |
| `update <...>` | papier's update key and manifests: `keygen`, `pubkey`, `manifest`, `verify` (gui_toolkit's `toolbox.update_command`) |
| `notes <version>` | the changelog's section of that version |
| `ship <patch\|minor\|major\|x.y.z> [--dry-run]` | a release: see below |
| `site build <site> <out>`, `site check`, `site card` | the site's pages, their check in a real browser, the card a shared link shows |

`build`, `test` and `check` are gui_toolkit's (`toolbox.build_commands`, `tools/papiertool/build.odin`): papier adds
SQLite to what they build first. `live` and `shots` run papier in the toolkit's program session
(`toolbox.Program_Session`, `tools/papiertool/session.odin`).

`GT=<folder>` builds against another checkout of gui_toolkit.

## Drive the window

A papier started with `TOOLKIT_DEVTOOLS=<port>` serves the Chrome DevTools Protocol: the toolkit's `tk cdp` reads its box
tree, clicks, types and takes pictures, and Chrome's DevTools inspect it.

```sh
TOOLKIT_DEVTOOLS=9222 build/papier
odin run ext/gui_toolkit/tools/tk -- cdp --port 9222 tree , shot window.png
```

## A change

- Comments and commit messages are in English. Comments say why.
- A setting is a `config.Def` in `src/settings.odin`, with its line in [configuration.md](configuration.md) (a test checks
  it).
- What another program could use goes in gui_toolkit, generic, with its documentation, its test and its changelog
  fragment; papier then points to the toolkit's new tag.
- Write what changed as one fragment in `changelog.d/` ([its README](../changelog.d/README.md)). Do not edit
  `CHANGELOG.md`: two branches then never change the same lines.

## A release

```sh
odin run tools/papiertool -collection:gt=ext/gui_toolkit/src -out:build/papiertool -keep-executable -- ship minor
```

From a clean checkout (`patch`, `minor`, `major` or a version; the number follows the last tag on origin, `minor` after
`v0.19.2` is `0.20.0`): the fragments of `changelog.d/` become the section `[0.20.0]` with the date and are deleted,
`APP_VERSION` becomes `0.20.0`, `check` runs, then a commit, the tag `v0.20.0` and the push. The release workflow (`.github/workflows/release.yml`) builds the archive on
Ubuntu, checks that the tag is the program's version, and publishes the GitHub release with the changelog's section. The
site (`.github/workflows/pages.yml`) follows: its download link names the new archive.

Each job also publishes its program alone (`papier-<version>-<platform>`, `.exe` on Windows) and its update manifest
(`update-<platform>.json` and `.sig`), signed with the repository's secret `UPDATE_SIGNING_KEY`. The installed copies
read the manifests of the latest release (src/updates.odin). The key's private half is also in `secrets/production.yaml`
(SOPS: `sops -d secrets/production.yaml`); its public half is `PRODUCT.public_key` in `src/update/product.odin`. A
release without the key fails: `papiertool package <version>` refuses to publish unsigned.
