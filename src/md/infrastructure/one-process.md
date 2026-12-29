# One resident process

## Why one process

A clipboard manager on Wayland must hold a data-control connection for the whole session, and its window must come fast.
So papier is one process that starts with the session (`papier --hidden`) and never closes its window: it hides it.

- A hidden window keeps the GPU device, the fonts and the history in memory: `papier toggle` shows it in a few
  milliseconds (a new surface and its first configure, then a frame).
- trame's `host_hide` / `host_show` do this. On Wayland the surface and its role go at the hide and new ones come
  at the show, so no state of the last frames waits in the compositor.

## The compositor's close

A window manager's "close window" key (xdg_toplevel.close, WM_CLOSE) hides the window as Escape does: the window is
never closed. The toolkit marks the window closed when the request comes; `host_frame` takes the close back
(`cancel_close`) and calls the host's `close_asked`, which is papier's hide.

- So the loop gives a shown window its frame whatever `is_closed` says. A loop that skipped the frame of a closed window
  never took the close back: the close ended every wait at once, no frame freed the temporary memory, and papier spun,
  its window frozen and its memory growing by tens of megabytes a second. `papiertool live` closes the window through
  sway (`swaymsg kill`) and checks that it hides and comes back.

## The second start

A second `papier` takes the instance name (`trame:instance`: a lock file and a Unix socket in `$XDG_RUNTIME_DIR`), finds it
taken, sends its command (`show`, `toggle`, `copy 42`…) and ends. The compositor binds `papier toggle`; papier binds no
global key of its own.

- A start or a command waits the toolkit's `instance.WAIT_MS_DEFAULT` (2 s) for a papier that is starting or closing;
  a silent one ends the wait at once. papier keeps no wait of its own: no command needs a shorter one.
- An installer's `--status` and `--quit` are the toolkit's `instance.running` and `instance.quit`: the running papier
  takes the toolkit's quit message as its own Quit.

## What the shortcut does

`toggle` hides the window only when it is shown and has the keyboard (the platform window's `active`: its focus or
activation events). A window shown behind another, because the person clicked elsewhere, comes to the front with the
keyboard; a hidden one is shown. A toggle that looked at visibility alone hid the window the person was calling back.

- Bringing a shown window to the front needs the compositor's consent on Wayland: the second start hands the launch's
  activation token (`XDG_ACTIVATION_TOKEN`, else `DESKTOP_STARTUP_ID`) with its verb, and the running papier activates
  its surface with it (`platform.raise_window_token`). A show of a hidden window uses the same token. On Windows the
  second start allows the running one the foreground (`instance`: `AllowSetForegroundWindow`); papier's own hotkey is
  its own input, so it may take the foreground.
- A raise keeps what the window shows (the search, the selection): it is the same look, brought back. Only a show of a
  hidden window starts a new look.
- The tray's click toggles by visibility alone: the click takes the keyboard from the window first (the taskbar's), so
  the focus rule would never hide it.
- The tray's menu holds only "Show the history" and "Quit Papier". Clearing the history was removed from it: a single
  accidental click in a compact notification-area menu wiped every non-pinned entry without confirmation. Clearing stays
  in the command palette and `papier clear`.

## The order of show and hide

The window asks the watcher by one queue (copy, pin, delete, clear) and the watcher asks it by another (show, hide,
toggle, reload, quit). Both are in order: a hide then a show that come between two steps of the loop end shown.

## The macOS window

On macOS, the history window uses Trame's instance key for the path to the history directory.
Use Trame's launch argument parser before selecting a command. An invalid process serial must reach
the usage diagnostic instead of opening the user's history.
A joined startup worker resolves the full history path and claims the name or forwards the launch.
It prepares the catalogue once for the current system language. AppKit opens the window on the main thread.
The startup worker leaves the claimed name and path in stable memory for the session worker.
If AppKit cannot open the window, the session worker releases the claim before the process exits.
Otherwise the session worker starts the instance service and the snapshot reader while AppKit pumps events.
The window can show its loading state before the reader is ready. It reads the mailbox only after the worker publishes readiness.
A second launch for that path raises the window without replacing its selection or reopening the snapshot.
Ignore the legacy process serial number that LaunchServices can put before the app's arguments.
macOS does not start a clipboard watcher.

On close, take the window off screen and release its borrow of the snapshot order. The session worker
then stops the reader, finishes any accepted restore and releases the instance name. A late result has
no window to update. AppKit continues to pump events until the worker releases its references.
Drain queued font completions after stopping the instance service so Trame can destroy the host without
waiting for font jobs or processing a late launch.

## Updates


Once a new program is in place, papier ends as soon as its window is hidden, and `host.restart_after_exit` starts the
executable path captured at start hidden (`--hidden`) in `host.program_end`, after the session ends: the person never
sees the switch.
