{
  description = "Papier: clipboard manager.";

  # The binary cache that the CI fills: nix run and nix develop download what it already built.
  nixConfig = {
    extra-substituters = ["https://cache.froment.software"];
    extra-trusted-public-keys = ["homelab-cache-1:ZaUHSv8slKsAKc9kd0AGI8p1HUjUumfho7ShgUVlnUg="];
  };

  inputs = {
    # The toolkit, at the submodule's commit: a flake fetched from GitHub is a tarball without submodules
    # (gui_toolkit docs/toolbox.md, "The flake's toolkit").
    gui_toolkit = {
      url = "github:sachahjkl/gui_toolkit/5414a6dbf836cf42ea39a485f7d6142fcbcf96cf";
      flake = false;
    };
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.2605";
    git-hooks = {
      url = "https://flakehub.com/f/cachix/git-hooks.nix/0.1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    nixpkgs,
    git-hooks,
    gui_toolkit,
    ...
  }: let
    system = "x86_64-linux";
    pkgs = nixpkgs.legacyPackages.${system};
    inherit (pkgs) lib;

    odin = pkgs.stdenv.mkDerivation {
      pname = "odin";
      version = "dev-2026-11a";
      src = pkgs.fetchurl {
        url = "https://github.com/odin-lang/Odin/releases/download/dev-2026-11a/odin-linux-amd64-dev-2026-11a.tar.gz";
        sha256 = "65c9f6e97d6f8a30930e151f270ce5aeaa98fe8b2ba49fe067394e2af04f7618";
      };
      nativeBuildInputs = [pkgs.makeWrapper];
      dontBuild = true;
      dontStrip = true;
      dontPatchELF = true;
      installPhase = ''
        mkdir -p $out/lib/odin $out/bin
        cp -r . $out/lib/odin
        makeWrapper $out/lib/odin/odin $out/bin/odin --set-default ODIN_ROOT $out/lib/odin/ --prefix PATH : ${lib.makeBinPath [pkgs.clang pkgs.lld]}
      '';
    };

    # The text of an image (gt:ocr opens libtesseract.so.5 with dlopen), with the English and French data only: the
    # package's default carries every language, about 1 GB.
    tesseract = pkgs.tesseract.override {enableLanguages = ["eng" "fra"];};

    runtime = with pkgs; [
      vulkan-loader
      mesa
      libxkbcommon
      wayland
      libx11
      libxcb
      libxcb-cursor
      fontconfig
      freetype
      dbus
      tesseract
      curl # gt:http opens libcurl at run time: the updates, and the live check's DevTools WebSocket
    ];

    # tesseract's language data: gt:ocr reads $TESSDATA_PREFIX first
    tessdata = "${tesseract}/share/tessdata";

    # APP_VERSION of src/main.odin
    version = let
      line = lib.findFirst (lib.hasPrefix "APP_VERSION ::") "" (lib.splitString "\n" (builtins.readFile ./src/main.odin));
    in
      builtins.head (builtins.match ''APP_VERSION :: "([^"]+)".*'' line);

    # The toolkit's native Rust library (text, mermaid, webp), built in its own derivation so papier's Odin edits skip
    # Cargo completely and reuse this cached output from https://cache.froment.software.
    gtNative = pkgs.stdenv.mkDerivation {
      pname = "papier-gt-native";
      version = "0.1.0";
      src = gui_toolkit;
      # the crates of the toolkit's native library (its lock lists every part, text and Mermaid among them), vendored:
      # cargo makes no request
      cargoDeps = pkgs.rustPlatform.importCargoLock {lockFile = "${gui_toolkit}/native/gt/Cargo.lock";};
      nativeBuildInputs = [odin pkgs.cargo pkgs.rustc pkgs.clang pkgs.lld];

      configurePhase = ''
        runHook preConfigure
        export HOME="$TMPDIR"
        mkdir -p "$HOME/.cargo"
        cat > "$HOME/.cargo/config.toml" <<EOF
        [source.crates-io]
        replace-with = "vendored-sources"
        [source.vendored-sources]
        directory = "$cargoDeps"
        EOF
        export CARGO_NET_OFFLINE=true
        runHook postConfigure
      '';

      buildPhase = ''
        runHook preBuild
        mkdir -p build
        odin build tools/tk -out:build/tk
        build/tk build_native -features:text,mermaid,webp
        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall
        install -Dm644 build/native/libgt_native.a $out/libgt_native.a
        install -Dm644 build/native/STAMP $out/STAMP
        runHook postInstall
      '';
    };

    # papier, built from this tree as the release is: papiertool build release.
    papier = pkgs.stdenv.mkDerivation {
      pname = "papier";
      inherit version;
      src = lib.fileset.toSource {
        root = ./.;
        fileset = lib.fileset.difference (lib.fileset.unions [
          ./src
          ./tools
          ./assets
          ./i18n
          ./ext/sqlite
          ./docs/configuration.md
          ./LICENSE
          ./README.md
          ./CHANGELOG.md
          ./odin.version
        ]) (lib.fileset.maybeMissing ./src/md);
      };
      # (the toolkit from its input, where the submodule goes, with the prebuilt native library and its stamp so
      # papiertool skips Cargo completely)
      postUnpack = ''
        mkdir -p $sourceRoot/ext
        cp -r ${gui_toolkit} $sourceRoot/ext/gui_toolkit
        chmod -R u+w $sourceRoot/ext/gui_toolkit
        mkdir -p $sourceRoot/ext/gui_toolkit/build/native
        cp ${gtNative}/libgt_native.a ${gtNative}/STAMP $sourceRoot/ext/gui_toolkit/build/native/
      '';

      nativeBuildInputs = [odin pkgs.clang pkgs.lld pkgs.autoPatchelfHook pkgs.copyDesktopItems pkgs.makeWrapper];
      buildInputs = [pkgs.fontconfig pkgs.freetype pkgs.stdenv.cc.cc.lib];
      # what it opens with dlopen goes in its RUNPATH; the Vulkan driver is the system's (/run/opengl-driver)
      runtimeDependencies = runtime;
      # Odin links a foreign library as -l:<absolute path> with -L/, which the purity check of the linker wrapper drops
      NIX_ENFORCE_PURITY = 0;

      buildPhase = ''
        runHook preBuild
        mkdir -p build
        odin run tools/papiertool -collection:gt=ext/gui_toolkit/src -out:build/papiertool -- build release
        runHook postBuild
      '';

      desktopItems = [
        (pkgs.makeDesktopItem {
          name = "papier";
          desktopName = "Papier";
          genericName = "Clipboard Manager";
          comment = "Clipboard manager";
          exec = "papier";
          icon = "papier";
          categories = ["Utility"];
          keywords = ["clipboard" "history" "copy" "paste"];
          startupWMClass = "papier";
        })
      ];

      installPhase = ''
        runHook preInstall
        install -Dm755 build/papier $out/bin/papier
        # (a default: a TESSDATA_PREFIX of the user's own wins)
        wrapProgram $out/bin/papier --set-default TESSDATA_PREFIX ${tessdata}
        for size in 16 32 64 128 256; do
          install -Dm644 assets/logo_$size.png "$out/share/icons/hicolor/''${size}x''${size}/apps/papier.png"
        done
        install -Dm644 -t $out/share/doc/papier LICENSE README.md CHANGELOG.md
        install -Dm644 ext/gui_toolkit/src/lucide/LICENSE.txt $out/share/doc/papier/LUCIDE-LICENSE.txt
        runHook postInstall
      '';

      meta = {
        description = "Clipboard manager";
        homepage = "https://papier.froment.software/";
        license = lib.licenses.mit;
        platforms = [system];
        mainProgram = "papier";
      };
    };

    preCommitCheck = git-hooks.lib.${system}.run {
      package = pkgs.prek;
      src = ./.;
      hooks = {
        alejandra.enable = true;
        deadnix.enable = true;
        statix.enable = true;
      };
    };
  in {
    packages.${system} = {
      inherit papier odin;
      gt-native = gtNative;
      default = papier;
    };
    apps.${system}.default = {
      type = "app";
      program = "${papier}/bin/papier";
    };
    checks.${system} = {
      pre-commit = preCommitCheck;
      inherit papier;
    };
    formatter.${system} = pkgs.alejandra;

    devShells.${system}.default = pkgs.mkShell {
      # (sway and wl-clipboard: papiertool live)
      # (dbus: sway starts its session bus with dbus-run-session; the one of the system would load the shell's libdbus)
      # (tesseract: papiertool live reads the text of an image, through the library in LD_LIBRARY_PATH and its data)
      packages = [odin] ++ (with pkgs; [cargo rustc sway wl-clipboard dbus]) ++ [tesseract] ++ preCommitCheck.enabledPackages;
      buildInputs = [pkgs.fontconfig];
      shellHook =
        preCommitCheck.shellHook
        + ''
          export LD_LIBRARY_PATH=${lib.makeLibraryPath runtime}
          export TESSDATA_PREFIX=${tessdata}
        '';
    };
  };
}
