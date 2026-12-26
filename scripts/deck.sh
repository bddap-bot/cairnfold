#!/usr/bin/env bash
# Plays the game on a Steam Deck as Steam launches it, so Steam Input hands it the Deck's own controls:
#   deck.sh install BUNDLE.tar.gz   unpacks a linux-x64 package (scripts/package.sh) on the Deck, printing its REVISION
#   deck.sh put FILE NAME           copies FILE into the run's log directory as NAME
#   deck.sh log                     prints the run's log directory, as the Deck names it
#   deck.sh cat NAME                prints NAME from the run's log directory, nothing while there is none
#   deck.sh run LIMIT ARGS...       plays the installed game with ARGS through Steam, stopped after LIMIT seconds, and
#                                   exits with its status
#   deck.sh pull DIR                copies the run's log directory into DIR
#   deck.sh stop                    stops the game a run started, if it still runs
#   deck.sh address                 the Deck's address on its Wi-Fi
#   deck.sh join OUT_DIR            the installed game, in flat mode, joins this checkout's game hosting on this machine
#                                   over the Deck's Wi-Fi, the host the VR build's rig on the desktop renderer
#                                   (demo/deck-host.json, demo/deck-join.json); each captures the other, and the run
#                                   fails unless each digest counts the other player's avatar
# CAIRNFOLD_DECK is the host command, its words, that runs a bash command given as its last argument on the Deck, its
# standard input passed through. Steam launches the game from a non-Steam shortcut named Cairnfold whose target is
# ~/cairnfold-bench/launch.sh, which install writes; Steam reads shortcuts only as it starts, so the shortcut is added
# once, with Steam closed. Nothing else may use the Deck meanwhile.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
read -ra deck <<< "${CAIRNFOLD_DECK:?deck: CAIRNFOLD_DECK runs a bash command on the Deck}"
on() { "${deck[@]}" "$1"; }
# shellcheck disable=SC2016 # expanded on the Deck
dir='$HOME/cairnfold-bench'
# In memory, as a game writing its log or metrics to disk waits 20 to 40 ms whenever the filesystem commits its journal.
log=/dev/shm/cairnfold-bench

install() {
  on "set -e; rm -rf $dir/cairnfold $log; mkdir -p $dir $log; tar -xz -C $dir; cat $dir/cairnfold/REVISION" < "$1"
  # shellcheck disable=SC2016 # expanded on the Deck
  on "cat > $dir/launch.sh; chmod +x $dir/launch.sh" <<< '#!/bin/bash
log='"$log"'
mkdir -p "$log"
cd "$(dirname "$0")/cairnfold" || exit 1
mapfile -t args < ../launch.args
status=0
./cairnfold "${args[@]}" > "$log/godot.log" 2>&1 &
echo $! > "$log/pid"
wait $! || status=$?
rm "$log/pid"
echo "$status" > "$log/status"'
}

put() { on "mkdir -p $log; cat > $log/$(printf %q "$2")" < "$1"; }
log() { echo "$log"; }
pull() { mkdir -p "$1"; on "tar -c -C $log ." < /dev/null | tar -x -C "$1"; }
stop() { on "[ ! -f $log/pid ] || kill \$(cat $log/pid)" < /dev/null; }
address() { on "ip -4 -o addr show wlan0 | awk '{print \$4}' | cut -d/ -f1" < /dev/null; }

