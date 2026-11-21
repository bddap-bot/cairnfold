#!/usr/bin/env bash
# avatar_core.sh linux-x64|linux-arm64|windows|quest|lepton prints a directory holding, in bin/ as
# game/addons/avatar_workshop/avatar_core.gdextension names it, the evaluation core's extension for that target, and in
# notices/ its crates' licences and sources. Linux libraries link against the official templates' glibc, as engine.sh's do.
# avatar_core.sh reference prints a directory holding the core's own reference run of the Avatar Workshop fixture under
# its recording (avatar-core's `run` example), which scripts/avatar_traces.py holds the game's run against.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=scripts/pins.sh
. "$root/scripts/pins.sh"
addon=$root/game/addons/avatar_workshop
read -r repository commit archive < <(python3 -c 'import json, sys; p = json.load(open(sys.argv[1])); print(p["repository"], p["commit"], p["archive_sha256"])' "$addon/source.json")
case $1 in
  linux-x64) triple=x86_64-unknown-linux-gnu linker=$CAIRNFOLD_SDK_X64/bin/x86_64-godot-linux-gnu-gcc feature=linux.x86_64 ;;
  linux-arm64) triple=aarch64-unknown-linux-gnu linker=$CAIRNFOLD_SDK_ARM64/bin/aarch64-godot-linux-gnu-gcc feature=linux.arm64 ;;
  windows) triple=x86_64-pc-windows-gnullvm linker=$CAIRNFOLD_MINGW/bin/x86_64-w64-mingw32-clang feature=windows.x86_64 ;;
  quest|lepton)
    sdk=$(sed -n 's/^gradle_build\/min_sdk="\([0-9]*\)"$/\1/p' "$root/game/export_presets.cfg" | sort -u)
    [ "$(wc -l <<<"$sdk")" = 1 ] || { echo "avatar_core: the presets disagree on min_sdk" >&2; exit 1; }
    triple=aarch64-linux-android feature=android.arm64
    linker=$ANDROID_HOME/ndk/$android_ndk_version/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android$sdk-clang ;;
  reference) triple=reference feature= ;;
  *) echo "avatar_core: no target $1" >&2; exit 1 ;;
esac
[ "$1" = reference ] && library=script.tsv linker=$0 || library=$(sed -n "s|^$feature = \"res://addons/avatar_workshop/\(.*\)\"$|\1|p" "$addon/avatar_core.gdextension")
[ -n "$library" ] || { echo "avatar_core: avatar_core.gdextension names no $feature library" >&2; exit 1; }
rust=$(nix-build --no-out-link "$root/rust.nix")
key=$(cat "$0" "$root/scripts/crate_notices.py" <(printf '%s\n' "$repository" "$commit" "$archive" "$rust" "$(realpath "$linker")" "$library" \
  "${godot_rust_license[@]}" "${nanoserde_license[@]}") | sha256sum | cut -d' ' -f1)
dir=$cache/avatar-core
out=$dir/$triple-$key
if [ -f "$out/$library" ]; then
  echo "$out"
  exit 0
fi
mkdir -p "$dir"
# Outside $HOME, so no .cargo/config.toml above it applies.
work=$(mktemp -d)
log=$dir/$triple-$key.log
echo "avatar_core: building $triple-$key, log in $log" >&2
exec 3>&1 4>&2 > "$log" 2>&1
trap '[ $? = 0 ] || tail -60 "$log" >&4; rm -rf "$work"' EXIT
tar -xzf "$(fetch "${repository/github.com/codeload.github.com}/tar.gz/$commit" "$archive")" -C "$work" --strip-components=1
cd "$work"
cargo() {
  env -i HOME="$HOME" PATH="$rust/bin:$PATH" CARGO_HOME="$cache/cargo" CARGO_TARGET_DIR="$work/target" \
    "CARGO_TARGET_$(tr 'a-z-' 'A-Z_' <<<"$triple")_LINKER=$linker" cargo "$1" --locked --manifest-path "$work/avatar-godot/Cargo.toml" "${@:2}"
}
if [ "$1" = reference ]; then
  cargo run --release --example run -p avatar-core -- avatar-core/fixtures/reference/fixture-animator avatar-core/fixtures/unity-synthetic.glb "$work/out"
  done=$(mktemp -d -p "$dir")
  cp -a "$work/out/." "$done"
  mv -T "$done" "$out" 2>/dev/null || { rm -rf "$done"; [ -f "$out/$library" ]; }
  echo "$out" >&3
  exit 0
fi
cargo build --release --target "$triple"
mkdir -p "$work/out/$(dirname "$library")"
mv "$work/target/$triple/release/$(basename "$library")" "$work/out/$library"
cargo metadata --format-version 1 --filter-platform "$triple" | python3 "$root/scripts/crate_notices.py" "$work/out/notices" \
  "$work/Cargo.lock" "https://github.com/godot-rust/gdext=$(fetch "${godot_rust_license[@]}")" "nanoserde-derive=$(fetch "${nanoserde_license[@]}")"
mv -T "$work/out" "$out" 2>/dev/null || [ -f "$out/$library" ]
echo "$out" >&3
