# The window: list, search, preview

Search stays above the results. Give the selected format and the action that returns it to the clipboard a common header.
Short rows leave more copies visible without shrinking the text. Align the filter and preview headers.
Text filters keep one keyboard group without a pill for each choice. Show every pixel of copied images,
including the corners. Use the same compact controls in settings and start with the history policy.
Both the workspace and settings use the same App_Look. The palette and contrast remain user choices.

Use Trame's embedded monospace face for previews and editing. This keeps the default independent of installed fonts.
Pass the face to Trame as the default so a font selected in Appearance still takes precedence.

Enter copies the selected history entries even when the search field has focus.
On macOS, Command-Shift-C also copies those entries. Command-C stays with the focused text field.
The history action table must carry the actual chords at startup. The palette and the keyboard both read that table.

Both possible filter positions must use the same measured list width. A fold changes that width during layout;
using the new width for the second decision can duplicate the filter or remove it for a frame.

The window's thread reads nothing itself. Every read is an ask to a worker, and every answer may come late or out of
date. These rules keep what the window shows consistent.

## The list and its view

- The reader keeps the list and computes from it what goes over the whole history: the search, the count of pinned
  entries, an entry by its id. It computes them when the list changes, not in a frame.
- A new list comes with its view, in one hold of the mailbox: the window never shows the view of one list with another.
- The reader prepares the row index with each view. Scroll and resize use the same fixed row height and index.
  The window installs the index with the view before the next frame.
- A new view that resets the selection, or a fresh show, queues a scroll to the top and discards the old anchor.
  The list applies the scroll when it next builds, even if Settings or a hidden window delayed that build.
- Remove confirms the captured entry IDs. A new selection cannot change those IDs.
- On macOS, the list reflects history changes after the writer commits them. A refusal leaves the entries in place.
- The window publishes reader requests to a lock-free inbox. One scheduled run takes each batch in submission order.
  The reader keeps the newest query and preview request. At shutdown it finishes queued writes before closing the store.
- The reader publishes results under the mailbox mutex. It does not hold that mutex while searching or reading a file.
- The decoder takes the newest preview request and visible thumbnail list from separate slots. It takes neither
  from the window while decoding an image.
- Clipboard actions enter a FIFO inbox. A worker wakes the clipboard watcher, so a frame never signals its
  system handle or takes the watcher's mutex.
- The list and preview use the wall-clock sample from Trame's time worker to format entry ages.

## The history window on macOS

Use the common list, preview, editor and settings. The title bar reserves space for the AppKit window buttons.
Native settings open separately. The history window can stay hidden while the resident process keeps recording.
Copy reports success after the pasteboard accepts the data. Paste in the destination app with Command-V.
The history reader opens SQLite read-only after the watcher creates the schema. Each reload uses a short transaction.

Publish native menu commands from the same definitions as the command palette. Resolve selection-dependent actions
against the selection offered when the menu was built. Dispatch after the outer event pump, because an AppKit resize
can draw a nested frame before the pump delivers a close or selection change.

## The search

- It looks for each word of three letters or more in the whole text (the full-text index, trigrams), and for a shorter
  word in a lower-case copy of the preview. A trigram index cannot find a word of one or two letters.
- Each query has a number. The window applies the view of the newest one only, and keeps a newer list aside until that
  view comes. Without this, a fast typist sees the results of an old query over a new list.

## The list beside the preview

The list is the toolkit's foldable side panel (`ui.Side_Panel`, trame's `src/md/features/side-panels.md`), at
the left of the preview. `build_body` in `view.fm` builds it.

- **The rule is the toolkit's.** Open, the list is its remembered width (48 % of the window at first, 220 px at
  least). It folds to its rail when the preview would get less than 200 px. It opens again when the preview gets 1 em
  more. No window breakpoint of papier's own: the old splitter clamped the list, which then pushed the preview under
  its least in a narrow window.
- **A manual fold or opening holds until the next crossing** of that threshold, either way. The fold button and a pull
  of the rail's edge are the manual acts.
