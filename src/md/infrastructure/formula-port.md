# Pure-Formula Papier (`src_fm/`)

## Purpose

`src_fm/` is a standalone, zero-dependency pure-Formula implementation of Papier built on `gui_toolkit/src_fm` (`gt:*`) and the Formula standard library (`formula:*`). It produces a single static ELF64/PE executable with no Odin, C, Rust, Zig, or libc runtime.

## Design decisions

- **Flat slot pool + byte slab (`src_fm/history.fm`)**: Entries live in a fixed `HISTORY_CAPACITY` (16,384) slot array backed by a 4 MiB contiguous UTF-8 byte slab. Newest entries append at the tail of `order` in O(1), avoiding O(N) array shifts when seeding or inserting 10,000+ entries.
- **O(1) BLAKE3 deduplication**: Every copy is hashed with `formula:crypto.blake3_hash_string` and indexed in a 32,768-bucket open-addressing table. Duplicate copies update `timestamp` and `use_count` in place without growing storage.
- **Cached fuzzy + Frecency ranking**: `history_query_update` recomputes `filtered` only when `query`, `Filter_Tab`, or `History_Store.version` changes. Steady-state UI frames perform zero per-entry work and draw only `O(visible)` rows through `gt:ui.virtual_list`.
- **Reversible mutations via `gt:undo`**: Deleting an entry leaves its slot metadata intact and marks `alive = false` while pushing a compact `gt:undo` record. Editing an entry stores before/after snapshots in the undo slab and updates the BLAKE3 index on undo and redo. Clearing unpinned entries groups up to 128 deletions into one atomic undo transaction.
- **Non-blocking persistence**: `history_save_async` serializes JSON via `formula:json.Writer` into a job buffer and dispatches `gt:fsx.write_file_atomic` onto `gt:tasks.Task_Pool`. The interface thread never performs disk I/O. Optional compressed backups use `formula:compress` LZ4 frames with content size and XXHash32 checksums.
- **Strictly headless verification**: Passing `--frames=N` or `--bench` opens `gt:host` with `headless = true`, ensuring zero OS windows open during tests or benchmarks.

## Refused alternatives

- **SQLite or external C storage**: Refused to preserve a single static pure-Formula binary with zero foreign bindings. Atomic JSON via `gt:fsx` + optional LZ4 archives cover history persistence directly.
- **Per-frame filtering or markdown/diff recomputation**: Refused because 10,000-entry filtering or Myers diff per frame scales with history size. All derived views cache their source IDs and history version.
- **Per-entry heap allocations**: Refused to eliminate fragmentation and keep the entire `Papier_App` lifecycle tied to one OS virtual allocation.

## Subtleties

- **Stack size**: `Papier_App` and `History_Store` exceed typical thread stack limits. Both `main.fm` and `tests_fm/test_papier.fm` allocate them with `os.memory_allocate`.
- **Shortcut arbitration**: When the right pane is in Edit mode (`gt:ui.text_area`), `Ctrl+Z` and `Ctrl+Y` route to the editor's `edit_undo` stack rather than the history delete/edit `history_undo` stack.
- **System clipboard watching**: `gui_toolkit/src_fm` does not yet expose a Wayland `zwlr_data_control` or X11 `CLIPBOARD` selection owner API. Interactive copy currently updates internal copy state and Frecency until `gt:platform` adds native clipboard APIs.
