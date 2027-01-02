# Development

## Setup

```sh
git clone --recurse-submodules https://github.com/sachahjkl/papier
cd papier
nix develop        # the pinned Formula compiler, prebuilt trame_native, sway and wl-clipboard for the live test, the git hooks
```

Without Nix: Formula (`flake.nix`), clang and lld, fontconfig (`trame build_native` fetches the toolkit's
prebuilt native library; set `TRAME_NATIVE_BUILD_LOCAL=1` to rebuild it with Cargo); sway and wl-clipboard
for `papiertool live`.

## papiertool

Every step is a command of `tools/papiertool`. `./build.sh` is its shortcut for `build`.

```sh
mkdir -p build
formula build --emit obj --collection trame=ext/trame/src --collection vendor=ext/trame/vendor tools/papiertool -o build/papiertool.o
cc -no-pie build/papiertool.o -lm -ldl -lpthread -o build/papiertool && rm -f build/papiertool.o
./build/papiertool help
```

| Command | What it does |
|---|---|
| `build [release\|debug\|automation]` | Build `build/papier` unoptimised by default. Use `release` for the optimised build without debug tools. Use `automation` for an optimised build with DevTools at `build/automation/papier`. |
| `test` | Tests `src` and `src/history`. On Linux it also checks how `papiertool` reads the Wayland trace. `-desktop` runs the separate macOS CI test group. |
| `check` | the changelog fragments and the roadmap, the scopes, the catalogues of `i18n/`, the flake pin, `formula check` of the program for Linux, Windows and macOS and of the tool, the tests, a release build (on Windows, its launcher) |
| `changelog new <type> <text>`, `check`, `preview` | a fragment of `changelog.d/`, their check, what the next version brings |
| `notices [--check]` | generate or check `THIRD-PARTY-NOTICES` |
| `live [--keep] [--no-build]` | Run Papier in a headless Sway session with wl-clipboard and DevTools. Use `--no-build` to reuse `build/automation/papier`. |
| `shots [--out folder]` | the pictures of the README and the site, the program's own frames |
| `logo` | `assets/logo*.png`, drawn by the toolkit's paint package |
| `package [version]` | `build/dist`: the archive of a release build and its SHA-256, the program alone and, with `$UPDATE_SIGNING_KEY`, its signed update manifest |
| `update <...>` | Manage the update key and manifests. Use `manifest-dmg` and `verify-dmg` for Apple Silicon. |
| `notes <version>` | the changelog's section of that version |
| `ship <patch\|minor\|major\|x.y.z> [--dry-run]` | a release: see below |
| `site build <site> <out>`, `site check`, `site card` | the site's pages, their check in a real browser, the card a shared link shows |

`build`, `test` and `check` live in `tools/papiertool/build.fm` on Trame's `toolbox.formula_build_exe` and
`toolbox.formula_check`, adding SQLite when they build and link on Linux and macOS. `live` and `shots` run papier in the
toolkit's program session (`toolbox.Program_Session`, `tools/papiertool/session.fm`).

`TRAME=<folder>` builds against another checkout of trame.

Run `papiertool notices` after changing a bundled dependency. The command needs Cargo, the pinned crate sources
and Formula's licence. Set `FORMULA_ROOT` if Formula's licence is not installed with the compiler.
The Nix development shell supplies Cargo, Rust and Formula's licence for `papiertool notices --check`.

## macOS development build

Use Apple Silicon and macOS 13 or later. Install Xcode Command Line Tools. Put the pinned Formula compiler,
`cargo` and `rustc` on the path. Run `rustup target add aarch64-apple-darwin` to install the Rust target Trame uses.
Trame links the Mach-O object against AppKit, Foundation, Metal and the other frameworks in
`toolbox.DARWIN_FRAMEWORKS`. Papier links the vendored SQLite with the same FTS5 settings as Linux.

