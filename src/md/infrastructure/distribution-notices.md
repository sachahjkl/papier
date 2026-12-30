# Distribution notices

Trame generates one `THIRD-PARTY-NOTICES` for all targets from the project's native features and declared works.
Papier declares SQLite because its amalgamation is linked directly on Linux and macOS. Trame supplies the native text,
Mermaid and WebP crate notices. System libraries that Papier uses at runtime are not part of its release archives.

Use the `native/trame` lockfile and resolve the features for each target separately. The lockfiles of the
individual crates can select different versions, even for dependencies with identical licence texts.

Distributions copy the generated file from the checkout. This keeps Cargo, the crate sources and Formula's licence
out of the prerequisites for a normal build, check or package. Run `papiertool notices --check` separately where
those inputs are available. Keep the upstream wording and whitespace in Git.

The Linux and Windows commands declare the files to Trame's release tool. Check their contents in the finished
archive. Both the local macOS command and the CI workflow must add the files before signing the app.
