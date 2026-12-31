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

On Linux and Windows, quit closes the UI post queues before detaching Setup on the UI thread. The shutdown worker
finishes Setup on that same Install object. Launch the installed copy only after the watcher releases the instance.

The startup worker must obtain the chores pool before preparing DevTools or starting profile services. If the pool
is unavailable, startup releases the instance claim without opening a window. This prevents a pool startup retry
on the interface thread. A production build can open the window with no DevTools server.

Papier owns every prepared server. After the window opens, the interface thread submits startup once. The chores
read the environment and start the loopback transport. A prepared server does not mean the endpoint is ready.

On all platforms, detach DevTools from the live history window state after the last build. This releases its edits
and accessibility capture before the window closes. If the window never opens, detach without a state. The shutdown
worker takes sole ownership of the server and finishes it before stopping the chores. This order also covers a
refused submission or quit while the transport starts.

The DevTools shutdown fixtures call `tasks.run_startup` from a fresh worker. Earlier offscreen frames mark the test
runner as an interface thread for its lifetime, so startup on that thread depends on test order. Keep window setup,
submission and shutdown on the runner because Darwin shutdown must run on the AppKit main thread.

## The second start

A second `papier` takes the instance name (`trame:instance`: a lock file and a Unix socket in `$XDG_RUNTIME_DIR`), finds it
taken, sends its command (`show`, `toggle`, `copy 42`…) and ends. The compositor binds `papier toggle`; papier binds no
global key of its own.

- A start or a command waits the toolkit's `instance.WAIT_MS_DEFAULT` (2 s) for a papier that is starting or closing;
  a silent one ends the wait at once. papier keeps no wait of its own: no command needs a shorter one.
- An installer's `--status` and `--quit` are the toolkit's `instance.running` and `instance.quit`: the running papier
  takes the toolkit's quit message as its own Quit.
- A reload reads the current preference file and reapplies the resident's startup overrides in both workers.
  The second process can change the file; its command-line overrides belong only to its own run.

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

Parse LaunchServices arguments before choosing a command. An invalid process serial reaches the usage diagnostic.
Before AppKit starts, launch and resident preparation join a worker without starting an application or opening a window.
If the main thread already built a frame, use Trame's lifecycle worker. It pumps native events without dispatching
application callbacks. The interface mark stays set. The private clipboard helper enters before either launch path.
AppKit opens the common host on the main thread. A second launch raises a visible history window without changing
its search or selection. Dock reactivation opens the hidden history when no window is visible or minimized.
AppKit restores a minimized window. Closing either window hides only that window.

The history and Settings hosts receive native menu commands between complete input builds. History commands retain
the selection and filter of the published menu. If earlier input changes either, refuse the stale command and keep
the next command eligible. A close retires the pending commands for its own window, even though Papier keeps the
host alive. Apply the hide after the frame. Open Settings after menu delivery, so it never frames on the renderer
that still owns the history input batch.

Accept Keyboard Shortcuts at its place in the menu batch. Treat the pending sheet as open for menu scope checks.
Open it in the history build before the view stack handles the next input. A history hide cancels an undelivered
request, so reopening the history does not replay it.

The hidden resident keeps its lightweight poll for hotkeys and native posts. Apply its hotkeys and menu commands in
poll order. If a command shows the history, start its next host frame on the next loop turn.

The instance name uses the data directory's device and inode. Paths with different spellings to the same directory
must share a writer. Each launch that can become the resident claims this name before any profile writer starts.
Public `list`, `get` and `copy` open a read-only snapshot and never claim the profile. Explicit `copy` uses the private
clipboard helper only after it finds a restorable entry. A resident starts recording from a change-count baseline.
The history writer reads the macOS settings only. Its startup, reload and live updates do not need window or
appearance preferences.

Trame consumes the claim even when starting the command server fails. Start the checked server before any profile
writer opens. Its handler refuses admission until the writer and application queues are ready. A successful response
means the command entered the queue, not that it ran. Malformed commands, a full queue and a stopping resident must
refuse admission, with no retry of a rejected command.

Quit closes admission before the final save. The writer cancels automatic capture and commits commands already
accepted, including local edits that still wait in the window's inbox. The reader finishes its pending file writes.
It cancels pending reads and desktop actions. The main thread closes menus, retires panels and closes every host's post
queue before it starts a shutdown worker. The worker joins producers and discards queued callbacks before the main
thread detaches any host. AppKit can complete native work during this wait without drawing frames or running
application callbacks.

Each Darwin shutdown worker has one minute to finish. Final storage writes need more time than a command exchange.
The history writer terminates and reaps its private clipboard helper before releasing its references.
If the shutdown worker cannot start, Papier reports the failure and exits.
On expiry after admission, Trame exits the process with code 124.
Both failures leave live worker dependencies in place until the process exits.

Keep the profile claim through SQLite close, the final preference and view writes, and the end of the crash session.
Keep the handler's memory alive until Trame completes the server stop.

## Updates


On Linux and Windows, Papier restarts hidden once the executable is installed and the window is hidden.
On macOS, Trame verifies the signed DMG and installs the full bundle on a worker. Hiding the window keeps the resident alive.
The user requests restart after saving or cancelling any history edit. Trame opens the installed bundle after Papier
drains accepted writes and releases the profile claim.
Verify the Trame pin with its signed-DMG fixture. On Apple Silicon, hide Papier after installation and check that the
resident stays alive. Restart from Settings and check that the new resident reads the same history.