```sh
mkdir -p build
formula build --target darwin-arm64 --emit obj --collection trame=ext/trame/src --collection vendor=ext/trame/vendor tools/papiertool -o build/papiertool.o
clang -arch arm64 -mmacosx-version-min=13.0 build/papiertool.o -lobjc \
  -framework AppKit -framework CoreFoundation -framework CoreGraphics -framework Network \
  -framework QuartzCore -o build/papiertool
./build/papiertool build
./build/papiertool bundle
./build/macos/Papier.app/Contents/MacOS/papier --version
```

`bundle` calls Trame's `macos` command with `assets/logo.png`. It produces an ad hoc signed development app and disk
image in `build/macos`. Find `LICENSE` and `THIRD-PARTY-NOTICES` in the app's `Contents/Resources`.
Pass `-out:<folder>` for another output folder. The command refuses to overwrite an existing
bundle or disk image. Replace the whole bundle when testing a new build. The single-executable updater does not run
on macOS. The [latest release](https://github.com/sachahjkl/papier/releases/latest) provides the versioned DMG and its SHA-256 checksum.

Open `Papier.app` from Finder. Papier records new copies in
`~/Library/Application Support/FromentSoftware/Papier/history.db`, in the same SQLite format as on Linux.
Use the history window to search, preview, edit, pin, remove or copy entries. Press Command-V in the destination
to paste. The `list`, `get`, `copy`, `pin`, `unpin`, `delete`, `clear` and `quit` commands also work from the terminal.

Run `./build/papiertool test` for the shared window and SQLite tests and the private helper protocol fixtures.
This group uses synthetic data without the system pasteboard or a visible window.

The [Apple Silicon workflow](../.github/workflows/darwin.yml) runs `papiertool test -desktop` on a hosted macOS 26 runner.
It replaces the pasteboard with synthetic offers and checks AppKit privacy markers, restore provenance and Quick Look.
Trame verifies the signed installation from `Papier.dmg`, saves `window.png` with its AppKit frame, and checks native quit.
`papiertool verify-installed` opens a copy from a private test disk image in a disposable profile. Build it with
`papiertool build automation` and `papiertool bundle -automation`; the image is in `build/macos-history`. It checks capture,
restore, search, the instance claim and a warm LaunchServices reopen. It saves the history view as `finder.png`.
Run the installed checks only on the hosted runner. They replace and clear the session pasteboard.

## Drive the window

Start a development or automation build with `TRAME_DEVTOOLS=<port>` to serve the Chrome DevTools Protocol. The toolkit's `trame cdp` reads its box
tree, clicks, types and takes pictures, and Chrome's DevTools inspect it.

```sh
TRAME_DEVTOOLS=9222 build/papier
./build/trame cdp --port 9222 tree , shot window.png
```

## A change

- Comments and commit messages are in English. Comments say why.
- A setting is a `config.Def` in `src/settings.fm`, with its line in [configuration.md](configuration.md) (a test checks
  it).
- What another program could use goes in trame, generic, with its documentation, its test and its changelog
  fragment; papier then points to the toolkit's new tag.
- Write what changed as one fragment in `changelog.d/` ([its README](../changelog.d/README.md)). Do not edit
  `CHANGELOG.md`: two branches then never change the same lines.

## A release

From a clean checkout, run `./build/papiertool ship minor`. Use `patch`, `major` or an explicit version for a different increment.
The tool updates the version and changelog, runs the checks and creates a local commit and annotated tag.
Configure Git to sign annotated tags. Verify the signature with `git tag -v vX.Y.Z` before you push.

Push the commit to `master` first. Wait for CI and Apple Silicon to pass on that exact commit.
Then push only the verified tag with `git push origin refs/tags/vX.Y.Z`.
A manual run builds unsigned test packages and never publishes.

The [release workflow](../.github/workflows/release.yml) checks the signed tag and both push runs.
It takes the tested DMG from its own artifact. The signing step uses the repository's `UPDATE_SIGNING_KEY`.
The tool verifies the manifest against the product's public key and the disk image.
The workflow rejects a changed tag, an existing release or a draft for that version.

One GitHub release contains 14 files: three packages and their checksums, two standalone programs,
and three signed manifests with their detached signatures. The Mac updater installs the entire app bundle.
