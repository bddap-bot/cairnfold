# The Rust toolchain scripts/avatar_core.sh builds the avatar evaluation core with, for every target the game ships.
{ pkgs ? import ./nixpkgs.nix {} }:
let
  overlay = import (builtins.fetchTarball {
    url = "https://github.com/oxalica/rust-overlay/archive/6ecf534a7c16e7c969f26838fdd8c93597ae93f3.tar.gz";
    sha256 = "1dyd8r7d0rcknfy7x4dr7vhs49r9z6n327kjz5ibgswwils1bj7s";
  });
in
(pkgs.extend overlay).rust-bin.stable."1.99.1".minimal.override {
  targets = [ "x86_64-unknown-linux-gnu" "aarch64-unknown-linux-gnu" "x86_64-pc-windows-gnullvm" "aarch64-linux-android" ];
}
