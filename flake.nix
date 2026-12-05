{
  description = "Papier: clipboard manager.";

  # The binary cache that the CI fills: nix run and nix develop download what it already built.
  nixConfig = {
    extra-substituters = ["https://cache.froment.software"];
    extra-trusted-public-keys = ["homelab-cache-1:ZaUHSv8slKsAKc9kd0AGI8p1HUjUumfho7ShgUVlnUg="];
  };

  inputs = {
    # The toolkit, at the submodule's commit: a flake fetched from GitHub is a tarball without submodules
    # (gui_toolkit docs/toolbox.md, "The flake's toolkit"). Keeping it as a flake lets us reuse its
    # prebuilt `formula` and `native` (libtrame_native.a) derivations directly from https://cache.froment.software.
    gui_toolkit = {
      url = "github:sachahjkl/gui_toolkit/ef142ccc4824c0a07e87d58d41af0c26c517b745";
      inputs.nixpkgs.follows = "nixpkgs";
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

    inherit (gui_toolkit.packages.${system}) formula;
    trameNative = gui_toolkit.packages.${system}.native;

    # The text of an image (trame:ocr opens libtesseract.so.5 with dlopen), with the English and French data only: the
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
      curl # trame:http opens libcurl at run time: the updates, and the live check's DevTools WebSocket
    ];

    # tesseract's language data: trame:ocr reads $TESSDATA_PREFIX first
    tessdata = "${tesseract}/share/tessdata";

    # APP_VERSION of src/main.fm
    version = let
      line = lib.findFirst (lib.hasPrefix "APP_VERSION ::") "" (lib.splitString "\n" (builtins.readFile ./src/main.fm));
    in
      builtins.head (builtins.match ''APP_VERSION :: "([^"]+)".*'' line);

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
          ./flake.nix
        ]) (lib.fileset.maybeMissing ./src/md);
      };
      # (the toolkit from its input, where the submodule goes; trame build_native reuses TRAME_NATIVE_PREBUILT directly)
      postUnpack = ''
        mkdir -p $sourceRoot/ext
        cp -r ${gui_toolkit} $sourceRoot/ext/gui_toolkit
        chmod -R u+w $sourceRoot/ext/gui_toolkit
      '';

      TRAME_NATIVE_PREBUILT = trameNative;

      nativeBuildInputs = [formula pkgs.clang pkgs.lld pkgs.autoPatchelfHook pkgs.copyDesktopItems pkgs.makeWrapper];
      buildInputs = [pkgs.fontconfig pkgs.freetype pkgs.stdenv.cc.cc.lib];
      # what it opens with dlopen goes in its RUNPATH; the Vulkan driver is the system's (/run/opengl-driver)
      runtimeDependencies = runtime;
      NIX_ENFORCE_PURITY = 0;

      buildPhase = ''
        runHook preBuild
        mkdir -p build
        formula build --emit-obj \
          --collection trame=ext/gui_toolkit/src \
          --collection vendor=ext/gui_toolkit/vendor \
          tools/papiertool -o build/papiertool.o
        cc -no-pie build/papiertool.o -lm -ldl -lpthread -o build/papiertool
        rm -f build/papiertool.o
        ./build/papiertool build release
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
      inherit papier formula;
      trame-native = trameNative;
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
      packages = [formula] ++ (with pkgs; [clang lld sway wl-clipboard dbus libwebp]) ++ [tesseract] ++ preCommitCheck.enabledPackages;
      buildInputs = [pkgs.fontconfig];
      shellHook =
        preCommitCheck.shellHook
        + ''
          export TRAME_NATIVE_PREBUILT=${trameNative}
          export LD_LIBRARY_PATH=${lib.makeLibraryPath runtime}
          export TESSDATA_PREFIX=${tessdata}
          export TRAME_TEST_LAVAPIPE=${pkgs.mesa}/share/vulkan/icd.d/lvp_icd.x86_64.json
        '';
    };
  };
}
