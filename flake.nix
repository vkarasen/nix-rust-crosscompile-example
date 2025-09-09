{
  description = "Hello Rust - Cross-compilable Rust project with Nix";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";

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
    flake-utils,
    fenix,
    naersk,
  }:
    flake-utils.lib.eachDefaultSystem (
      system: let
        pkgs = nixpkgs.legacyPackages.${system};

        # Native toolchain
        toolchain = fenix.packages.${system}.complete.toolchain;

        # Cross-compilation toolchain for aarch64 (just the target, not the full toolchain)
        aarch64-rust-std = fenix.packages.${system}.targets.aarch64-unknown-linux-gnu.latest.rust-std;

        # Native toolchain with aarch64 target
        toolchain-with-targets = fenix.packages.${system}.combine [
          fenix.packages.${system}.complete.toolchain
          fenix.packages.${system}.targets.aarch64-unknown-linux-gnu.latest.rust-std
        ];

        # Native naersk (for native builds)
        naersk-lib = pkgs.callPackage naersk {
          cargo = toolchain-with-targets;
          rustc = toolchain-with-targets;
        };

        # Cross-compilation naersk (still uses native cargo/rustc but with cross-compilation setup)
        naersk-cross = pkgs.callPackage naersk {
          cargo = toolchain-with-targets;
          rustc = toolchain-with-targets;
        };

        # Native build
        hello-rust = naersk-lib.buildPackage {
          src = ./.;
          pname = "hello-rust";
          version = "0.1.0";
        };

        # Cross-compiled build for aarch64
        hello-rust-aarch64 = naersk-cross.buildPackage {
          src = ./.;
          pname = "hello-rust-aarch64";
          version = "0.1.0";

          # Cross-compilation configuration
          CARGO_BUILD_TARGET = "aarch64-unknown-linux-gnu";

          # Cross-compilation linker
          CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER = "${pkgs.pkgsCross.aarch64-multiplatform.stdenv.cc}/bin/aarch64-unknown-linux-gnu-gcc";

          # Add cross-compilation dependencies
          depsBuildBuild = with pkgs; [
            pkgsCross.aarch64-multiplatform.stdenv.cc
          ];

          nativeBuildInputs = with pkgs; [
            pkgsCross.aarch64-multiplatform.stdenv.cc
            aarch64-rust-std
          ];
        };
      in {
        # Default package (native)
        packages.default = hello-rust;

        # All packages
        packages = {
          hello-rust = hello-rust;
          hello-rust-aarch64 = hello-rust-aarch64;
        };

        # Development shell
        devShells.default = pkgs.mkShell {
          buildInputs = with pkgs; [
            # Rust toolchain with cross-compilation support
            (fenix.packages.${system}.complete.withComponents [
              "cargo"
              "clippy"
              "rust-src"
              "rustc"
              "rustfmt"
            ])

            # Add aarch64 target
            aarch64-rust-std

            # Cross-compilation tools
            pkgsCross.aarch64-multiplatform.stdenv.cc

            # Additional development tools
            cargo-watch
            cargo-edit
          ];

          # Environment variables for cross-compilation
          CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER = "${pkgs.pkgsCross.aarch64-multiplatform.stdenv.cc}/bin/aarch64-unknown-linux-gnu-gcc";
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
      }
    );
}
