# Using papier

Papier keeps the history of the clipboard. It runs once per session, in the notification area, and its window comes up when
you ask for it.

## Start it

- `papier --hidden` starts papier in the notification area, with no window. Start it with the session (`papier --install`
  does it for you, see [desktop.md](desktop.md)).
- `papier` shows the window. When papier does not run yet, this command starts it.
- `papier toggle` shows the window, or hides it when it is shown. Bind it to a key.

A second `papier` never starts a second copy: it sends its command to the running one and ends at once.

On macOS, open `Papier.app` from Finder. Use Control+Shift+V to show the history again. Close the window to hide it,
or use Command-Q to quit. Papier starts recording with the next copy.

## The window

![The window](screenshots/main.png)

An entry you choose is pasted where you were: papier hides and presses Ctrl+V for the program that has the keyboard again
(`paste.on_select`; `paste.keys` for other keys: a terminal pastes with Ctrl+Shift+V). On Wayland the compositor must
let a program type for another (`zwp_virtual_keyboard_v1`: sway, Hyprland, river, niri, ShojiWM and the other wlroots
compositors; KDE and GNOME do not): without it, the entry is on the clipboard and you paste it yourself.

On macOS, choosing an entry copies it to the pasteboard and hides the window. Press Command-V in the destination.

The title bar holds the search and the filters. The list holds the history, newest first. The selected entry is shown in
full beside the list.

