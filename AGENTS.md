# papier

A clipboard manager for Linux (Wayland), Windows and macOS, in Formula, on the `ext/trame` submodule (Trame, collections `trame` and `vendor`).

Read first: [README.md](README.md), [src/md/README.md](src/md/README.md), [docs/architecture.md](docs/architecture.md),
[docs/development.md](docs/development.md).

## Build and test

Keep Trame read-only. Use `TRAME` to select its root. The default is `ext/trame`.
Use the application’s `build/` directory for generated files and the Windows runtime.

Every step is a command of `tools/papiertool` (`help` lists them). Build it once:

    mkdir -p build
    formula build --emit obj --collection trame=ext/trame/src --collection vendor=ext/trame/vendor tools/papiertool -o build/papiertool.o && cc -no-pie build/papiertool.o -lm -ldl -lpthread -o build/papiertool && rm -f build/papiertool.o

- `./build/papiertool build [release]` builds `build/papier` (`build.sh` / `build.bat` are shortcuts).
- `./build/papiertool check`: the changelog fragments and the roadmap, the scopes, the catalogues, the flake pin,
  `formula check` (Linux, Windows, macOS and this tool), the unit tests, and a release build.
- `live`: the real program in a headless sway.
- `shots` makes the pictures, `package` the release archive, `ship <patch|minor|major|x.y.z>` a release, `site build` the site, `changelog new` a fragment.
- Linux: `nix develop` first (`flake.nix`). `nix build` builds the package.

## Rules

- What more than one program needs goes in trame, generic, with its docs, test and changelog fragment; papier then
  points to the toolkit's new tag.
- A preference is a `config.Def` in `src/settings.fm` with its line in `docs/configuration.md` (a test checks it).
- Tests never read or write the person's clipboard or desktop. The macOS desktop checks use a synthetic pasteboard on the hosted runner.
- Automation is a command of `tools/papiertool`, never a shell, batch, PowerShell, Python or Node script.
- Comments and commit messages are in English. Comments say why.
- Commits: author and committer `sachahjkl <sacha@sacha.house>`, no attribution trailer, no session link.

## Changelog

- `CHANGELOG.md` follows Keep a Changelog and semantic versioning. It is never edited by hand.
- A change a person sees is one fragment in `changelog.d/` (its README says the format), written by
  `papiertool changelog new <type> <text>`, in the same commit as the change.
- `papiertool ship` assembles the fragments into the version's section; `papiertool check` checks the fragments and
  the file.

## Roadmap

- `ROADMAP.md`, beside `CHANGELOG.md`, holds papier's planned work: `# Roadmap`, then `## Now`, `## Next` and `## Later`,
  each a list. Each entry starts with a bold summary, then one or two sentences on what it gives the user. No dates, no
  front matter.
- When a work is done, remove its entry in the same commit as its changelog fragment.
- Work that touches several programs goes in the roadmap of trame.
- `papiertool check` checks its format with the changelog's.

## Intent

This project follows <https://srcmd.org>, with the Markdown in `src/md`. Read `src/md/README.md` first.

- Change the intent first, then derive the code and the tests. A change of design changes its intent file in the same
  commit.
- Keep there what the code does not show: the purpose, the decisions, the refused alternatives, the subtle points.
- `src/md/README.md` lists every other file of the folder in its `## File Index`.
- The user's documentation and the developer's how-to stay in `docs/`; `src/md` links to them.

## Key prompts

Apply these to every task, before you write code:

- "Exercise abstract thinking when considering this task."
- "Reduce this problem to its irreducible constraints and rebuild it from zero."
- "What would a principal architect immediately rewrite before even starting this?"
- "Design the single test that breaks this design on day one."
- "What higher-level abstraction would make this entire problem disappear?"
- "Find all of the implicit state machines in my app."
