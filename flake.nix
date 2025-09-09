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

        # Rust toolchain with cross-compilation support
        toolchain = fenix.packages.${system}.combine [
          fenix.packages.${system}.complete.toolchain
          fenix.packages.${system}.targets.aarch64-unknown-linux-gnu.latest.rust-std
        ];

        # Single naersk instance with our custom toolchain
        naersk-lib = pkgs.callPackage naersk {
          cargo = toolchain;
          rustc = toolchain;
        };

        # Common package metadata
        packageMeta = {
          src = ./.;
          version = "0.1.0";
        };

        # Cross-compilation configuration for aarch64
        aarch64CrossConfig = {
          CARGO_BUILD_TARGET = "aarch64-unknown-linux-gnu";
          CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER = "${pkgs.pkgsCross.aarch64-multiplatform.stdenv.cc}/bin/aarch64-unknown-linux-gnu-gcc";

          # Cross-compilation dependencies
          depsBuildBuild = with pkgs; [
            pkgsCross.aarch64-multiplatform.stdenv.cc
          ];

          nativeBuildInputs = with pkgs; [
            pkgsCross.aarch64-multiplatform.stdenv.cc
          ];
        };

        # Helper function to build packages with optional cross-compilation
        mkPackage = {
          pname,
          crossTarget ? null,
        }: let
          baseBuild = packageMeta // {inherit pname;};
          crossBuild =
            if crossTarget == "aarch64"
            then aarch64CrossConfig
            else {};
        in
          naersk-lib.buildPackage (baseBuild // crossBuild);

        # Package definitions
        hello-rust = mkPackage {pname = "hello-rust";};
        hello-rust-aarch64 = mkPackage {
          pname = "hello-rust-aarch64";
          crossTarget = "aarch64";
        };
      in {
        # Default package (native)
        packages.default = hello-rust;

        # All packages
        packages = {
          inherit hello-rust hello-rust-aarch64;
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

            # Cross-compilation targets and tools
            fenix.packages.${system}.targets.aarch64-unknown-linux-gnu.latest.rust-std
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
