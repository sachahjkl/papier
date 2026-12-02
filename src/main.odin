// papier: a clipboard manager for Linux (Wayland) and Windows, on gui_toolkit.
//
// One process for the session keeps the history and lives in the notification area; its window comes up in a few
// milliseconds (app.odin). A start of `papier` when it runs hands it a command and ends.
package papier

import "core:fmt"
import "core:os"
import "core:strconv"
import "core:strings"
import cli "gt:cli"
import config "gt:config"
import instance "gt:instance"
import "gt:platform"
import process "gt:process"
import setup "gt:setup"
import timefmt "gt:timefmt"
import "history"

APP_VERSION :: "0.45.0"
// What changed, version by version: the settings' What's new page (in the program, beside its site's changelog).
CHANGELOG :: #load("../CHANGELOG.md", string)

USAGE :: `papier: the clipboard's history

  papier                      show the history (start papier when it does not run)
  papier --hidden             start papier in the notification area (for the session's start)
  papier --setup              the install's dialog: install papier for you, repair or upgrade the install, or
                              uninstall it (also in the settings: Installation)
  papier --install            install this copy for you: the program, the launcher, the start with the session,
                              papier on the PATH
  papier --uninstall          take the install away (the history stays)
  papier --status             what is installed, and whether papier runs (exit 0 installed, 2 to repair,
                              1 not installed)
  papier toggle               show the history, or hide it when it is shown (for a key binding)
  papier show | hide | quit
  papier list [count]         the newest entries: id, kind, age, a line of text
  papier get <id> [mime]      the bytes of an entry on the standard output
  papier copy <id>            put an entry back on the clipboard
  papier pin | unpin | delete <id>
  papier clear                remove every entry that is not pinned
  papier prefs                every preference, its value and what it does
  papier set <name> <value>   change a preference (saved; the running papier reads it again)
  papier version
  --pref name=value           a preference for this run only
`

main :: proc() {
	cli.exit(run(os.args[1:]))
}

run :: proc(all_args: []string) -> cli.Exit {
	// (before anything reads the folders: the settings, the history and the licence of an older papier move once into
	// the vendor's folder; the log is not open yet, so a failure goes to the standard error)
	if _, why := platform.user_dirs_move(APP_NAME, APP_FOLDER); why != "" { errf("papier: %s", why) }
	prefs: config.Prefs
	args, problems := prefs_open(&prefs, all_args)
	defer config.prefs_destroy(&prefs)
	for p in problems { errf("papier: %s", p) }
	// (--install, --uninstall and --status: no window, whether papier runs or not; --setup is a verb below: the running
	// papier shows it)
	if cmd, _ := setup.command_of(args[:]); setup.command_alone(cmd) {
		return setup.command_run(cmd, setup_options(), process.console_write)
	}
	verb := len(args) > 0 ? args[0] : ""
	rest := len(args) > 1 ? args[1:] : nil
	switch verb {
	case "", "--hidden", "toggle", "--setup":
		return start(&prefs, verb)
	case "show", "hide", "quit", "copy", "pin", "unpin", "delete", "clear", "reload":
		c, ok := command_parse(strings.join(args[:], " ", context.temp_allocator))
		if !ok { errs(USAGE); return .Usage }
		if !command_send(c) { errln("papier: papier does not run (start it with: papier --hidden)"); return .Failed }
		return .Done
	case "list":    return cmd_list(&prefs, rest)
	case "get":     return cmd_get(&prefs, rest)
	case "prefs":   return cmd_prefs(&prefs)
	case "set":     return cmd_set(&prefs, rest)
	case "version", "--version":
		outf("papier %s", APP_VERSION)
		return .Done
	case "help", "-h", "--help":
		outs(USAGE)
		return .Done
	}
	errs(USAGE)
	return .Usage
}

// The running papier is asked to show (or toggle) its window; when none runs, this process becomes it.
@(private = "file")
start :: proc(prefs: ^config.Prefs, verb: string) -> cli.Exit {
	hidden := verb == "--hidden"
	message := hidden ? instance.MESSAGE_PING : verb == "toggle" ? "toggle" : verb == "--setup" ? "setup" : "show"
	// (Wayland: the launcher's token goes with it, so the running papier's window gets the keyboard)
	if token := platform.activation_token_from_env(context.temp_allocator); token != "" && !hidden && !strings.contains_any(token, " \n") {
		message = fmt.tprintf("%s %s", message, token)
	}
	outcome, owner := instance.acquire({name = DAEMON_NAME}, transmute([]u8)message)
	switch outcome {
	case .First:          return app_run(prefs, hidden, owner, setup_asked = verb == "--setup")
	case .Forwarded:      return .Done
	case .Other_Instance: return .Done
	case .Unresponsive:
		errln("papier: a papier runs and does not answer")
		return .Failed
	}
	return .Failed
}

