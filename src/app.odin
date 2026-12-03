package papier

// The running papier: one process for the session. Its watcher thread keeps the history (watcher.odin); its window lists
// it (view.odin) and is hidden rather than closed, so that it comes back in a few milliseconds: no new process, device,
// fonts or history to read. A second `papier` hands "show" to this one over the instance socket and ends.
//
// The window's loop: visible, the host's frames; hidden, a wait on the window (a wake of the watcher, the tray) with no
// frame (a hidden window's frame would wait for a screen it is not on).

import "core:fmt"
import "core:log"
import "core:slice"
import "core:time"
import cli "gt:cli"
import config "gt:config"
import crash_bar "gt:crash_bar"
import "gt:devtools"
import "gt:font"
import "gt:host"
import i18n "gt:i18n"
import instance "gt:instance"
import ocr "gt:ocr"
import "gt:platform"
import prefs_page "gt:prefs_page"
import "gt:render"
import setup "gt:setup"
import "gt:ui"
import lucide "gt:lucide"
import papier_update "update"

// papier's own texts in each language it speaks besides English (the toolkit's are the toolkit's).
PROGRAM_CATALOGUES :: []i18n.Catalog{{"fr", #load("../i18n/fr.txt", string)}}

Filter :: enum u8 { All, Text, Images, Files, Pinned }   // (Pinned last: a system with no pins shows the others)

// Whether entries can be pinned: Windows's history has pins of its own, which it does not let a program read or set.
PINS :: ODIN_OS != .Windows
// The filters shown.
when PINS { FILTER_COUNT :: int(Filter.Pinned) + 1 } else { FILTER_COUNT :: int(Filter.Pinned) }


// The tray menu's items.
Tray_Item :: enum { None, Show, Quit }

// Frames owed at a show (what it set off settles: the layout, the reveal of the selected row).
FRAMES_AT_SHOW     :: 4

App :: struct {
	shared:     host.Shared,
	main:       host.Host,
	icons:      font.Font_Id,   // Lucide (icons.odin)
	mono:       font.Font_Id,   // papier's own face of a text entry (Standard_Targets.faces; drawn: ui.mono_font())
	prefs:      config.Prefs,
	prefs_writer: config.User_Writer,   // the preferences file, written off the window's thread when they change
	prefs_path: string,                 // the preferences file, at the settings' foot (owned)
	standard:   prefs_page.Standard_Watch,   // the toolkit's standard settings, applied as they change
	themes_file: prefs_page.Themes_File,     // papier's themes, then the user's own (themes.txt beside the preferences)
	licence:    prefs_page.Licence,     // licence.odin: the settings' Licence page
	settings:   Settings,
	announcer:  ui.Announcer,           // where "Copied", "Saved"... are said (general.messages)
	crash_bar:  crash_bar.Bar,          // the last session's crash, said in a bar at the top of the window
	save_id:    u64,                    // the entry a Save as dialog is open for (entry_save_as)
	watcher:    Watcher,
	decoder:    Decoder,            // the pictures of the preview (decoder.odin)
	slow:       Slow,               // the text of an image, the thumbnails of files (slow.odin)
	ocr_offered: bool,              // the slow worker said the system reads text (OCR)
	markdown_source: bool,          // Markdown is shown as its source, not rendered (the session's choice)
	ocr_reading: u64,               // the image whose text is being read (0: none; app_ocr_follow)
	tray:       ^platform.Tray,
	tray_language: u32,             // i18n.version() of the tray menu's texts
	devtools:   ^devtools.Server,   // TOOLKIT_DEVTOOLS=<port>: driven and captured over the Chrome DevTools Protocol
	theme_shown: ui.Theme_Shown,    // the theme, mode and finish shown (ui.theme_show)
	visible:    bool,
	hide_due:   bool,               // app_hide was asked: the window goes after this frame
	quit:       bool,
	remembered: Window_State,       // the list's width and fold (state.odin)
	state_due:  bool,               // the build changed `remembered`: the loop writes it after the frame
	list_width: f32,                // the list's width in this build, frame pixels (its rail's when folded)
	placement:  prefs_page.Placement_Keeper,   // the window's place, the toolkit's window.placement
	overlay:    bool,                          // the window is an overlay (window.overlay, and the compositor has the layer shell)

	// the history, as the reader reads it (the watcher writes it): the window's thread touches no file (reader.odin)
	reader:     Reader,
	list:       History_List,       // the list shown (the reader's heap)
	list_next:  History_List,       // a newer list, while it waits for the view of the newest query (has_list_next)
	has_list_next: bool,
	seen:       u64,                // the watcher's version last asked of the reader
	exit:       cli.Exit,

	// the interface
	search:     ui.Line_Edit,
	search_key: ui.Key,
	query:      string,             // what `shown` was filtered with (owned)
	query_seq:  u64,                // the last query sent to the reader (a view of an older one is not applied)
	filter:     Filter,
	vl:         ui.Virtual_List,
	shown:      [dynamic]int,       // the entries the search and the filter keep: indices in list.entries
	ids:        [dynamic]u64,       // their ids (the list's row identities)
	ids_version: u64,               // moves each time `ids` changes (the list compares no ids then)
	view:       View,
	loaded:     Loaded_Entry,       // the reader's last answer for the selected entry (the reader's heap)
	drag:       Drag_Out,           // an entry dragged out of the list (drag.odin)
	thumbs:     Thumbs,             // the list's thumbnails (thumbs.odin)
	views:      ui.Views,           // the dialogs, wherever the user puts them, and how each was last shown (views.txt)
	palette:    ui.Command_Palette, // Ctrl+K: the toolkit's, over the actions and the settings (actions.odin)
	palette_state: Palette_State,   // what papier gives it
	sheet:      ui.Shortcuts_Sheet, // F1: the sheet of the keys
	keymap:     ui.Keymap,          // the person's keys and aliases (keys.custom, keys.aliases), set from the palette
	qr:         Qr_View,            // an entry as a QR code (qr.odin)
	menu:       Entry_Menu,         // the entry's menu (entry_menu.odin)
	edit:       Edit,               // the edit view (edit.odin)
	settings_open: bool,            // the settings in place of the history (settings_view.odin)
	settings_page: prefs_page.Page,
	sel_rect:   ui.Rect,            // the selected row, as last built (where the Menu key opens the menu)
	room:       f32,                // the page's width at this build (the window's, but what views docked at a side take), logical pixels
	install:    prefs_page.Install, // the install: its offer, its dialog, the settings' page (setup_view.odin)
	changelog:  prefs_page.Changelog, // What's new: CHANGELOG.md on a page of the settings, said once after an update
	logo_made:  bool,               // the install's logo and vendor mark are made (setup_logo; kept in `install`)
	launch_after: string,           // this program again after an update, started once this one has ended (owned; "": none)
	launch_hidden: bool,            // and in the notification area (an update: updates.odin)
	updates:    prefs_page.Updates, // updates.odin
	hotkey_held: bool,              // Windows: window.shortcut is registered
	shortcut_problem: string,       // why it is not (owned; "": it is)
	status:     string,             // a message for the status bar (owned), until status_until (ui clock, ms)
	paste_due:  bool,               // the paste keys wait for the focus to be back in another window (app_paste_follow)
	paste_asked: time.Tick,         // when they were asked
	status_until: f64,
}

app_run :: proc(prefs: ^config.Prefs, hidden: bool, owner: instance.Owner, setup_asked := false) -> cli.Exit {
	// (the running papier's errors go to its log, written by a thread of its own; echoed on the standard error for a
	// terminal and the live tests; the log and the crash reports are read and written here, before the window exists)
	p := host.program_start({name = APP_NAME, folder = APP_FOLDER, version = APP_VERSION})
	context.logger = p.logger
	defer host.program_end(&p)   // (each return of this procedure is a clean end)
	app := new(App)
	defer free(app)
	crash_bar.init(&app.crash_bar, p.last_crash)
	app.prefs = prefs^
	prefs^ = {}
	app.settings = prefs_read(&app.prefs)
	// (the toolkit follows general.menu and general.autostart for the installed copy; the announcer is made with the
	// window below, before the install's reading can end)
	prefs_page.install_init(&app.install, &app.prefs, setup_options(), &app.announcer)
	// (general.language is in the registry now, and nothing is shown yet: every text from here on is in its language)
	prefs_page.language_start(&app.prefs, PROGRAM_CATALOGUES)
	config.user_writer_start(&app.prefs_writer, &app.prefs, prefs_file())
	app.prefs_path = prefs_file(context.allocator)
	// (no file read here: the user's themes come at the first builds, read by a task)
	prefs_page.themes_file_init(&app.themes_file, themes_file(), themes())
	// (read here, on this thread, before the window exists: they size it; from now on the reader does the files)
	app.remembered = state_load()
	app.ids_version = 1   // (0 would tell the list to compare the ids)

	platform.set_app_id(APP_NAME)
	platform.dragdrop_thread_init()   // (Windows: OLE, for an entry dragged out: drag.odin)
	if !app_open_window(app) {
		log.error("papier: no window")
		return .Failed
	}
	h := &app.main
	win := h.win
	// (the views' memory read here, before the loop, as the window's state is; written on its own thread from now on)
	ui.views_init(&app.views, {path = views_path()})
	ui.set_views(&h.state, &app.views)
	ui.views_set_windows(&app.views, host.view_windows(h.shared))
	// (the actions' ids known before the first command_pressed: else a person's key would not act in the first frames;
	// standard_watch reads keys.custom and keys.aliases into the keymap below)
	ui.keymap_known(&app.keymap, slice.enumerated_array(&ACTIONS))
	ui.keymap_use(&h.state, &app.keymap)
	ui.set_logo(&h.state, {ICON_PNGS[1].png, ICON_PNGS[2].png, ICON_PNGS[3].png})
	qr_register(app)
	// (a message said between two builds, a task's result, shows in this window's state)
	app.announcer = {mode = app.settings.messages, window = win, state = &h.state}
	app.icons, _ = font.load_embedded(&app.shared.fonts, lucide.DATA)
	app_fonts(app)
	// (the zoom, the density, the scrolling, the delays, the text's rendering...: applied now, then each as it changes)
	prefs_page.standard_watch(&app.standard, &app.prefs, &h.state, app_standard_targets(app))
	licence_init(app)
	// (Lucide: the icons of the palette and of the menus; the widgets' own marks have the toolkit's font)
	h.state.icon_font = app.icons
	app.vl.multi = true   // (Ctrl and Shift clicks and keys select several entries: Copy, Pin and Remove act on them)
	h.params = app_params
	h.input = app_input
	// (a close, the compositor's or the title bar's, hides the window: papier lives in the tray)
	h.close_asked = proc(h: ^host.Host) { app_hide((^App)(h.user)) }
	app.devtools = devtools.start_from_env(win, "papier")
	h.before_input = proc(h: ^host.Host) { app := (^App)(h.user); devtools.service(app.devtools, &h.state, &app.shared.r) }
	// (the window where it was, at its size: the toolkit's window.placement; Wayland places it itself. An overlay is
	// the size of its output: it has no place of its own, and keeps the ordinary window's)
	if !app.overlay { prefs_page.placement_restore(&app.placement, &app.prefs, win) }

	// (the reader opens the history on its thread: the first list comes as a view, or why it cannot be opened)
	reader_start(&app.reader, win, history_dir(app.settings.persist))
	if !watcher_start(&app.watcher, owner, win, &app.prefs) {
		reader_stop(&app.reader)
		log.error("papier: the clipboard watcher cannot start")
		return .Failed
	}
	decoder_start(&app.decoder, win)
	slow_start(&app.slow, win)
	app_shortcut(app)
	// (which copy runs comes with the install's reading below: updates_follow applies update.auto once it is known)
	prefs_page.updates_start(&app.updates, {
		product = papier_update.PRODUCT, repository = "sachahjkl/papier", version = APP_VERSION,
		prefs = &app.prefs, install = &app.install, state = &h.state, window = win,
	})
	// (the install read on a task: it says which copy runs; offered on Windows, at a start that shows the window)
	prefs_page.install_offer(&app.install, &h.state, offer = ODIN_OS == .Windows && !hidden && !setup_asked)
	// (after an update, once: a message that stays opens the settings at What's new)
	app.changelog.english = CHANGELOG
	prefs_page.changelog_after_update(&app.changelog, &app.prefs, APP_VERSION, &app.announcer, proc(user: rawptr) {
		app := (^App)(user)
		app.settings_open = true
		prefs_page.show(&app.settings_page, &app.prefs, settings_options(app), prefs_page.CHANGELOG_PAGE)
	}, app)
	// (the settings source points at the page's options: the updater and the install are made now)
	palette_init(app)
	app.tray = platform.tray_create(win, LOGO_PNG, APP_TITLE)
	app_tray_menu(app)

	// (hidden at start: the window is made and never shown, it has had no frame: nothing to take off the screen)
	if !hidden { app_show(app) }
	if setup_asked { setup_open(app) }
	for !app.quit {
		if app.visible {
			host.hosts_wait({h})
		} else {
			// (a paste waiting for the focus: woken to look again, at most PASTE_LOOK_MS later)
			platform.wait_event(win, app.paste_due ? PASTE_LOOK_MS : 0)
			// (what came while hidden is nothing for the interface, but the shortcut)
			for e in platform.poll_events(win, false) { if e.kind == .Hotkey { app_toggle(app) } }
		}
		app_requests(app)
		app_paste_follow(app)
		app_tray(app)
		app_updates_follow(app)
		// (the window's place kept as it moves, while it is shown: hidden, it is where it was left)
		if app.visible && !app.overlay { prefs_page.placement_track(&app.placement, &app.prefs, win, ui.now_ms()) }
		config.user_writer_save(&app.prefs_writer, &app.prefs)
		if config.user_writer_failed(&app.prefs_writer) { say(app, i18n.tr("The preferences cannot be written")) }
		if app_follow_reader(app) { host.host_settle(h) }
		if view_decoded(app) { host.host_settle(h) }
		if app_ocr_follow(app) { host.host_settle(h) }
		if thumbs_take(app) { host.host_settle(h) }
		// (a window the compositor asked to close still has its frame: host_frame takes the close back and calls
		// close_asked, which hides it. Skipped, the close stayed, every wait ended at once, and the loop spun without
		// a frame to free its temporary memory)
		if app.visible && !app.hide_due && !app.quit { host.host_frame(h) }
		// (the fold or the width the frame changed: a write is the reader's, never the build's)
		if app.state_due { app.state_due = false; state_write(app) }
		drag_run(app)
		if app.hide_due { app_hide_now(app) }
	}

	app_remember(app)
	prefs_page.updates_stop(&app.updates)
	watcher_stop(&app.watcher)   // (the instance is let go: the installed copy, started below, is the running papier)
	decoder_stop(&app.decoder)
	slow_stop(&app.slow)
	reader_stop(&app.reader)     // (after app_remember: the state it asked to write is written first)
	devtools.stop(app.devtools)
	view_clear(app)
	thumbs_destroy(app)
	setup_logo_destroy(app)
	// (a Save as dialog's answer comes to the window's state: the chores end before it does)
	ui.chores_stop()
	prefs_page.install_end(&app.install)   // (its thread waited for, before the window's State goes)
	prefs_page.changelog_destroy(&app.changelog)
	crash_bar.destroy(&app.crash_bar)
	// (after the last build, while the window's State is there: which views were open is written, their windows close)
	ui.views_destroy(&app.views)
	host.host_close(h)
	// (the instance is let go (watcher_stop): the installed copy the install's dialog opened is the running papier now)
	prefs_page.install_launch(&app.install)
	launch, launch_hidden := app.launch_after, app.launch_hidden
	app.launch_after = ""
	exit := app.exit
	app_free(app)
	if launch != "" {
		if !setup.launch(launch, launch_hidden ? []string{"--hidden"} : nil) { log.errorf("papier: %s does not start", launch) }
		delete(launch)
	}
	return exit
}

// The window: an overlay when window.overlay asks it and the compositor has the layer shell, else the ordinary window.
// An overlay shows at once (host_open): it is hidden again before its first frame, and shows as the ordinary one does,
// at app_show. Its keyboard is its own from its showing (Exclusive), as a launcher's: the search takes what is typed.
@(private = "file")
app_open_window :: proc(app: ^App) -> bool {
	if app.settings.overlay {
		o := host.Open_Options{title = APP_TITLE, overlay = true, overlay_keyboard = .Exclusive}
		if host.host_open(&app.main, &app.shared, o, view_build, app) {
			app.overlay = true
			host.host_hide(&app.main)
			return true
		}
		log.warn("papier: no overlay window (the compositor has no layer shell): the ordinary window")
		app.main = {}
	}
	return host.host_open(&app.main, &app.shared, {title = APP_TITLE, size = app.settings.size, integrated_title = !app.settings.system_title}, view_build, app)
}

@(private = "file")
app_free :: proc(app: ^App) {
	history_list_free(&app.list)
	if app.has_list_next { history_list_free(&app.list_next) }
	loaded_free(&app.loaded)
	drag_reset(app)
	delete(app.shown)
	delete(app.ids)
	delete(app.query)
	delete(app.status)
	delete(app.prefs_path)
	// (the chores have stopped: no task of theirs is on its way)
	prefs_page.themes_file_destroy(&app.themes_file)
	licence_destroy(app)
	ui.line_edit_destroy(&app.search)
	ui.vlist_destroy(&app.vl)
	ui.palette_destroy(&app.palette)
	ui.shortcuts_sheet_destroy(&app.sheet)
	qr_destroy(app)
	entry_menu_free(&app.menu)
	ui.text_edit_destroy(&app.edit.area)
	prefs_page.destroy(&app.settings_page)
	delete(app.launch_after)
	delete(app.shortcut_problem)
	settings_free(&app.settings)
	prefs_page.standard_unwatch(&app.standard)
	ui.keymap_destroy(&app.keymap)   // (after standard_unwatch: its changes no longer reach the keymap)
	config.user_writer_stop(&app.prefs_writer, &app.prefs)   // (the last change written)
	prefs_page.placement_keeper_destroy(&app.placement)
	config.prefs_destroy(&app.prefs)
}

// What the standard settings reach besides the interface: the renderer, the fonts, the host's partial redraw, and
// papier's own monospace face, which the monospace setting's Default draws in (the families chosen are the toolkit's
// to load and apply, live).
@(private = "file")
app_standard_targets :: proc(app: ^App) -> prefs_page.Standard_Targets {
	return {renderer = &app.shared.r, fonts = &app.shared.fonts, partial_redraw = &app.main.partial_redraw, pacer = &app.main.pacer, faces = #partial [ui.Text_Face]font.Font_Id{.Mono = app.mono}, keymap = &app.keymap}
}

// papier's own faces, and the emoji file the user named (read at the start). Found before the window's loop: the
// system's monospace and the emoji file are read here, the start-up's exception to "no file on this thread".
@(private = "file")
app_fonts :: proc(app: ^App) {
	fonts := &app.shared.fonts
	app.mono = mono_font(fonts)
	if path := config.string_of(&app.prefs, prefs_page.EMOJI_FONT_PREF); path != "" { font.set_emoji_source(fonts, path) }
}

// papier's face of the texts shown as they are (an entry's text, code, a diff): the system's monospace, drawn for its
// screens (the embedded one is thin at small sizes), the first of MONO_FAMILIES it has, else the embedded one.
@(private = "file")
mono_font :: proc(fonts: ^font.State) -> font.Font_Id {
	families := MONO_FAMILIES
	for family in families {
		if id, ok := font.load_system(fonts, family); ok { return id }
	}
	id, _ := font.load_embedded(fonts, font.FALLBACK_MONO_DATA)
	return id
}

// What each build is given: the palette and the base style of the preferences.
@(private = "file")
app_params :: proc(h: ^host.Host, bp: ^ui.Build_Params) {
	app := (^App)(h.user)
	// (applied only when it changes, or the system goes light or dark: a palette applied starts a cross-fade)
	// (the user's themes read again show at once: theme_show compares the theme's colours too)
	choice := prefs_page.appearance_choice(app.settings.look)
	if ui.theme_show(&app.shared.theme, app.themes_file.all[:], choice, &app.theme_shown, render.blend_space(&app.shared.r)) {
		platform.set_dark_title(h.win, !app.theme_shown.light)
		app.view.runs_for = {}   // (the code's colours are the theme's)
	}
	bp.base = ui.Style{pref = {.X = ui.text_size(), .Y = ui.px(28)}, font = app.shared.font, font_size = app.settings.look.font_size, text_pad = 6, cursor = .Arrow}
}

// The window's input before the interface: the hotkey shows or hides the window.
@(private = "file")
app_input :: proc(h: ^host.Host, events: []platform.Event) -> []platform.Event {
	app := (^App)(h.user)
	out := make([dynamic]platform.Event, 0, len(events), context.temp_allocator)
	for e in events {
		if e.kind == .Hotkey { app_toggle(app); continue }
		append(&out, e)
	}
	return out[:]
}

// Shows the window as a new look at the history: the newest first, the search empty, the keyboard in it.
app_show :: proc(app: ^App) {
	// (Windows: the system's history is read again, now that papier is in the foreground; it comes as a reload)
	watcher_send(&app.watcher, {verb = .Refresh})
	app_reload(app)
	// a new look, unless the window is shown and stays so (a hide asked in this step, then a show: a new look, in place)
	if !app.visible || app.hide_due {
		edit_end(app)
		app.settings_open = false   // (a new look is at the history, not at what was open when it hid)
		app.menu.close_due = true   // (closed at the next build: the interface is only touched from inside one)
		ui.line_edit_clear(&app.search)
		delete(app.query)
		app.query = ""
		app.filter = .All
		// (the rows shown until the new view comes start at the top too)
		select_row(app, 0)
		ui.vlist_scroll_to(&app.vl, 0)
		refilter(app, reset = true)
	}
	app.hide_due = false
	// (Windows: on the screen the user works on, not the one it was last shown on: window.follow)
	platform.move_to_active_monitor(app.main.win, app.settings.follow)
	if app.visible {
		token := watcher_take_token(&app.watcher)
		defer delete(token)
		platform.raise_window_token(app.main.win, token)
		app.main.settle = max(app.main.settle, FRAMES_AT_SHOW)
		return
	}
	host.host_show(&app.main)
	// the keyboard: a compositor may not focus a new window by itself (ShojiWM's Windows 7 configuration); with the
	// token a second start handed, a strict one does too
	token := watcher_take_token(&app.watcher)
	defer delete(token)
	platform.raise_window_token(app.main.win, token)
	app.visible = true
	app.main.settle = max(app.main.settle, FRAMES_AT_SHOW)
}

// The entry is on the clipboard: the window goes (if it has not), and papier presses the paste keys for the program that
// has the keyboard again, the one papier was called from. The hide goes to the compositor before the keys, on the same
// connection: the keys reach that program, not papier.
@(private = "file")
app_paste :: proc(app: ^App) {
	if app.visible { app_hide_now(app) }
	app.paste_due, app.paste_asked = true, time.tick_now()
	app_paste_follow(app)
}

// How long the paste keys wait for the compositor to give the focus back to another window, and how often the loop
// looks while they wait.
PASTE_FOCUS_WAIT_MS :: 500
PASTE_LOOK_MS       :: 20

// The paste keys, once the focus is in another window: keys sent at once, as the window goes, reached no program on a
// compositor that gives the focus back a moment later (ShojiWM). Where the compositor lists the session's windows
// (platform.toplevels), they wait until one of another program is active, PASTE_FOCUS_WAIT_MS at most; elsewhere they go
// at once.
@(private = "file")
app_paste_follow :: proc(app: ^App) {
	if !app.paste_due { return }
	waited := time.duration_milliseconds(time.tick_since(app.paste_asked))
	windows := platform.toplevels(app.main.win, context.temp_allocator)
	back := len(windows) == 0   // (no list: nothing to wait for)
	for t in windows { if t.active && t.app_id != APP_NAME { back = true; break } }
	if !back && waited < PASTE_FOCUS_WAIT_MS { return }
	app.paste_due = false
	hk, ok := platform.hotkey_parse(app.settings.paste_keys)
	if !ok { log.errorf("papier: paste.keys: %q is not a key combination (Ctrl+V, Ctrl+Shift+V, Shift+Insert...)", app.settings.paste_keys); return }
	if !platform.send_hotkey(app.main.win, hk) {
		log.error("papier: the entry is on the clipboard, but this desktop lets no program press keys for another (Wayland: zwp_virtual_keyboard_v1): paste it yourself")
	}
}

// What the shortcut does to the window.
Toggle_Act :: enum { Show, Raise, Hide }

// The shortcut's decision. A window shown behind another (the person clicked elsewhere) is what they want back: it
// comes to the front, as a hidden one is shown. Only the window they are in goes.
toggle_act :: proc(shown, focused: bool) -> Toggle_Act {
	if !shown { return .Show }
	return focused ? .Hide : .Raise
}

// The shortcut (Windows' hotkey, `papier toggle`). `by_visibility`: the tray's click, which takes the keyboard from the
// window before it comes (the taskbar's), so it hides a shown window whatever has the keyboard.
app_toggle :: proc(app: ^App, by_visibility := false) {
	shown := app.visible && !app.hide_due
	// (the platform's `active`: the window has the keyboard, set by its focus or activation events; false once hidden)
	focused := by_visibility || (app.main.win != nil && app.main.win.active)
	switch toggle_act(shown, focused) {
	case .Hide:         app_hide(app)
	case .Show, .Raise: app_show(app)   // (shown: raised with the second start's token, the search kept)
	}
}

// The id of papier's hotkey (platform.hotkey_register).
HOTKEY_ID :: 1

// The shortcut that shows the history from any program (window.shortcut), registered again when it changes. Linux has
// none of papier's own: the compositor binds `papier toggle` (docs/usage.md).
@(private = "file")
// What went wrong is kept for the settings (under the shortcut's line) and said in the status bar: a program of the
// windows subsystem has no console where an error would be read.
app_shortcut :: proc(app: ^App) {
	when ODIN_OS == .Windows {
		win := app.main.win
		platform.hotkey_unregister(win, HOTKEY_ID)
		app.hotkey_held = false
		delete(app.shortcut_problem)
		app.shortcut_problem = ""
		hk, ok := platform.hotkey_parse(app.settings.shortcut)
		switch {
		case !ok:
			app.shortcut_problem = fmt.aprintf(i18n.tr("%q is not a shortcut: click the field and press the keys."), app.settings.shortcut)
		case !platform.hotkey_register(win, HOTKEY_ID, hk):
			app.shortcut_problem = fmt.aprintf(i18n.tr("%s cannot be used: Windows or another program holds it, or this keyboard has no such key. Choose other keys."), platform.key_text(hk))
		case:
			app.hotkey_held = true
		}
		if app.shortcut_problem != "" {
			log.errorf("papier: window.shortcut: %s", app.shortcut_problem)
			say(app, i18n.tr("The shortcut does not work: %s"), app.shortcut_problem)
		}
	}
}

// While a field of the settings records keys, papier lets its shortcut go (Windows would take the very keys being
// recorded), and holds it again after. Called at each build.
app_shortcut_follow :: proc(app: ^App) {
	when ODIN_OS == .Windows {
		recording := ui.hotkey_recording()
		if recording && app.hotkey_held {
			platform.hotkey_unregister(app.main.win, HOTKEY_ID)
			app.hotkey_held = false
		} else if !recording && !app.hotkey_held && app.shortcut_problem == "" {
			app_shortcut(app)
		}
	}
}

// The window goes at the end of this step of the loop: a build asks it (a key, a button), and the frame that asked ends
// first.
app_hide :: proc(app: ^App) {
	if app.visible { app.hide_due = true }
}

@(private = "file")
app_hide_now :: proc(app: ^App) {
	app.hide_due = false
	if !app.visible { return }
	app_remember(app)
	host.host_hide(&app.main)
	app.visible = false
	view_clear(app)   // (its texture is the GPU's memory, for an entry that may be gone at the next show)
}

// What the window remembers: its place and size (the toolkit's window.placement, written with the preferences), the
// list's width and fold (state.odin).
@(private = "file")
app_remember :: proc(app: ^App) {
	win := app.main.win
	if win == nil || !platform.is_window_visible(win) { return }
	if !app.overlay { prefs_page.placement_keep(&app.placement, &app.prefs, win) }
	state_write(app)
}

// The history again when the watcher wrote it: asked of the reader, whose list comes with its view (app_follow_reader).
@(private = "file")
app_reload :: proc(app: ^App) {
	v := watcher_version(&app.watcher)
	if v == app.seen { return }
	app.seen = v
	reader_reload(&app.reader, v)
}

// What the reader put in its mailbox since the last turn of the loop. True when something shown changed.
@(private = "file")
app_follow_reader :: proc(app: ^App) -> bool {
	res := reader_take(&app.reader)
	defer reader_results_free(&res)
	changed := false
	if res.failed {
		log.errorf("papier: the history cannot be opened: %s", res.failure)
		app.exit = .Failed
		app.quit = true
	}
	// (a list waits for the view of the newest query: never a view of one list shown with another)
	if res.has_list {
		if app.has_list_next { history_list_free(&app.list_next) }
		app.list_next, app.has_list_next = res.list, true
		res.list, res.has_list = {}, false
	}
	if res.has_view && view_arrived(app, &res.view) { changed = true }
	if res.has_loaded && view_loaded(app, &res.loaded) { changed = true }
	for &d in res.done {
		app_job_done(app, &d)
		changed = true
	}
	return changed
}

// What the slow worker said of OCR: whether the system reads text (once, at its start), and the text of an image read.
// The reading's states: idle (ocr_reading = 0), reading (the image's id: Copy_Image_Text asked it), idle again when its
// result comes. The text is copied whatever is selected then: the user asked for it. True when something shown changed.
@(private = "file")
app_ocr_follow :: proc(app: ^App) -> bool {
	changed := false
	if !app.ocr_offered {
		if known, available := slow_ocr_state(&app.slow); known && available {
			app.ocr_offered = true
			changed = true
		}
	}
	d, ok := slow_take_ocr(&app.slow)
	if !ok { return changed }
	defer ocr_done_free(&d)
	app.ocr_reading = 0
	switch {
	case d.unreadable:     say(app, i18n.tr("The image cannot be read"))
	case d.err != .None:   say(app, "%s", ocr.error_text(d.err))
	case d.lines == 0:     say(app, i18n.tr("No text in the image"))
	case:                  copy_new_text(app, d.text, fmt.tprintf(i18n.tr(d.lines, "Copied the text of the image (%d line)", "Copied the text of the image (%d lines)"), d.lines), chosen = false)
	}
	return true
}

// Whether the action that reads the text of an image is offered: the system said it can read.
ocr_offered :: proc(app: ^App) -> bool { return app.ocr_offered }

// A job of the reader done: its message in the status bar, and what follows from it.
@(private = "file")
app_job_done :: proc(app: ^App, d: ^Job_Done) {
	#partial switch d.kind {
	case .Drag:     drag_arrived(app, d)
	case .Handlers: entry_menu_handlers(app, d)
	case .Read_Prefs:
		if d.ok {
			// (the watch is the old registry's: let go before it goes, then made on the new one, which applies its values)
			prefs_page.standard_unwatch(&app.standard)
			// (the install's watch of general.menu and general.autostart is the old registry's too, and its id means
			// another observer in the new one: let go here, so that install_init watches the new registry)
			config.unwatch(&app.prefs, app.install.watch)
			app.install.watch = 0
			config.prefs_destroy(&app.prefs)
			app.prefs, d.prefs, d.ok = d.prefs, {}, false
			// (the new registry holds papier's own definitions only: the toolkit's install.choice is declared again, as
			// at the start, and takes the value the file gave it)
			prefs_page.install_init(&app.install, &app.prefs, setup_options(), &app.announcer)
			// (install_init hid the two switches of the new registry: the installed copy shows them again, and the
			// desktop follows what the file says now)
			prefs_page.install_follow(&app.install)
			prefs_page.standard_watch(&app.standard, &app.prefs, &app.main.state, app_standard_targets(app))
			// (the file holds what was just read: the writer has nothing to write until the next change)
			app.prefs_writer.version = app.prefs.user_version
			settings_free(&app.settings)
			app.settings = prefs_read(&app.prefs)
			app.announcer.mode = app.settings.messages
			// (the palette's settings were read from the old registry: a policy may fix other ones in the new)
			app.palette_state.settings.source.version += 1
			app_shortcut(app)
			app_title_follow(app)
		}
	case .Join:
		// (several entries' texts as one new entry)
		if d.ok { copy_new_text(app, d.text, d.message); return }
	}
	// (a job done says what it did; one that failed says why, in the status bar)
	if d.message != "" {
		if d.ok { announce(app, "%s", d.message) } else { say(app, "%s", d.message) }
	}
}

// What the watcher asked for.
app_requests :: proc(app: ^App) {
	// (in the order they came: a hide then a show ends shown, whatever came between two steps of the loop)
	for r in watcher_take_requests(&app.watcher) {
		switch r {
		case .Quit: app.quit = true; return
		case .Reload:
			// (the file changed: the reader reads it, app_job_done applies it)
			reader_job(&app.reader, {kind = .Read_Prefs})
		case .Toggle: app_toggle(app)
		case .Show:   app_show(app)
		case .Hide:   app_hide(app)
		case .Setup:  app_show(app); setup_open(app)
		case .Paste:  app_paste(app)
		}
	}
	app_reload(app)
}

// The tray menu's items in the language in use: only Show and Quit, with no destructive clear action that an accidental
// click in the notification area could trigger without confirmation.
tray_menu_items :: proc() -> [3]platform.Tray_Menu_Item {
	return {
		{id = int(Tray_Item.Show), text = i18n.tr("Show the history"), default = true},
		{kind = .Separator},
		{id = int(Tray_Item.Quit), text = i18n.tr("Quit Papier")},
	}
}

// The tray menu, in the language in use; made again when the language changes (app_tray), as the system keeps the texts
// it was given.
@(private = "file")
app_tray_menu :: proc(app: ^App) {
	if app.tray == nil { return }
	app.tray_language = i18n.version()
	items := tray_menu_items()
	platform.tray_set_menu(app.tray, items[:])
}

@(private = "file")
app_tray :: proc(app: ^App) {
	if app.tray == nil { return }
	if app.tray_language != i18n.version() { app_tray_menu(app) }
	for e in platform.tray_poll(app.tray) {
		#partial switch e.kind {
		case .Click: app_toggle(app, by_visibility = true)
		case .Menu_Item:
			switch Tray_Item(e.item) {
			case .Show: app_show(app)
			case .Quit: app.quit = true
			case .None:
			}
		}
	}
}

// Shows a message in the status bar for a few seconds.
say :: proc(app: ^App, format: string, args: ..any) {
	delete(app.status)
	app.status = fmt.aprintf(format, ..args)
	app.status_until = ui.now_ms() + STATUS_SHOWN_MS
	ui.wake_within(&app.main.state, STATUS_SHOWN_MS + 1)
}

STATUS_SHOWN_MS :: 3000

// Says what papier just did (Copied, Saved, Removed): a notification of the system, or a toast of the window, as
// general.messages says. What is only a state of the window (a reading under way, a failure to look at) is said by say.
announce :: proc(app: ^App, format: string, args: ..any) {
	ui.announce(&app.announcer, .Good, fmt.tprintf(format, ..args))
}

// papier's own theme, first of the list: ink and paper, a soft sand accent (the colours of the logo).
THEME_PAPIER :: ui.Theme_Def{"Papier",
	{{0x0e0e10ff, 0x131315ff, 0x1a1a1dff, 0x1a1a1dff, 0x232327ff, 0x2a2a30ff}, {0x5c5954ff, 0x8e8a84ff, 0xece8e1ff, 0xfffaf2ff},
		{0xcbbca3ff, 0x8fa9c9ff, 0xa99bc4ff, 0x46a758ff, 0xf5a524ff, 0xe5484dff, 0x95c3c8ff, 0xc9a0b4ff}},
	{{0xebe7dfff, 0xf6f3edff, 0xffffffff, 0xffffffff, 0xeeeae2ff, 0xe0dbd1ff}, {0xa39e95ff, 0x6f6a63ff, 0x1b1b1fff, 0x000000ff},
		{0x8a7a62ff, 0x3d6a9eff, 0x6b56a3ff, 0x2f8f46ff, 0xc98a10ff, 0xd93d42ff, 0x2f7c86ff, 0xa64a72ff}},
	.Both, nil, false, 0, {}}

// The themes the window can show: papier's, then the toolkit's (gui_toolkit docs/themes.md).
themes :: proc() -> []ui.Theme_Def {
	@(static) list: [len(ui.THEMES) + 1]ui.Theme_Def
	if list[0].name == "" {
		list[0] = THEME_PAPIER
		copy(list[1:], ui.THEMES[:])
	}
	return list[:]
}

// window.system_title: the system's title bar, or papier's own, switched at once.
app_title_follow :: proc(app: ^App) {
	platform.set_integrated_title(app.main.win, !app.settings.system_title)
}
