# Hello Rust - Cross-Compilation Example

A simple Rust "Hello World" project that demonstrates cross-compilation to aarch64 using Nix flakes, naersk, and fenix.

## Features

- Simple Rust binary that prints a greeting
- Nix flake configuration for reproducible builds
- Cross-compilation support for aarch64-unknown-linux-gnu
- Development shell with all necessary tools

## Building

### Native Build

```bash
# Build the native binary
nix build

# Run the native binary
nix run
```

### Cross-Compilation to aarch64

```bash
# Build for aarch64
nix build .#hello-rust-aarch64

# The binary will be in result/bin/hello-rust
```

### Development

```bash
# Enter development shell
nix develop

# Now you can use cargo commands directly
cargo build
cargo run

# Cross-compile manually
cargo build --target aarch64-unknown-linux-gnu
```

## Project Structure

```
.
├── flake.nix          # Nix flake configuration
├── flake.lock         # Nix flake lock file
├── Cargo.toml         # Rust project configuration
├── src/
│   └── main.rs        # Main Rust source file
└── README.md          # This file
```

## Nix Flake Features

- **fenix**: Provides Rust toolchains with cross-compilation support
- **naersk**: Builds Rust projects with Nix
- **Cross-compilation**: Supports building for aarch64-unknown-linux-gnu
- **Development shell**: Includes all necessary tools for development

## Available Nix Commands

- `nix build` - Build native binary
- `nix build .#hello-rust-aarch64` - Build aarch64 binary
- `nix run` - Run the native binary
- `nix develop` - Enter development shell