| Key | What it does |
|---|---|
| typing | filters the list: each word must be in the entry, case ignored |
| Up, Down | the previous, the next entry |
| Page Up, Page Down | ten entries up, down |
| Shift+Page Up, Shift+Page Down | scrolls the selected entry's text, a page up, down (the wheel and the scroll bar scroll it too) |
| Ctrl+Home, Ctrl+End | the first, the last entry |
| Tab, Shift+Tab | the next, the previous filter: All, Text, Images, Files, Pinned |
| Enter, a double click | puts the entry back on the clipboard, hides the window and pastes it into the program you called papier from |
| Alt+1 … Alt+9 | the same with one of the first nine entries |
| Ctrl+P | pins or unpins the entry |
| Shift+Delete | asks to remove the selected entries |
| Ctrl+E | edits the entry (text and rich text) |
| Ctrl+O | opens the entry |
| Ctrl+S | saves the entry into a file |
| Ctrl+Shift+Q | shows the entry as a QR code, for a phone's camera |
| Ctrl+Shift+T | an image: copies the text in it, as a new entry ([The text in an image](#the-text-in-an-image)) |
| Ctrl+Shift+M | Markdown: shows its source, or shows it rendered again |
| Ctrl+click, Shift+click, Ctrl+Shift+click | selects several entries: the entry added or taken out; the range from the last one clicked; the range added. Enter copies their texts as one, Ctrl+P pins them, Shift+Delete removes them |
| Shift+Up, Shift+Down, Ctrl+Shift+Home, Ctrl+Shift+End | the range from the last entry chosen to the cursor (with Ctrl+Shift+Up and Down: added to what is selected) |
| Ctrl+Up, Ctrl+Down, Ctrl+Space | moves the cursor alone; adds or takes out the entry under it. The preview shows the cursor's entry |
| Ctrl+Shift+A | selects every entry shown |
| Ctrl+K, Ctrl+Shift+P | the command palette: every action and setting, searched as you type (`>` actions, `:` settings) |
| F1 | the sheet of the keys |
| a right click, Menu, Shift+F10 | the entry's menu |
| a drag of an entry | out of the window, into another program: its text, its picture, its files |
| Escape | several entries selected: keeps the cursor's alone; then clears the search; then hides the window |

An image fits the preview first: the wheel zooms around the pointer, a drag moves it, a double click shows its pixels
and fits it again, and the bar in its corner zooms out, in, to its pixels or to what fits.
Press Ctrl+R to rotate the preview clockwise by 90°, or Ctrl+Shift+R to rotate it counterclockwise.
Copy and Save as use the original image. Selecting another entry resets rotation and zoom.

The preview shows what a text is. Papier finds it from the text itself (trame's `syntax.guess`) and names it in
the entry's header:

- **Code** (the shell, Python, SQL, Odin, Go, Rust, C, JavaScript, PowerShell, JSON and more) is shown in colours, its
  language named. The edit view keeps the colours.
- **Markdown** is shown rendered: headings, lists, quotes, tables, code blocks in colours, links. A click on a link opens
  a web or mail address in the browser. The icon beside the entry, or Ctrl+Shift+M, shows the source instead, and back;
  papier keeps the choice until it quits.
- **A diff** (git's, `diff -u`'s) is shown as its lines: the added ones on green, the removed ones on red, what changed in
  a line marked, the numbers of the lines, and the code in the colours of its files' language.
- Any other text is shown as it is.

Plain text, code, diffs and the editor use the embedded Rysana Mono font by default.
To choose another font, change the monospace font in Settings > Appearance.

An image's row shows a small picture of it, and a copied file's row the system's thumbnail of its first file (a PDF's
first page, a video's frame, a picture), where the system has one.

The buttons beside the entry copy, edit, show as a QR code, pin and remove it. Beside an image, they also copy the
content of a QR code that the picture holds, and the text in the picture. The splitter between the list and the entry sets the width of the
list. When the window leaves the entry too little room, the list folds to a rail: a column of the entries' icons, the
selected one lit, each with its first line as a tooltip; Up and Down still move in it. The panel button after papier's
icon folds or opens the list, and a pull of the rail's edge opens it; that choice holds until the window crosses the
width again. Papier remembers the size of the window, whether it was maximized, its place (X11 and Windows: on Wayland
the compositor places windows), the width of the list and its fold.

## The menu of an entry

![The menu of an entry](screenshots/menu.png)

| Item | What it does |
|---|---|
| Copy | puts the entry back on the clipboard |
| Copy as plain text | rich text only: puts back its text, without the markup |
| Edit… | opens the edit view |
| Open | opens an address in the browser, a copied file with its program, anything else as a file of its type |
| Open with | the applications that your system knows for the type of the entry; the default is marked |
| Show in folder | a copied file: opens its folder |
| Show as QR code | text, an address or a path: a QR code in a dialog |
| Copy QR code content | an image that holds a text QR code: its content, as a new entry |
| Copy image text | an image, when the system can read text: the text in it, as a new entry |
| Save as… | writes the bytes of the entry into a file that you name |
| Pin, Unpin | pins or unpins the entry |
| Remove | asks to remove the entry from history |

With several entries selected, the menu can copy their texts as one new entry, in list order with a line break
between entries. The pin action pins the whole selection if any entry is unpinned. If all are pinned, it unpins
them. Choose **Select only the current entry** to keep just the entry in the preview selected.

The **Remove** confirmation gives the number of entries to remove. Confirm **Remove** to delete the entries
selected when the dialog opened, including any pinned entries in that selection. **Cancel** keeps them.
In the palette, Edit, Open, Save as and Show as QR code act on the cursor's entry, the one the preview shows.

## The command palette

![The command palette](screenshots/palette.png)

Ctrl+K (or Ctrl+Shift+P) opens the palette. Before you type, it lists recent choices first, then actions by group.
Type to search actions, settings and dialog moves. Enter runs the selected result.

- `>` at the start searches the actions and the moves of the dialogs only.
- `:` searches the settings only. A switch chosen flips and the palette stays open; another setting opens the settings
  on it alone, its page underneath.

An action that cannot act now is grey and listed last. The palette remembers what you choose (`palette_choices.txt` in
papier's state folder) and puts it first next time. The palette's keys, the menus' and the tooltips' come from one
table (`src/actions.fm`).

**Clear history** opens a confirmation. Confirm **Clear history** to remove all unpinned entries, even those
outside the current search or filter. Pinned entries stay. **Cancel** keeps the history.

## Where a dialog goes

The sheet of the keys, a QR code and the setup open as dialogs over the window. Each can go elsewhere: the icon beside
its close cross, or a drag of its header, makes it a window that floats inside papier's; a right click on its header
puts it in a window of the system of its own, or docks it to the left, the right or the bottom of the window. The
palette lists the same moves for each dialog that is open. Papier remembers where each one was, and opens it there next
time.

## A QR code

![An entry as a QR code](screenshots/qr.png)

To open an entry that is not a file, papier writes it to `$XDG_RUNTIME_DIR/papier/open/papier-<id>.<extension>`
(`%TEMP%\papier\open` on Windows): a program needs a file. The session's runtime folder is yours alone and empty at
the next session.

## A QR code in an image

When the selected image holds a QR code (a screenshot of a code, a ticket, a page with a link), papier reads it when it
shows the picture. The QR code icon, entry menu and palette offer **Copy QR code content**.
The content becomes a new entry and goes on the clipboard. Papier stays open and does not paste it.
Papier offers this action only for QR codes that contain text.

## The text in an image

**Copy image text** (Ctrl+Shift+T, the icon beside an image, the entry menu or the palette) uses optical character
recognition (OCR). Papier copies the result to the clipboard as a new entry and stays open without pasting it.
Papier shows **Reading image text…** while OCR runs. On Linux and Windows, Papier reports how many lines it copied.
Table rows stay on separate lines, with tabs between cells.

The action is there only when the system can read text:

- **Linux**: Tesseract 5 and its data for each language to read: `tesseract-ocr` on Debian and Ubuntu (English included,
  `tesseract-ocr-fra` and others for more), `tesseract` and `tesseract-langpack-*` on Fedora, `tesseract` and
  `tesseract-data-*` on Arch. The papier of the Nix flake carries Tesseract and its languages.
- **Windows**: the "Optical character recognition" part of a language pack: Settings → Time & language → Language & region
  → a language → Language options.
- **macOS**: the built-in Vision framework uses the supported preferred languages from System Settings.

On Linux, Papier uses the installed languages that match `LANG` and English.

## The edit view

![The edit view](screenshots/edit.png)

Ctrl+E, or the pencil beside the entry, puts the text of the entry in an editor, in place of the entry.

| Key | What it does |
|---|---|
| Ctrl+Enter | copies the text: a new entry at the top, on the clipboard |
| Ctrl+S | saves the text in place of the entry: the entry keeps its place and its pin |
| Escape | leaves the edit view; nothing is kept |

Rich text is edited as its text, and saved as text. Selecting another entry leaves the edit view.

## Types

Papier copies an entry back with every type that it had. A copy from a browser that you put back still pastes as rich text
in an editor, and as plain text in a terminal.

## What papier records

| Kind | Types read, best first |
|---|---|
| Text | `text/plain;charset=utf-8`, `UTF8_STRING`, `text/plain`, `STRING`, `TEXT` |
| Rich text | `text/html`, with the text beside it |
| Image | `image/png`, `image/webp`, `image/jpeg`, `image/gif`, `image/bmp`, `image/svg+xml`, any other `image/` type |
| Files | `text/uri-list`, `x-special/gnome-copied-files` |

Papier does not record:

- what a password manager marks as a secret (`x-kde-passwordManagerHint`, KeePassXC and others);
- a copy that offers one of the types of the preference `capture.ignore_mimes`;
- a representation larger than `capture.size_limit`;
- a text that holds only blanks.

The same copy twice is one entry: the entry moves to the top. When the program that owned the clipboard quits and empties
it, papier puts the last entry back (`clipboard.keep`).

## The command line

| Command | What it does |
|---|---|
| `papier list [count]` | the newest entries: id, kind, age, one line of text |
| `papier get <id> [mime]` | the bytes of an entry on the standard output (its main type, or `mime`) |
| `papier copy <id>` | puts an entry back on the clipboard |
| `papier pin <id>`, `papier unpin <id>` | pins, unpins an entry |
| `papier delete <id>` | removes an entry |
| `papier clear` | removes every entry that is not pinned |
| `papier show`, `papier hide`, `papier toggle` | the window |
| `papier quit` | stops papier |
| `papier prefs` | every preference, its value and what it does |
| `papier set <name> <value>` | changes a preference and saves it; the running papier reads it again |
| `papier --install`, `papier --uninstall`, `papier --status`, `papier --setup` | the install, without a window or in its dialog (`--status`: what is installed, and whether papier runs); the settings' Installation page says where it is ([desktop.md](desktop.md)) |
| `papier version` | the version |

`--pref name=value` sets a preference for one run only.

Example: the last image copied, to a file.

```sh
papier get "$(papier list 100 | awk -F'\t' '$2 ~ /^image/ { print $1; exit }')" > last.png
```

## Where papier keeps its files

| What | Where |
|---|---|
| The history | `$XDG_DATA_HOME/FromentSoftware/Papier` (`~/.local/share/FromentSoftware/Papier`): `history.db` |
| The history, with `history.persist` off | `$XDG_RUNTIME_DIR/papier` (without it, `$TMPDIR/papier` or `/tmp/papier`, yours alone): gone at the end of the session |
| The preferences | `$XDG_CONFIG_HOME/FromentSoftware/Papier/prefs` (`~/.config/FromentSoftware/Papier/prefs`) |
| The window's size and place | The `window.placement` preference |
| The list's width and fold | `$XDG_STATE_HOME/FromentSoftware/Papier/window` (`~/.local/state/FromentSoftware/Papier/window`) |
| Where each dialog is shown, and its size | `$XDG_STATE_HOME/FromentSoftware/Papier/views.txt` |
| What the palette remembers you chose | `$XDG_STATE_HOME/FromentSoftware/Papier/palette_choices.txt` |

The history's folder is made readable by you alone. An older papier kept these folders under `papier`
(`~/.config/papier`...): papier moves them once, at its first start.

`history.db` is a SQLite database: `sqlite3 ~/.local/share/FromentSoftware/Papier/history.db` reads it. The bytes of each type of each
copy are stored once, by their hash. The search reads the whole text of each copy.
