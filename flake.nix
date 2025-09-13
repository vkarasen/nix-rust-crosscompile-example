{
  description = "Hello Rust - Cross-compilable Rust project with Nix";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    naersk = {
      url = "github:nix-community/naersk";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    fenix,
    naersk,
  }: let
    # Supported build targets and their configurations
    buildTargets = {
      x86_64-linux = {
        crossSystemConfig = "x86_64-unknown-linux-musl";
        rustTarget = "x86_64-unknown-linux-musl";
      };
      aarch64-linux = {
        crossSystemConfig = "aarch64-unknown-linux-musl";
        rustTarget = "aarch64-unknown-linux-musl";
      };
      x86_64-windows = {
        crossSystemConfig = "x86_64-w64-mingw32";
        rustTarget = "x86_64-pc-windows-gnu";
        # Windows-specific build dependencies
        extraDeps = pkgsCross: [
          pkgsCross.stdenv.cc
          pkgsCross.windows.pthreads
        ];
      };
    };

    supportedSystems = builtins.attrNames buildTargets;

    # Helper: Apply function to each system
    eachSystem = systems: f:
      builtins.foldl'
      (acc: system: acc // {${system} = f system;})
      {}
      systems;

    # Helper: Generate cross-compilation packages for all system combinations
    eachCrossSystem = systems: f:
      eachSystem systems (
        buildSystem:
          builtins.foldl'
          (acc: targetSystem:
            acc
            // {
              "cross-${targetSystem}" = f buildSystem targetSystem;
            })
          {default = f buildSystem buildSystem;}
          systems
      );

    # Helper: Create nixpkgs with optional cross-compilation
    mkPkgs = buildSystem: targetSystem: let
      baseArgs = {system = buildSystem;};
      crossArgs =
        if targetSystem == null || buildSystem == targetSystem
        then {}
        else {crossSystem.config = buildTargets.${targetSystem}.crossSystemConfig;};
    in
      import nixpkgs (baseArgs // crossArgs);

    # Helper: Create Rust toolchain for target
    mkToolchain = buildSystem: rustTarget: let
      fenixPkgs = fenix.packages.${buildSystem};
    in
      fenixPkgs.combine [
        fenixPkgs.stable.rustc
        fenixPkgs.stable.cargo
        fenixPkgs.targets.${rustTarget}.stable.rust-std
      ];

    # Helper: Create common Rust build flags
    mkRustFlags = targetCC: [
      "-C"
      "target-feature=+crt-static"
      "-C"
      "link-args=-static"
      "-C"
      "linker=${targetCC}"
    ];
  in {
    packages = eachCrossSystem supportedSystems (
      buildSystem: targetSystem: let
        pkgs = mkPkgs buildSystem null;
        pkgsCross = mkPkgs buildSystem targetSystem;
        target = buildTargets.${targetSystem};

        toolchain = mkToolchain buildSystem target.rustTarget;
        targetCC = "${pkgsCross.stdenv.cc}/bin/${pkgsCross.stdenv.cc.targetPrefix}cc";

        naersk-lib = pkgs.callPackage naersk {
          cargo = toolchain;
          rustc = toolchain;
        };

        # Base build configuration
        baseConfig = {
          src = ./.;
          strictDeps = true;
          doCheck = false;

          TARGET_CC = targetCC;
          CARGO_BUILD_TARGET = target.rustTarget;
          CARGO_BUILD_RUSTFLAGS = mkRustFlags targetCC;
        };

        # Add target-specific dependencies if defined
        extraConfig =
          if builtins.hasAttr "extraDeps" target
          then {depsBuildBuild = target.extraDeps pkgsCross;}
          else {};
      in
        naersk-lib.buildPackage (baseConfig // extraConfig)
    );

    devShells = eachSystem supportedSystems (
      system: let
        pkgs = nixpkgs.legacyPackages.${system};
        fenixPkgs = fenix.packages.${system};

        # Cross-compilation linker environment variables
        crossLinkers = {
          CARGO_TARGET_AARCH64_UNKNOWN_LINUX_MUSL_LINKER = "${pkgs.pkgsCross.aarch64-multiplatform.stdenv.cc}/bin/aarch64-unknown-linux-musl-gcc";
          CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER = "${pkgs.pkgsCross.mingwW64.stdenv.cc}/bin/x86_64-w64-mingw32-gcc";
        };
      in {
        default = pkgs.mkShell {
          buildInputs = with pkgs; [
            # Rust development toolchain
            (fenixPkgs.stable.withComponents [
              "cargo"
              "clippy"
              "rust-src"
              "rustc"
              "rustfmt"
            ])

            # Cross-compilation targets
            fenixPkgs.targets.x86_64-unknown-linux-musl.stable.rust-std
            fenixPkgs.targets.aarch64-unknown-linux-musl.stable.rust-std
            fenixPkgs.targets.x86_64-pc-windows-gnu.stable.rust-std

            # Cross-compilation toolchains
            pkgsCross.aarch64-multiplatform.stdenv.cc
            pkgsCross.mingwW64.stdenv.cc

            # Development utilities
            cargo-watch
            cargo-edit
          ];

          # Set up cross-compilation environment
          inherit
            (crossLinkers)
            CARGO_TARGET_AARCH64_UNKNOWN_LINUX_MUSL_LINKER
            CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER
            ;
        };
      }
    );

    apps = eachSystem supportedSystems (system: {
      default = {
        type = "app";
        program = "${self.packages.${system}.default}/bin/hello-rust";
      };
    });
  };
}
