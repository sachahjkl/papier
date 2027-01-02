# macOS verification

The shared tests exercise the history window, SQLite and private clipboard frames without reading the session pasteboard.
Protocol fixtures control ordering and failure. This gives a repeatable test for a provider that refuses or exits mid-frame.
The installed app must also start its own helper and publish to the real pasteboard. Run that check only on the hosted
macOS 26 runner. Replace the pasteboard with a known fixture before launching Papier. Use an empty profile.
Wait for the prompt to copy something. A generic empty list can also indicate that recording is unavailable.
Reject the baseline text separately so a failure identifies the wrong initial state.

The AppKit helper test records the change count returned when the parent takes pasteboard ownership.
After each write, require the parent to retain that count. AppKit can expose the previous count to the helper briefly.
Poll with `Baseline` until the helper reports the exact published count, under one deadline.
Then send one `Capture` for the previous count. A refusal for any other count does not prove that the privacy marker worked.
Check the count again after the reply so a replacement during capture cannot pass as a privacy refusal.
`Restore` does not return a count. Identify its publication by the source marker and distinct synthetic bytes.
Use the count of that publication to check that the helper refuses its own offer. Report stages and counts without printing payloads.

Each menu publication formats its selection tokens in temporary storage. The host clears that storage
at the end of the frame. Format a fresh token for each simulated publication. The platform owns a copy
of each injected command until delivery.

The shortcuts sheet holds history keys from its first build, even while Trame measures its layout.
Trame consumes Escape at the end of the dialog build and closes the sheet on the next build.
Check both builds before sending the second Escape. It requests a history hide before the trailing Settings command.

Enter restores the selection and hides the window. A hidden window cannot acknowledge the last key event until it reopens.
Send both events without waiting for a frame, as in the Sway test. Require a new pasteboard generation, both rich
representations, Papier’s source marker and a hidden window before asking LaunchServices to reopen it.

The tool checks arguments after each command builder returns. The flag lists for `test -desktop` and `bundle -out:`
must outlive those calls. Recognizing `-desktop` still requires an isolated macOS runner before the tests can start.

LaunchServices tests reopening the resident application. Papier does not register to open documents, so use an application
reopen event. The separate Trame window check proves that the signed copy from the disk image presents a decorated
window and exits cleanly on a native quit. Run the history check against a separate signed test image because it
needs DevTools to inspect the history and send keys. Publish only the release image.
Trame draws history rows directly with Metal. Keep the reopen check because the resident window can retain its previous frame while hidden.
Upload the screenshots only after checking that the run produced PNG files.
