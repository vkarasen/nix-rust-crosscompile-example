{
  description = "Hello Rust - Cross-compilable Rust project with Nix";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";

    # Crane for building Rust projects (better than naersk)
    crane = {
      url = "github:ipetkov/crane";
    };

    # Fenix for Rust toolchains
    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Advisory database for cargo-audit
    advisory-db = {
      url = "github:rustsec/advisory-db";
      flake = false;
    };
  };

  outputs = {
    nixpkgs,
    flake-utils,
    crane,
    fenix,
    advisory-db,
    ...
  }:
    flake-utils.lib.eachDefaultSystem (
      system: let
        pkgs = nixpkgs.legacyPackages.${system};

        # Rust toolchain
        toolchain = fenix.packages.${system}.complete.toolchain;

        # Crane library with custom toolchain
        craneLib = crane.mkLib pkgs;
        craneLibWithToolchain = craneLib.overrideToolchain toolchain;

        # Cross-compilation setup for aarch64
        pkgsCross = import nixpkgs {
          inherit system;
          crossSystem = {
            config = "aarch64-unknown-linux-gnu";
          };
        };

        toolchainCross = fenix.packages.${system}.combine [
          fenix.packages.${system}.complete.toolchain
          fenix.packages.${system}.targets.aarch64-unknown-linux-gnu.latest.rust-std
        ];

        craneLibCross = (crane.mkLib pkgsCross).overrideToolchain toolchainCross;

        # Common arguments for all builds
        commonArgs = {
          src = craneLibWithToolchain.cleanCargoSource (craneLibWithToolchain.path ./.);
          strictDeps = true;

          # Build-time dependencies
          nativeBuildInputs = with pkgs; [
            pkg-config
          ];

          # Runtime dependencies (if any)
          buildInputs =
            [
              # Add any runtime dependencies here
            ]
            ++ pkgs.lib.optionals pkgs.stdenv.isDarwin [
              # Additional frameworks on Darwin
              pkgs.libiconv
            ];
        };

        # Cross-compilation arguments
        crossArgs =
          commonArgs
          // {
            CARGO_BUILD_TARGET = "aarch64-unknown-linux-gnu";

            # Cross-compilation linker
            CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER = "${pkgsCross.stdenv.cc}/bin/${pkgsCross.stdenv.cc.targetPrefix}gcc";

            # Host dependencies for cross-compilation
            depsBuildBuild = [
              pkgsCross.stdenv.cc
            ];
          };

        # Build just the cargo dependencies (this will be cached and reused)
        cargoArtifacts = craneLibWithToolchain.buildDepsOnly commonArgs;
        cargoArtifactsCross = craneLibCross.buildDepsOnly crossArgs;

        # Build the actual package
        hello-rust = craneLibWithToolchain.buildPackage (commonArgs
          // {
            inherit cargoArtifacts;
          });

        # Cross-compiled build for aarch64
        hello-rust-aarch64 = craneLibCross.buildPackage (crossArgs
          // {
            cargoArtifacts = cargoArtifactsCross;
          });

        # Additional development tools and checks
        cargoClippy = craneLibWithToolchain.cargoClippy (commonArgs
          // {
            inherit cargoArtifacts;
            cargoClippyExtraArgs = "--all-targets -- --deny warnings";
          });

        cargoFmt = craneLibWithToolchain.cargoFmt commonArgs;

        cargoAudit = craneLibWithToolchain.cargoAudit (commonArgs
          // {
            inherit advisory-db;
          });

        cargoDoc = craneLibWithToolchain.cargoDoc (commonArgs
          // {
            inherit cargoArtifacts;
          });
      in {
        # Checks (run with `nix flake check`)
        checks = {
          inherit hello-rust cargoClippy cargoFmt cargoAudit cargoDoc;

          # Cross-compilation check
          hello-rust-aarch64 = hello-rust-aarch64;
        };

        # Packages
        packages = {
          # Default package (native)
          default = hello-rust;

          # All packages
          hello-rust = hello-rust;
          hello-rust-aarch64 = hello-rust-aarch64;

          # Documentation
          docs = cargoDoc;
        };

        # Apps for easy running
        apps = {
          default = flake-utils.lib.mkApp {
            drv = hello-rust;
          };

          hello-rust = flake-utils.lib.mkApp {
            drv = hello-rust;
          };
        };

        # Development shell
        devShells.default = craneLibWithToolchain.devShell {
          # Inherit inputs from checks and packages
          inputsFrom = [hello-rust cargoClippy];

          packages = with pkgs; [
            # Rust toolchain with cross-compilation support
            toolchainCross

            # Cross-compilation support
            pkgsCross.stdenv.cc

            # Development tools
            cargo-audit
            cargo-deny
            cargo-edit
            cargo-expand
            cargo-nextest
            cargo-outdated
            cargo-udeps
            cargo-watch

            # Additional useful tools
            bacon # background rust code checker
            just # command runner
            taplo # TOML formatter
            git # version control

            # System tools
            pkg-config

            # Optional: Add other cross-compilation targets
            # Uncomment these if you need more targets
            # fenix.packages.${system}.targets.wasm32-unknown-unknown.latest.rust-std
            # fenix.packages.${system}.targets.x86_64-pc-windows-gnu.latest.rust-std
          ];

          # Environment variables for cross-compilation
          CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER = "${pkgsCross.stdenv.cc}/bin/${pkgsCross.stdenv.cc.targetPrefix}gcc";
          RUST_SRC_PATH = "${toolchainCross}/lib/rustlib/src/rust/library";

          # Helpful shell hook
          shellHook = ''
            echo "🦀 Rust development environment loaded!"
            echo ""
            echo "📦 Available packages:"
            echo "  - hello-rust (native)     → nix build .#hello-rust"
            echo "  - hello-rust-aarch64      → nix build .#hello-rust-aarch64"
            echo ""
            echo "🔧 Development commands:"
            echo "  - cargo build                               # native build"
            echo "  - cargo build --target aarch64-unknown-linux-gnu  # cross-compile to aarch64"
            echo "  - cargo test                                # run tests"
            echo "  - cargo clippy                              # lint code"
            echo "  - cargo fmt                                 # format code"
            echo "  - nix flake check                           # run all Nix checks"
            echo ""
            echo "🎯 Available targets:"
            rustc --print target-list | grep -E "(aarch64|x86_64)" | head -5
          '';
        };

        # Formatter for `nix fmt`
        formatter = pkgs.alejandra;
      }
    );
}
