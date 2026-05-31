default:
    @just --list

[unix]
fmt:
    nix fmt

[windows]
fmt:
    cargo +nightly fmt --all

[unix]
lint:
    nix flake check

[windows]
lint:
    cargo +nightly fmt --all --check
    cargo +stable clippy --all-features --all-targets -- -Dwarnings

[unix]
test *args:
    nix develop -c cargo nextest run --all-features --no-fail-fast --workspace {{args}}

[windows]
test *args:
    cargo +stable test --no-fail-fast --workspace {{args}}
