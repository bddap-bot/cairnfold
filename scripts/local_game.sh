#!/usr/bin/env bash
# local_game.sh readies this checkout's game to run here: the evaluation core's linux library in its addon, and the
# imports and class names its scripts parse against, which a fresh checkout has neither of.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
core=$("$root/scripts/avatar_core.sh" linux-x64)
cp -r "$core/bin" "$root/game/addons/avatar_workshop/"
godot4 --headless --path "$root/game" --import
