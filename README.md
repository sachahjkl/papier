<p align="center"><img src="assets/logo_128.png" width="96" alt="papier logo"></p>

<h1 align="center">papier</h1>

<p align="center"><b>A fast clipboard history, searched as you type.</b></p>

<p align="center">
<a href="https://github.com/sachahjkl/papier/actions/workflows/ci.yml"><img src="https://github.com/sachahjkl/papier/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
<a href="https://github.com/sachahjkl/papier/releases/latest"><img src="https://img.shields.io/github/v/release/sachahjkl/papier?color=cbbca3" alt="release"></a>
<a href="https://papier.froment.software/"><img src="https://img.shields.io/badge/site-papier.froment.software-8a7a62" alt="site"></a>
<a href="LICENSE"><img src="https://img.shields.io/badge/licence-MIT-555" alt="MIT"></a>
</p>

One small native program, written in [Formula](https://github.com/sachahjkl/formula) on [Trame](https://github.com/sachahjkl/trame).

![papier's window](docs/screenshots/main.png)

## Features

- **Every kind of copy**: text, the HTML that comes with it, images (PNG, JPEG, WebP, GIF, BMP, SVG), files copied in a
  file manager. Put back, an entry offers every type it had: a rich paste stays rich.
- **Fast to reach**: one process per session; `papier toggle` on a key (Linux) or Ctrl+Shift+ù (Windows) shows the window,
  the newest entry selected, the keyboard in the search.
- **Windows**: papier shows the system's clipboard history (the one Win+V shows) with its search, filters and menus.
- **macOS**: Papier records new copies in its own history. Open the history with Control+Shift+V.
- **Search as you type**, filters (All, Text, Images, Files, Pinned), Enter to paste into the program you were in
  (Ctrl+V pressed for it; or only copy), Alt+1…9 for the first nine.
- **Pinned entries** stay whatever the limits.
- **An entry's menu** (right click, Menu key): copy, copy as plain text, edit, open, open with any application your
  system knows for its type, show in folder, save as.
- **Edit an entry**: its text in an editor; copy what you edited, or save it in place of the entry.
- **Code in colours**: a copied script, query or snippet is shown in colours, its language found from the text.
- **Thumbnails**: an image's row shows a small picture of it.
- **A command palette** (Ctrl+K) with every action and every setting, and the sheet of the keys (F1).
- **Several entries at once**: select them with Ctrl and Shift, by clicks or keys; copy their texts as one, pin them,
  remove them.
- **Drag an entry out** into another program, or **show it as a QR code** for your phone.
- **Secrets stay secret**: what a password manager marks (`x-kde-passwordManagerHint`) is never recorded.
- **The clipboard kept**: when the program you copied from quits, the last entry goes back.
- **Light**: 0 % CPU at rest, a list that builds only the rows in view, the same bytes stored once.
- **Configurable**: limits, what to record, colours (its own, or twenty palettes), sizes. A command line for scripts.

| | |
|---|---|
| ![Images](docs/screenshots/images.png) | ![Search](docs/screenshots/search.png) |
| The Images filter | Search as you type |

## Install

On Linux, Papier needs a Wayland compositor with data-control (Hyprland, Sway, KDE Plasma 6.2+, river, niri, labwc, Wayfire…),
Vulkan and fontconfig. GNOME has no data-control: papier cannot watch the clipboard there.

**The archive** (Linux x64), from the [releases](https://github.com/sachahjkl/papier/releases/latest):

```sh
tar -xzf papier-*-linux-x64.tar.gz
./papier-*-linux-x64/papier --install   # the program, a launcher, ~/.local/bin/papier, the start with the session
```

**Nix**:

```sh
nix run github:sachahjkl/papier               # try it
nix profile add github:sachahjkl/papier       # keep it
```

Then bind a key to `papier toggle`. For Hyprland 0.55:

```lua
hl.on("hyprland.start", function () hl.exec_cmd("papier --hidden") end)
hl.bind("SUPER + V", hl.dsp.exec_cmd("papier toggle"))
```

Sway, older Hyprland, KDE and NixOS: [docs/desktop.md](docs/desktop.md).

**Mac (Apple Silicon, macOS 13 or later):** Download the DMG and its `.sha256` file from the [latest release](https://github.com/sachahjkl/papier/releases/latest).
In Terminal, run `shasum -a 256` followed by the DMG path. Compare the result with the hash in the `.sha256` file.
If the checksum matches, open the DMG and drag Papier to Applications.
The app has an ad hoc signature. Apple has not notarized it. macOS can block the first launch.
Use **Settings > Updates** for later releases. If you have a history edit open, save or cancel it before restarting.
See [Mac build and installation tests](docs/development.md#macos-development-build).

## Use

| Key | |
|---|---|
| typing | filter |
| Up, Down, Page Up, Page Down | move |
| Enter, double click | copy back and hide |
| Alt+1 … Alt+9 | copy one of the first nine |
| Tab, Shift+Tab | the next, the previous filter |
| Ctrl+P | pin |
| Shift+Delete | remove |
| Ctrl+click, Shift+click, Shift+Up, Shift+Down | select several entries |
| Ctrl+Up, Ctrl+Down, Ctrl+Space | move the cursor alone; add or take out its entry |
| Ctrl+K | the command palette |
| F1 | every key |
| Escape | the cursor's entry alone, then clear the search, then hide |

```sh
papier list             # the newest entries
papier get 42 > x.png   # the bytes of an entry
papier set history.max_entries 5000
papier prefs            # every setting
```

## Documentation

- [Using papier](docs/usage.md): the window, the keys, what is recorded, the command line, the files.
- [Configuration](docs/configuration.md): every preference.
- [On the desktop](docs/desktop.md): requirements, install, Hyprland, Sway, KDE, NixOS.
- [Architecture](docs/architecture.md): the threads, the clipboard protocol, the history on the disk.
- [Intent](src/md/README.md): why the code has its shape, the decisions and the refused alternatives.
- [Development](docs/development.md): building, testing, `papiertool`, releases.

## Build

```sh
git clone --recurse-submodules https://github.com/sachahjkl/papier && cd papier
nix develop
./build.sh release      # build/papier
```

Every step of the project is a command of `tools/papiertool`: `build`, `test`, `check`, `live` (the real program in a
headless sway), `shots`, `logo`, `package`, `ship`, `site`. See [docs/development.md](docs/development.md).

## Licence

MIT, see [LICENSE](LICENSE). Icons: [Lucide](https://lucide.dev), ISC, see
[trame's src/lucide/LICENSE.txt](https://github.com/sachahjkl/trame/blob/master/src/lucide/LICENSE.txt).