run() {
  local limit=$1 target game started=
  shift
  printf '%s\n' -- "$@" | on "mkdir -p $log; rm -f $log/status $log/pid; cat > $dir/launch.args"
  # A shortcut's game id, as Steam derives it from the shortcut's quoted target and its name.
  target=$(on "echo $dir/launch.sh" < /dev/null)
  game=$(python3 -c 'import sys, zlib; print((zlib.crc32(sys.argv[1].encode()) | 0x80000000) << 32 | 0x02000000)' "\"$target\"Cairnfold")
  # Steam may drop a launch it is sent while it starts up, so an unanswered one is sent again.
  for _ in 1 2 3; do
    # shellcheck disable=SC2016 # expanded on the Deck
    on 'steam=$(pgrep -u "$USER" -x steam | head -1)
      [ -n "$steam" ] || { echo "deck: Steam is not running" >&2; exit 1; }
      eval "$(tr "\0" "\n" < "/proc/$steam/environ" | grep -E "^(DISPLAY|WAYLAND_DISPLAY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=" | sed "s/^/export /")"
      nohup ~/.local/share/Steam/steam.sh steam://rungameid/'"$game"' > /dev/null 2>&1 &' < /dev/null
    for _ in $(seq 30); do
      sleep 2
      on "[ -f $log/pid ] || [ -f $log/status ]" < /dev/null && { started=1; break; }
    done
    [ -z "$started" ] || break
  done
  [ -n "$started" ] || { echo "deck: Steam did not start the Cairnfold shortcut" >&2; return 1; }
  SECONDS=0
  # Waited for on the Deck, a minute a command: each one started there runs beside the game it measures.
  until on "for _ in \$(seq 60); do [ ! -f $log/status ] || exit 0; sleep 1; done; exit 1" < /dev/null; do
    if [ "$SECONDS" -ge "$limit" ]; then
      stop || true
      echo "deck: the game was still running after $limit s" >&2
      return 1
    fi
    sleep 5
  done
  return "$(on "cat $log/status" < /dev/null)"
}

join() {
  local out port='' address host_address status=0
  out=$(realpath -m "$1")
  rm -rf "$out"
  mkdir -p "$out/host"
  # The host runs this checkout, so the Deck's build must be its revision.
  if [ "$(on "cat $dir/cairnfold/REVISION" < /dev/null)" != "$(git -C "$here" rev-parse HEAD)" ] || ! git -C "$here" diff --quiet HEAD; then
    echo "deck: the Deck's build is not this checkout's revision, committed" >&2
    return 1
  fi
  address=$(address)
  host_address=$(ip -4 route get "$address" | awk '{for (i = 1; i < NF; i++) if ($i == "src") print $(i + 1)}')
  CAIRNFOLD_QUIT_AFTER=400 "$here/render.sh" "$here/../demo/deck-host.json" "$out/host" -- --port 7480 > "$out/host.log" 2>&1 &
  local host=$!
  for _ in $(seq 120); do
    port=$(sed -n 's/^session: hosting on port \([0-9]*\)$/\1/p' "$out/host.log")
    [ -n "$port" ] && break
    sleep 1
  done
  [ -n "$port" ] || { kill "$host" 2> /dev/null || true; echo "deck: the host never hosted; see $out/host.log" >&2; return 1; }
  put "$here/../demo/deck-join.json" deck-join.json
  local at
  at=$(log)
  run 400 --flat --join "$host_address:$port" --script "$at/deck-join.json" --capture-dir "$at" --metrics "$at/metrics.json" ||
    status=$?
  wait "$host" || status=$?
  pull "$out/deck"
  [ "$status" = 0 ] || { echo "deck: a player exited $status; see $out/host.log and $out/deck/godot.log" >&2; return 1; }
  python3 - "$out" "$address" "$host_address" <<'PY'
import json, sys
out, address, host = sys.argv[1:]
for name, path in [("the host", f"{out}/host/host-joined.json"), ("the Deck", f"{out}/deck/deck-joined.json")]:
    if json.load(open(path))["avatars"] != 1:
        sys.exit(f"deck: {name} does not see the other player")
print(f"deck: the Deck at {address} joined the garden hosted at {host}; each sees the other")
PY
}

case ${1:-} in
  install) install "$2" ;;
  put) put "$2" "$3" ;;
  log) log ;;
  cat) on "cat $log/$(printf %q "$2") 2> /dev/null || true" < /dev/null ;;
  run) shift; run "$@" ;;
  pull) pull "$2" ;;
  address) address ;;
  join) join "$2" ;;
  stop) stop ;;
  *) echo "deck: no command ${1:-}" >&2; exit 1 ;;
esac
