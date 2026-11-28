package papier

// papier on the user's desktop (gt:desktop): a launcher in the application menu with its icons, the program on the PATH
// (Windows: with papier.com beside papier.exe, its console launcher: the toolkit's build makes and embeds it; Linux: a
// link in ~/.local/bin), and the start with the session, hidden in the notification area. The install puts them in
// place for the installed copy (setup_view.odin: its dialog, the settings' Installation page, papier --install).

import "base:runtime"
import "core:os"
import "core:sync"
import desktop "gt:desktop"

ICON_PNGS := [?]desktop.Icon{
	{16, #load("../assets/logo_16.png")},
	{32, #load("../assets/logo_32.png")},
	{64, #load("../assets/logo_64.png")},
	{128, #load("../assets/logo_128.png")},
	{256, #load("../assets/logo_256.png")},
}

// The identity's derived strings are allocated: they are made once, for the whole run (the setup's jobs share them).
@(private = "file") identity: desktop.Identity
@(private = "file") identity_once: sync.Once

papier_identity :: proc() -> desktop.Identity {
	sync.once_do(&identity_once, proc() {
		id := desktop.identity_of("Froment Software", APP_TITLE, APP_NAME, runtime.heap_allocator())
		id.description = "Clipboard manager"
		id.generic_name, id.categories, id.keywords = "Clipboard Manager", "Utility;", "clipboard;history;copy;paste;"
		id.uninstall_arguments = "--setup"   // (Settings > Apps: the install's dialog, its Uninstall)
		identity = id
	})
	return identity
}

// papier's own parts of an install: the start with the session (hidden, in the notification area), papier on the PATH,
// and on Windows papier.com beside it. The places of a test (PAPIER_DESKTOP_*) come from the environment: a test's
// install never reaches the person's desktop.
papier_parts :: proc(o: ^desktop.Integration_Options) {
	o.add_to_path = true
	o.autostart = true
	o.autostart_arguments = "--hidden"
	desktop.roots_from_env(o, proc(name: string) -> string { return os.get_env(name, context.temp_allocator) })
}

