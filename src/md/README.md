# papier: intent

papier is a clipboard manager: it records each copy in a history and gives it back from a window that a shortcut shows.
This folder follows <https://srcmd.org>. It records why the code has its shape: the purpose, the decisions, the refused
alternatives, the subtle points. The user's documentation is in [docs/](../../docs/); the map of the code (the threads,
the files, the tests) is [docs/architecture.md](../../docs/architecture.md).

## Overview

- Nix reads Trame directly from the store. Trame writes native libraries and Windows runtime files to the application’s
  `build/` directory. This keeps the toolkit read-only and lets Windows tests load WARP beside their executables.

- One process starts with the session and never closes its window: it hides it. A second `papier` sends its command
  over the instance socket and ends.
- The watcher thread holds the clipboard (`src/wlclip`, Wayland data-control) and is the only writer of the history (one
  SQLite database, `src/history`).
- The window's thread draws the window and the tray. It reads nothing itself: three workers answer it.
  - The reader (`src/reader.fm`) owns the window's connection to the history: the list, the search, the selected
    entry's text, the window's file jobs.
  - The decoder (`src/decoder.fm`) decodes the selected image, its QR code and the thumbnails.
  - The slow worker (`src/slow.fm`) does what takes seconds: OCR, the system's thumbnails of copied files.
- Each worker is a `tasks.Job` on a pool of one thread of its own (`trame:tasks`): an ask while a run waits adds nothing, an
  ask during a run makes one more run.
- On macOS, a startup worker claims the instance before AppKit opens the common history window.
  The clipboard watcher and the reader run off the main thread.

## State machines

- The window: hidden, shown behind another window, or shown with the keyboard, driven by an ordered queue of commands
  (show, hide, toggle, reload, quit). Toggle hides only the last state; it brings the second one to the front.
- The history's version: the watcher bumps it after each transaction; the window asks for the list when it moves.
- A search: each query has a number; only the newest query's view is applied.
- The selected entry: loading, then loaded; an edit asked while loading starts when the text comes.
- The update: `trame:update` runs through `prefs_page.Updates`. On Linux and Windows, Papier restarts at the next hide
  after installation. On macOS, it waits for the user's restart request.

## Subtleties

The Licence page shows the seven-day trial. Expiry leaves preference saves and shutdown unchanged.
Tests, screenshots and temporary profiles keep the licence in memory so they cannot start the installed copy's trial.

- The window's thread touches no disk, network, process or blocking call, and does no work in proportion to the
  history in a frame. On Linux and Windows, startup still reads the window's state and preferences before opening it.
  A drag out of the list runs the system's loop, which blocks by nature.
- The three workers are separate so that none waits behind another: an OCR of seconds never delays a preview.
- Run history and file fixtures on a worker. An offscreen frame marks its thread as an interface thread until the thread ends.
- A new list and its view come together in one hold of the mailbox: the window never shows one list with the view of
  another.
- A copy from papier's own source is not recorded again; an empty selection gets the last entry back.
- At rest every thread sleeps: 0 % CPU, hidden or shown (the caret's blink aside).

On a tag push, publication requires the master CI run for the same commit.
The Linux package also runs tests in Debian, where the shipped binary links against the target glibc.
Release builds omit Trame's debug window and DevTools endpoint. They also reject development licences.
Keep the optimised build for CDP automation at a separate path so tests and screenshots cannot replace the release binary.

The site takes its download version from the changelog. Packaging can still be in progress when master changes.
Keep the current site until Trame verifies all three downloads. Each platform has a signed update manifest.

Keep the release commit and tag local until the maintainer pushes the commit to master.
A signed tag must identify the exact commit that passed master CI and the Apple Silicon installation tests.
Publish all three platforms together so clients never see a stable version with a missing update manifest.
Keep screenshots separate from the disk image. The signer needs only the tested image and its checksum.
Refuse a changed tag or an existing draft to avoid replacing files that clients already trust.

On macOS, the release DMG and its SHA-256 file must agree with the release metadata.
The app has a local signature. Explain the first launch warning before users install it.
Keep the download links in the HTML. A desktop hint can add a shortcut, but every file must remain reachable
without JavaScript. Let mobile and unknown browsers choose instead of guessing their operating system.
Keep Apple's explanation next to the first-launch warning. The signature does not establish notarization.
After a release, rebuild from the current master so a delayed notification cannot restore an older page.

## Mac installation

Keep the spiral notebook in the Papier repository. The image contains the product name and installation text.
Trame supplies the Finder layout. Keep the artwork outside the signed application.

## File Index

- [infrastructure/distribution-notices.md](infrastructure/distribution-notices.md): which notices ship and why their
  source check runs separately from packaging
- [infrastructure/one-process.md](infrastructure/one-process.md): why one resident process that hides its window, the
  second start, what the shortcut does (hide, show or bring to the front), the order of show and hide, the switch to an
  update
- [infrastructure/macos-verification.md](infrastructure/macos-verification.md): why installed-app checks and private
  protocol fixtures run separately, and how the runner keeps the pasteboard and profile disposable
- [features/clipboard.md](features/clipboard.md): data-control instead of a focused window, papier's own copies, an
  empty selection, what a copy becomes (`plan_capture`, `classify`)
- [data/history.md](data/history.md): the SQLite model (entries, reps, blobs by hash, full-text texts), one writer, one
  transaction per change, keys, limits, the import of 0.4
- [features/window.md](features/window.md): the list that folds to a rail beside the preview; how the window stays
  consistent with late answers: the list and its view,
  the numbered search, the selected entry (its form, Markdown's tables and diagrams), thumbnails, OCR; the overlay
  (`window.overlay`): a layer surface over the output, the panel in it, the keyboard its own
- [features/palette.md](features/palette.md): the toolkit's palette, what papier fills (`>`, `:`) and why no `@`,
  what can act as a version, the usage memory