- **The fold button is in the title bar, after papier's icon.** Filters sit over the list when they fit.
  Otherwise they span both panes. The title bar's start is above the list, at the same pixel open and
  folded. Refused: a header row over the list only for the button (a row of height for one icon); the status bar (the
  eye looks for a panel's button at its top).
- **The rail is the list itself, narrow.** It is the same `ui.vlist` with the same state (`app.vl`): the selection, the
  scroll, the keys, a click, a double click (copy), the menu and a drag out act as in the open list. Each row shows only
  its mark: its thumbnail, else its kind's icon, in the accent colour when pinned. The selected row is lit as in the
  list. Its tooltip is its first line. Up and Down move the selection there too: they are the search's keys
  (`move_keys`), and the search keeps the keyboard. Refused: a second list for the rail (a second scroll and selection
  that must follow the first), and a rail of the filters (they remain available above both panes).
- **The width and the fold are remembered** in the window's state (`state.fm`): `split <width>` and
  `fold <words>` (`ui.side_fold_format`). The build asks a write (`state_due`) when the room crosses the threshold, at
  the end of a pull and at a manual fold; the loop writes it after the frame, through the reader. A restart in a window
  of the same size keeps a manual choice; on the other side of the threshold the first build is a crossing.
- **The preview fits its width** (`.Fits_Width`): what it shows (a long line, a picture) asks the row for no width,
  so it never pushes the list's rule or the window's edge.

## The selected entry

- Its text, its code's language and its QR text come from the reader; the newest selection wins. The preview says
  "Loading…" until they come.
- An edit asked meanwhile begins when they come: the edit view needs the whole text, not the preview.
- An image is decoded by the decoder; the newest selection wins, and the window makes one texture when the decoder wakes
  it. The decoder reads the picture for a QR code too, and gives its text with the picture.
- The selected entry owns one `ui.Image_View`. Rotation, zoom and pan affect only its texture on screen.
  Copy and Save as read the original entry. Changing entries clears the transform with the texture.
  Ctrl+R and Ctrl+Shift+R turn the preview because plain letters belong to the search.
- A text, Markdown or code scrolls in a `scroll_y` box. What it holds is sized by its children (`children_sum`): papier's
  base style gives a box a control's height, and content cut to it never overflows the box, which then does not scroll.
- What a text is (plain, code, Markdown, a diff) is `syntax.guess`'s answer, given by the reader with the text. A text
  that is only a table (a header row of `|` cells, then a row of `---` cells, `:` for the alignment) is Markdown: the
  toolkit's guess knows that shape. A text with `|` and no such separator row stays plain: a pipe alone is no table.
- A Markdown doc is read on the reader's thread, once per answer. Closed ```` ```mermaid ```` blocks are laid out off
  the window's thread through `trame:markdown`'s `markdown.Diagrams` (with `mermaid.layout`), cached by text and theme
  across entries, and drawn in `appearance.diagram_theme` (scrolling sideways when wider than the column).
- `markdown.View_Options.code` wraps `markdown.diagram_block` only to show mermaid's error reason above a block that is
  no diagram: papier draws no Markdown or SVG of its own.
- The keyboard stays in the search, so Page Up / Page Down move in the list and Shift with them scrolls the preview. A
  focusable preview was refused: a click on it would take the keyboard from the search, where typing must go.

## Several entries

The list's selection is the toolkit's `Item_Selection` (trame's `src/md/features/selection.md`): clicks with
Ctrl, Shift and Ctrl+Shift, and the keys the search leaves to the list (`move_keys` in `view.fm`). Each key gives the
row it goes to; `item_selection_move` gives its modifiers their meaning.

- **The preview is the cursor's entry**, and so are Edit, Open, Save as, the QR code and the text of an image: they show
  or change one entry. Ctrl and the arrows move the cursor alone, so the preview can show an entry of the selection, or
  one outside it, without changing it.
- **Copy, Pin and Remove act on the selection.** Copy of several joins their texts in the list's order, a line between
  two, as a new entry put on the clipboard (the reader's `Join`). A copy of the first entry alone, or a choice of one,
  was refused: Copy on several selected would then drop what the person chose. Pin pins them all when one is not pinned.
- **Shift+Page Up and Down stay the preview's pages**, so Shift extends with the arrows and with Ctrl+Shift+Home and
  End only (Ctrl+Home is the list's Home: the search keeps Home).
- **Escape takes several entries back to the cursor's**, then clears the search, then hides: the toolkit's rule
  (`item_selection_escape`), read by papier because the search has the keyboard.
- After Copy of several or Remove, the cursor's row is selected alone: the next Enter copies what the cursor shows.

## Thumbnails

At each build the window says which image rows in view still want a thumbnail, in place of what it said before. A row
that scrolled away is no longer asked for. The decoder shrinks each picture to 72 pixels on its shorter side; the window
keeps 300 textures, the least lately shown going first. The system's thumbnails of copied files go to the slow worker,
because a system's thumbnailer can run 30 seconds.

## The text of an image (OCR)

OCR takes a second or more, so it runs on the slow worker: one reading at a time, the newest ask first. At its start the
slow worker asks whether the system can read text (`ocr.available` loads a library); the window offers the action only
once it says so.

## The overlay (`window.overlay`)

Off by default. On, the window is a layer surface (wlr-layer-shell, the toolkit's `open_overlay`) above every window,
as a launcher's (rofi, fuzzel): the desktop dimmed, the history in a panel at the centre, the keyboard the search's from
the showing. An ordinary window is placed by the compositor, which a tiling one tiles: a person had to write a rule of
their own to float it.

- **The surface covers the output; the panel is drawn in it.** A click on the dimmed part hides the window, as Escape
  does: the panel is `.Clickable` and `.Press_Stop` (the toolkit stops a press only on a clickable box), so a press on
  it, where no control is, is never one on the dim under it. Refused: a layer surface the
  panel's size. The click beside it would reach the window below and papier would stay on top of it, and nothing
  would show that the desktop waits.
- **The keyboard is exclusive** (`Overlay_Keyboard.Exclusive`): what is typed goes to the search with no click, and no
  other window gets a key until the window hides. On-demand was refused: the overlay would take the keyboard only once
  clicked, and the shortcut's first keys would go to the window below.
- **The output is the compositor's choice at each show** (the overlay's area is left zero): the one the person works on,
  not the one where papier first showed.
- **The panel is `window.width` by `window.height`**, within the output less 2 em on each side. An overlay has no place
  and its size is its output's: `window.placement` keeps the ordinary window's, untouched by the overlay.
- **Chosen at the start** (`restart`): the window's kind is fixed when it opens. A compositor without the layer shell
  (GNOME) gets the ordinary window, and the log says why.
- The overlay opens shown (`host_open`); papier hides it before its first frame, and it shows at `app_show` as the
  ordinary window does. A hide takes its layer surface away; a show makes a new one.

The live check confirms the hide before it sends `show`. Sway's window tree omits layer surfaces even when they are
visible. Use the private compositor's Wayland trace instead: after the click, Sway destroys the only layer surface
and sends `wl_display.delete_id` for the same role ID. Read from the byte offset before the click to exclude
the hide at startup. Match complete lines in order, even when Sway writes a line in parts.
The Linux unit suite tests those boundaries without a compositor. A live test alone cannot force a split write.
The WebSocket stays open while the window is hidden, but DevTools no longer gets frames to answer `Toolkit.waitIdle`.
A subsequent `show` can clear a pending hide without unmapping the surface, so check the empty search separately.

## Installation graphics

Papier prepares the embedded installation logo and vendor mark during renderer startup. A settings or setup build
can then use the textures without creating Vulkan resources in its nonblocking scope.
Trame keeps the pixels for device recovery and retires the textures after in-flight frames finish.
The textures stay with the renderer across window resizes and hides.

## Settings changes

The settings callback records that preferences changed. The window applies the latest values after the frame.
It publishes a snapshot to the clipboard watcher's inbox. The delivery worker takes the mutex and wakes the watcher.