@(private = "file")
open_store :: proc(prefs: ^config.Prefs, s: ^history.Store) -> bool {
	when ODIN_OS == .Windows {
		// (no watcher in this process: the system's history read here, once)
		if err := history.system_read_once(classify); err != .None {
			errf("papier: %s", history.SYSTEM_ERROR_TEXT[err])
			return false
		}
	}
	settings := prefs_read(prefs, context.temp_allocator)
	ok, why := history.open(s, history_dir(settings.persist))
	if !ok { errf("papier: the history cannot be opened: %s", why) }
	return ok
}

@(private = "file")
cmd_list :: proc(prefs: ^config.Prefs, args: []string) -> cli.Exit {
	count := 20
	if len(args) > 0 { count = strconv.parse_int(args[0]) or_else count }
	s: history.Store
	if !open_store(prefs, &s) { return .Failed }
	defer history.close(&s)
	now := now_ms()
	for e in s.entries[:min(count, len(s.entries))] {
		outf("%d\t%s%s\t%s\t%s", e.id, history.KIND_NAMES[e.kind], e.pinned ? "*" : "", timefmt.age(f64(now - e.time_ms)), one_line(e.preview, 100))
	}
	return .Done
}

@(private = "file")
cmd_get :: proc(prefs: ^config.Prefs, args: []string) -> cli.Exit {
	if len(args) == 0 { errs(USAGE); return .Usage }
	id, ok := strconv.parse_u64(args[0])
	if !ok { errs(USAGE); return .Usage }
	s: history.Store
	if !open_store(prefs, &s) { return .Failed }
	defer history.close(&s)
	at := history.find(&s, id)
	if at < 0 { errf("papier: no entry %d", id); return .Failed }
	e := s.entries[at]
	rep := -1
	if len(args) > 1 {
		rep = history.rep_find(e, args[1])
	} else {
		for r, i in e.reps { if r.hash == e.key { rep = i; break } }
	}
	if rep < 0 { errf("papier: entry %d has no such type", id); return .Failed }
	data := history.blob_read(&s, e.reps[rep].hash, context.temp_allocator)
	if data == nil { errln("papier: the entry's data is gone"); return .Failed }
	outs(string(data))
	return .Done
}

@(private = "file")
cmd_prefs :: proc(prefs: ^config.Prefs) -> cli.Exit {
	for name in config.sorted_names(prefs) {
		r := config.ref_of(prefs, name)
		e := config.entry(prefs, r)
		outf("%s = %s%s\n    %s", name, config.value_string(prefs, r), config.is_default(prefs, r) ? "" : "   (changed)", e.def.description)
	}
	return .Done
}

@(private = "file")
cmd_set :: proc(prefs: ^config.Prefs, args: []string) -> cli.Exit {
	if len(args) != 2 { errs(USAGE); return .Usage }
	if err := config.set_from_string(prefs, args[0], args[1], .User); err != .None {
		errf("papier: %s: %s", args[0], config.set_error_text(err))
		return .Failed
	}
	path := prefs_file()
	if !config.save_user(prefs, path) { errf("papier: %s cannot be written", path); return .Failed }
	command_send({verb = .Reload})
	return .Done
}

// The text on one line: blanks run together, cut after `max_runes` characters with an ellipsis.
one_line :: proc(text: string, max_runes: int, allocator := context.temp_allocator) -> string {
	b := strings.builder_make(allocator)
	n := 0
	blank := false
	for c in text {
		if c == '\n' || c == '\r' || c == '\t' || c == ' ' { blank = true; continue }
		if blank && strings.builder_len(b) > 0 { strings.write_byte(&b, ' '); n += 1 }
		blank = false
		if n >= max_runes { strings.write_string(&b, "…"); break }
		strings.write_rune(&b, c)
		n += 1
	}
	return strings.to_string(b)
}
