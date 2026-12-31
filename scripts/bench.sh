#!/usr/bin/env bash
# Plays demo/stress.json and holds each phase to game/src/budget.gd's frame budget:
#   bench.sh OUT_DIR                     desktop: draw calls and primitives only, its GPU is no target
#   bench.sh OUT_DIR SSH_HOST BUNDLE.tar.gz UNWORN...
#     a Steam Frame unworn, from a scratch install beside ~/cairnfold. SteamVR pauses the game in standby, so UNWORN...
#     is a host command taking `--seconds N -- COMMAND` that runs it there with power.pauseCompositorOnStandby off,
#     restored after even if its caller dies. Its GPU times leave out a worn session's eye tracking and passthrough.
#   bench.sh OUT_DIR --android APK       the Quest adb reaches, its proximity sensor held closed
#   bench.sh OUT_DIR --deck BUNDLE.tar.gz
#     a Steam Deck in flat mode, a linux-x64 package launched by Steam as a player's game is (scripts/deck.sh,
#     CAIRNFOLD_DECK), the scene posing its hands as a VR player's. After its first second, no frame of a held phase
#     may take over 1.5 periods of Budget.FLAT_HZ.
#   bench.sh OUT_DIR --pc BUNDLE.tar.gz RUN...
#     a PC in flat mode, a linux-x64 package silent on a real display, RUN... a host command that runs its arguments
#     there. Held as a Deck is; a virtual display copies each frame back and holds no refresh.
# Records go to perf/RIG/SCENE/, committed with the tree they measured (records.sh).
# A phase whose head stood further than OFF_VIEW_M from where the scene's view put it fails the run, records nothing
# under perf/, and carries its view_off_m in OUT_DIR/record.json.
# On a PC the added players take half the cores this may run on, unless CAIRNFOLD_OTHERS=COMMAND execs its arguments on
# others: then the game has them all.
# Env: CAIRNFOLD_SCENE=SCRIPT.json; on a Quest, Deck or PC CAIRNFOLD_ARGS (game args, one per word); on a Quest CAIRNFOLD_COLD=1 (a fresh
# install: data cleared, saves kept, every unbaked shader compiled in the run) and CAIRNFOLD_REPLAY=CHUNK.jsonl (no budget,
# no record; also on the Frame, with CAIRNFOLD_AVATARS=DIR, the avatars folder pulled off the recording device, where the
# Frame's own lacks a file the record wears); CAIRNFOLD_PLAYERS=N adds N-1 headless
# players in view, CAIRNFOLD_WAVE=1 makes them flat-screen wavers; CAIRNFOLD_GUEST_AVATAR=FILE.vrm
# dresses them and, on a Quest, is pushed as bench/guest.vrm; CAIRNFOLD_CONTROL_AVATAR=FILE.vrm is pushed beside it as
# bench/control.vrm. CAIRNFOLD_CORPUS=DIR, on a PC or the Frame, measures DIR's corpus-N.glb files in the scene
# scripts/corpus_scene.py makes of them: before the eye one at a time, or with CAIRNFOLD_PLAYERS=N each worn by a player.
# A recording of corpus-N.glb in Unity (Avatar Workshop's reference/run.sh) beside it as DIR/recording-N is drawn on the
# device after its phase, into reference-N/<how it was drawn>/render.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out=$(realpath -m "$1")
mkdir -p "$out"
# Brings the most ducks there can be to the stress scene's ponds, two families of five.
seed=25
device=desktop
game=0
rig=desktop
build=$(git -C "$here" rev-parse HEAD)
players=${CAIRNFOLD_PLAYERS:-1}
read -ra extra <<< "${CAIRNFOLD_ARGS:-}"
replay=${CAIRNFOLD_REPLAY:+$(realpath "$CAIRNFOLD_REPLAY")}
case $players in [1-8]) ;; *) echo "bench: CAIRNFOLD_PLAYERS is 1 to 8" >&2; exit 1 ;; esac
[ -z "$replay" ] || { { [ "${2:-}" = --android ] || { [[ ${2:-} != --* ]] && [ $# -ge 4 ]; }; } && [ "$players" -eq 1 ]; } ||
  { echo "bench: CAIRNFOLD_REPLAY replays on a Quest or the Frame, alone" >&2; exit 1; }
hosting=
[ "$players" -eq 1 ] || hosting=7480
source=${CAIRNFOLD_SCENE:-$here/../demo/stress.json}
corpus=${CAIRNFOLD_CORPUS:+$(realpath "$CAIRNFOLD_CORPUS")}
if [ -n "$corpus" ]; then
  case ${2:---} in --pc|[!-]*) ;; *) echo "bench: CAIRNFOLD_CORPUS runs on a PC or the Frame" >&2; exit 1 ;; esac
  source=$out/avatar-corpus.json
  [ "$players" -eq 1 ] || source=$out/avatar-crowd.json
  python3 "$here/corpus_scene.py" "$corpus" "$players" "$here/../demo/full.json" > "$source"
  # The game names a worn avatar by its file's hash.
  (cd "$corpus" && sha256sum corpus-*.glb) > "$out/corpus.sha256"
fi
python3 - "$source" "$players" "${2:-}" > "$out/stress.json" <<'PY'
import json, sys
steps = json.load(open(sys.argv[1]))
players = int(sys.argv[2])
if players > 1:
    first = next(i for i, step in enumerate(steps) if step.get("op") == "label")
    steps.insert(first + 1, {"op": "until", "players": players, "seconds": 180})
if sys.argv[3] == "--deck":
    # Some 32 to 38 s after Steam launches a game, its web interface takes seven of a Deck's eight cores for tens of
    # milliseconds, holding the game off its core for up to 11.
    steps[:0] = [{"op": "label", "name": "-"}, {"op": "wait", "seconds": 45}]
print(json.dumps(steps))
PY
if [ -z "$replay" ]; then
  limit=$(python3 -c 'import json, sys; print(300 + 2 * round(sum(s.get("seconds", 0) for s in json.load(open(sys.argv[1])))))' "$out/stress.json")
else
  session=$(basename "$replay" .jsonl)
  session=${session%-*}
  read -r limit < <(python3 "$here/sessions.py" "$(dirname "$replay")" --json | python3 -c '
import json, sys
s = next((s for s in json.load(sys.stdin) if s["session"] == sys.argv[1] and s["replay"]), None)
print(300 + 2 * round(s["replay"]["seconds"])) if s else sys.exit(f"bench: {sys.argv[1]} holds no replay")' "$session")
fi
[ "$players" -eq 1 ] || "$here/local_game.sh" > "$out/import.log" 2>&1 ||
  { echo "bench: the other players' game did not import, see $out/import.log" >&2; exit 1; }
guest_avatar=()
if [ -n "${CAIRNFOLD_GUEST_AVATAR:-}" ]; then
  mkdir -p "$out/avatars"
  cp "$CAIRNFOLD_GUEST_AVATAR" "$out/avatars/"
  guest_avatar=(--avatars "$out/avatars")
fi
guests=()
measured=
stop() {
  local p
  for p in "${guests[@]}"; do kill "$p" 2>/dev/null || true; done
  [ -z "$measured" ] || kill -- "-$measured" 2>/dev/null || true
}
trap stop EXIT
# half first|last: that half of the physical cores this may run on, as taskset -c takes them.
half() {
  python3 - "$1" <<'PYTHON'
import os, sys
from pathlib import Path
cores = {}
for cpu in sorted(os.sched_getaffinity(0)):
    cores.setdefault(Path(f"/sys/devices/system/cpu/cpu{cpu}/topology/core_cpus_list").read_text(), []).append(str(cpu))
cores = list(cores.values())
at = len(cores) // 2
print(",".join(",".join(c) for c in (cores[:at] or cores if sys.argv[1] == "first" else cores[at:])))
PYTHON
}
# join CMD... -- ADDR: the other players, for the measured instance whose log CMD prints. `others`: what each runs under.
others=()
join() {
  local cmd=() addr port='' spots=("6 6" "10 2" "14 -2" "-6 8" "-10 4" "-12 -4" "2 12") wait=180 g x z
  # A folder of avatars takes minutes to reach the measured device.
  [ -z "$corpus" ] || wait=900
  [ -z "$corpus" ] || spots=("8.2 -1.3" "8.2 0" "8.2 1.3" "9.6 -2.1" "9.6 -0.7" "9.6 0.7" "9.6 2.1")
  while [ "$1" != -- ]; do cmd+=("$1"); shift; done
  addr=$2
  [ -n "$addr" ] || { echo "bench: no address for the measured instance" >&2; exit 1; }
  for _ in $(seq $wait); do
    port=$("${cmd[@]}" 2>/dev/null | sed -n 's/.*session: hosting on port \([0-9]*\).*/\1/p' | tail -1 || true)
    [ -n "$port" ] && break
    sleep 1
  done
  [ -n "$port" ] || { echo "bench: the measured instance never hosted" >&2; exit 1; }
  for ((g = 1; g < players; g++)); do
    read -r x z <<<"${spots[$((g - 1))]}"
    python3 - "$x" "$z" "$players" "${CAIRNFOLD_WAVE:-0}" > "$out/guest$g.json" <<'PYTHON'
import json, sys
x, z = map(float, sys.argv[1:3])
players, wave = map(int, sys.argv[3:])
steps = [{"op": "place", "x": x, "z": z}, {"op": "until", "players": players, "seconds": 180}]
if wave:
    steps += [{"op": "face", "at": [0, 1.4, 0]}]
    steps += [{"op": "flat", "action": "wave", "seconds": 3}] * 400
else:
    steps += [{"op": "view", "eye": [x, 1.65, z], "at": [0, 1.4, 0], "ground": True},
              {"op": "hands", "left": [-0.25, -0.35, -0.35], "right": [0.25, -0.3, -0.4]},
              {"op": "wait", "seconds": 1200}]
print(json.dumps(steps))
PYTHON
    local flat=()
    [ "${CAIRNFOLD_WAVE:-0}" != 1 ] || flat=(--flat)
    (cd "$out" && exec "${others[@]}" timeout 1500 godot4 --headless --max-fps 72 --path "$here/../game" --xr-mode off -- --desktop "${flat[@]}" --join "$addr:$port" \
      --port 7536 --avatar "$g" "${guest_avatar[@]}" --script "$out/guest$g.json") > "$out/guest$g.log" 2>&1 < /dev/null &
    guests+=($!)
  done
}
# same REVISION: the record is named for the build but the scene comes from this checkout, so the two must agree, and
# the other players run this checkout, so with them it must be its committed revision.
same() {
  local built=$1
  shift
  [ -n "$replay" ] || "$here/records.sh" --tree "$built" || exit 1
  [ "$players" -eq 1 ] || { [ "$built" = "$(git -C "$here" rev-parse "${@:-HEAD}")" ] && git -C "$here" diff --quiet HEAD; } ||
    { echo "bench: the build is $built, this checkout $(git -C "$here" rev-parse HEAD); other players need one revision, committed" >&2; exit 1; }
}
if [ "${2:-}" = --android ]; then
  device=quest
  apk=$3
  build=$("$here/quest-install.sh" --version "$apk")
  same "$build" --short HEAD
  pkg=$("$here/quest-install.sh" --package "$apk")
  # The game makes its own output dir: on a Quest 3 it cannot write into one the shell made.
  files=/sdcard/Android/data/$pkg/files
  dir=$files/bench
  # A host-side logcat over wireless adb stalls with no sign, so the headset records its own.
  tmp=/data/local/tmp/cairnfold
  log=$tmp-bench.log
  # Every "main: quitting" (printed once metrics close), the idle copy's included.
  quit=$tmp-quit.log
  # The dump is read whole: a grep stopping early would fail the pipe under pipefail.
  shows() {
    local dump
    dump=$(adb shell dumpsys "$1")
    grep -m1 "$2" <<< "$dump" | grep -q "${3:-}"
  }
  # start_log NAME SECONDS ARGS... The time limit ends the logger of a bench killed with none after it. The pid is
  # logcat's own: a headset's timeout, killed, leaves its child running.
  stop_log() {
    adb shell "for n in $*; do pid=\$(cat $tmp-\$n.pid 2> /dev/null) && grep -q logcat /proc/\$pid/cmdline 2> /dev/null && \
      kill \$pid; done; true"
  }
  start_log() {
    adb shell "nohup timeout $2 sh -c 'echo \$\$ > $tmp-$1.pid; exec logcat -v threadtime -v epoch $3' \
      > /dev/null 2>&1 < /dev/null &"
  }
  # A launch wedge that holds until reboot may begin before the launch that shows it, even in the gap since the last
  # bench, and an idle shell fills the log buffer in seconds. So the headset records between benches too, for half an
  # hour after each, without the tags that flood it.
  record_before() {
    stop_log before
    start_log before 1800 "-b main,system,events,crash -f $tmp-before.log -r 16384 -n 3 VolumetricWindow:S MRSS:S"
  }
  record_before
  rig=$(adb shell getprop ro.product.model | tr -d '\r' | tr 'A-Z ' 'a-z-')
  "$here/quest-install.sh" "$apk"
  # Unworn, the Guardian's lost-tracking dialog is drawn beside the game at the cost of its GPU time. Level 4 is the
  # highest clock sustained warm; left free the GPU moves between 525 and 587 MHz as it warms, and runs stop comparing.
  held_props=(guardian_pause=1 cpuLevel=4 gpuLevel=4)
  # Not the values read at the start: those of a bench killed before its restore would outlive every later one, and
  # leave a wearer no Guardian.
  default_props=(guardian_pause=0 cpuLevel= gpuLevel=)
  set_props() {
    local kv
    for kv in "$@"; do adb shell "setprop debug.oculus.${kv%%=*} '${kv#*=}'"; done
  }
  restore_headset() {
    set +e
    stop_log bench quit
    adb shell am broadcast -a com.oculus.vrpowermanager.automation_disable > /dev/null
    set_props "${default_props[@]}"
    adb shell am force-stop "$pkg"
    adb shell "rm -rf $files/replay"
    "$here/quest-install.sh" --settle "$apk"
    record_before
    stop
  }
  trap restore_headset EXIT
  [ "${CAIRNFOLD_COLD:-0}" != 1 ] || "$here/quest-install.sh" --clear "$apk"
  adb shell "rm -rf $dir $files/replay"
  adb push "$out/stress.json" "$files/bench.json" > /dev/null
  if [ -n "$replay" ]; then
    for chunk in "$(dirname "$replay")/$session"-*.jsonl; do adb push "$chunk" "$files/replay/${chunk##*/}" > /dev/null; done
  fi
  [ -z "${CAIRNFOLD_GUEST_AVATAR:-}" ] || adb push "$CAIRNFOLD_GUEST_AVATAR" "$dir/guest.vrm" > /dev/null
  [ -z "${CAIRNFOLD_CONTROL_AVATAR:-}" ] || adb push "$CAIRNFOLD_CONTROL_AVATAR" "$dir/control.vrm" > /dev/null
  set_props "${held_props[@]}"
  adb shell am broadcast -a com.oculus.vrpowermanager.prox_close > /dev/null
  for _ in $(seq 30); do
    shows vrpowermanager 'State: HEADSET_MOUNTED' && break
    sleep 1
  done
  shows vrpowermanager 'State: HEADSET_MOUNTED' || { echo "bench: the headset did not wake" >&2; exit 1; }
  # An open panel or toast makes the shell render beside the game, taking GPU time App= cannot show; a waking
  # shell's controller check or pause-at-start crashes Godot, and a first-time tip holds every launch. A fresh shell
  # replays still-posted toasts for 30 s, so each is snoozed for an hour, past the run.
  fresh_shell() {
    local app key
    for app in com.oculus.store com.oculus.panelapp.library com.oculus.firsttimenux com.oculus.guidebook com.oculus.vrshell; do
      adb shell am force-stop "$app"
    done
    sleep 10
    for key in $(adb shell dumpsys notification --noredact | sed -n 's/.*NotificationRecord(.* key=\([^:]*\): Notification(channel=vr_notifications_toast .*/\1/p'); do
      adb shell "cmd notification snooze --for 3600000 '$key'" > /dev/null
    done
  }
  fresh_shell
  stop_log before
  # Killed, it lost the lines it held for its next block.
  adb shell "logcat -b main,system,events,crash -d -v threadtime -v epoch > $tmp-before.log.tail; true"
  # The last bench's, which one killed never pulled; the name puts it among those a failed launch saves.
  adb shell "mv -f $log $tmp-before.log.bench 2> /dev/null; true"
  for try in 1 2 3; do
    adb shell am force-stop "$pkg"
    stop_log bench quit
    adb logcat -c
    adb shell "rm -f $log $quit"
    start_log bench $((limit + 900)) "-f $log"
    # Not -f, which holds lines back until they fill a block.
    start_log quit $((limit + 900)) "-e \"main: quitting\" > $quit"
    if [ -n "$replay" ]; then
      printf '%s\n' --replay "$files/replay/$(basename "$replay")" --metrics "$dir/metrics.json" --capture-dir "$dir" "${extra[@]}" > "$out/launch.args"
    else
      printf '%s\n' --script "$files/bench.json" --metrics "$dir/metrics.json" --capture-dir "$dir" --seed "$seed" \
        ${hosting:+--port "$hosting"} "${extra[@]}" > "$out/launch.args"
    fi
    adb push "$out/launch.args" "$files/launch.args" > /dev/null
    adb shell am start -n "$pkg/com.godot.game.GodotAppLauncher" > /dev/null
    sleep 15
    shows "activity activities" ResumedActivity "$pkg" && break
    if [ "$try" = 3 ]; then
      adb pull "$log" "$out/logcat-try$try.txt" > /dev/null || true
      adb shell "cat \$(ls -tr $tmp-before.log*)" > "$out/logcat-before.txt" || true
      adb shell dumpsys activity activities > "$out/activities.txt"
      if awk -v pkg="$pkg" '/Hist / { mine = index($0, " " pkg "/") > 0 } mine && /^ *app=null/ { found = 1 } END { exit !found }' "$out/activities.txt"; then
        echo "bench: the system holds the game's activity unbound to its running process, which restarting the shell does not clear: reboot the headset and rerun; see $out/activities.txt and $out/logcat-before.txt" >&2
      else
        echo "bench: the game would not start; see $out/logcat-try*.txt and $out/logcat-before.txt" >&2
      fi
      exit 1
    fi
    echo "bench: launch $try did not hold, restarting the shell" >&2
    fresh_shell
    adb pull "$log" "$out/logcat-try$try.txt" > /dev/null || true
  done
  if [ "$players" -gt 1 ]; then
    join adb shell cat "$log" -- "$(adb shell ip -4 -o addr show wlan0 | awk '{print $4}' | cut -d/ -f1)"
  fi
  # A dropped adb connection is no end. A Quest 2 can hang shutdown after its last AudioTrack stop for good, so a game
  # still running a grace after quitting, its metrics closed, is stopped and its run kept.
  ended=
  quitted=
  SECONDS=0
  while [ "$SECONDS" -lt $((limit + 300)) ]; do
    sleep 1
    state=$(adb shell "pidof $pkg > /dev/null || echo gone; grep -q \" \$(pidof $pkg) \" $quit && echo quit; true" 2> /dev/null | tr -d '\r') || state=
    case $state in *gone*) ended=1; break ;; esac
    case $state in *quit*) : "${quitted:=$SECONDS}" ;; esac
    [ -z "$quitted" ] || [ $((SECONDS - quitted)) -lt 30 ] || break
  done
  stop_log bench quit
  adb pull "$log" "$out/logcat.txt" > /dev/null
  if [ -z "$ended" ]; then
    adb shell am force-stop "$pkg"
    [ -n "$quitted" ] || { echo "bench: the game was still running after $((limit + 300)) s; see $out/logcat.txt" >&2; exit 1; }
    echo "bench: the game quit but was still running $((SECONDS - quitted)) s later; stopped it" >&2
  fi
  adb pull "$dir/." "$out/" > /dev/null
  if [ -n "$replay" ]; then
    python3 "$here/sessions.py" "$(dirname "$replay")" --replayed "$out/metrics.json" | tee "$out/replayed.txt"
    exit
  fi
elif [ "${2:-}" = --deck ]; then
  device=deck
  rig=steam-deck
  build=$("$here/deck.sh" install "$3")
  same "$build"
  "$here/deck.sh" put "$out/stress.json" stress.json
  log=$("$here/deck.sh" log)
  trap '"$here/deck.sh" stop || true; stop' EXIT
  "$here/deck.sh" run "$limit" --flat --posed-hands --script "$log/stress.json" --metrics "$log/metrics.json" --capture-dir "$log" \
    --garden "$log/gardens" --seed "$seed" ${hosting:+--port "$hosting"} "${extra[@]}" &
  remote=$!
  [ "$players" -eq 1 ] || join "$here/deck.sh" cat godot.log -- "$("$here/deck.sh" address)"
  wait "$remote" || game=$?
  "$here/deck.sh" pull "$out"
elif [ "${2:-}" = --pc ]; then
  device=pc
  rig=pc
  rm -rf "$out/cairnfold"
  tar -xzf "$3" -C "$out"
  build=$(cat "$out/cairnfold/REVISION")
  same "$build"
  [ -z "$corpus" ] || sed -i "s|corpus:|$corpus/|g" "$out/stress.json"
  mkdir -p "$out/home"
  alone=()
  if [ "$players" -gt 1 ]; then
    # The other players' machines are not the one measured: on its cores they hold its threads up.
    read -ra others <<< "${CAIRNFOLD_OTHERS:-}"
    if [ ${#others[@]} -eq 0 ]; then
      alone=(taskset -c "$(half last)")
      others=(taskset -c "$(half first)")
    fi
  fi
  XDG_DATA_HOME=$out/home setsid "${alone[@]}" "${@:4}" timeout --foreground "$limit" "$out/cairnfold/cairnfold" --audio-driver Dummy --xr-mode off -- --desktop --flat --posed-hands \
    --script "$out/stress.json" --metrics "$out/metrics.json" --capture-dir "$out" --garden "$out/gardens" --seed "$seed" \
    ${hosting:+--port "$hosting"} "${extra[@]}" > "$out/godot.log" 2>&1 &
  measured=$!
  [ "$players" -eq 1 ] || join cat "$out/godot.log" -- 127.0.0.1
  wait "$measured" || game=$?
  measured=
elif [ $# -ge 4 ]; then
  device=frame
  rig=frame
  ssh "$2" 'set -e; rm -rf cairnfold-bench; mkdir cairnfold-bench; tar -xz -C cairnfold-bench; mkdir cairnfold-bench/cairnfold/log' < "$3"
  build=$(ssh -n "$2" cat cairnfold-bench/cairnfold/REVISION)
  same "$build"
  scp -q "$out/stress.json" "$2:cairnfold-bench/cairnfold/log/stress.json"
  play="--script \"\$PWD/log/stress.json\" --garden \"\$PWD/log/gardens\" --seed $seed${hosting:+ --port $hosting}"
  if [ -n "$replay" ]; then
    ssh -n "$2" mkdir cairnfold-bench/replay
    scp -q "$(dirname "$replay")/$session"-*.jsonl "$2:cairnfold-bench/replay/"
    play="--replay \"\$HOME/cairnfold-bench/replay/$(basename "$replay")\""
    if [ -n "${CAIRNFOLD_AVATARS:-}" ]; then
      scp -qr "$CAIRNFOLD_AVATARS" "$2:cairnfold-bench/replay/avatars"
      play="$play --avatars \"\$HOME/cairnfold-bench/replay/avatars\""
    fi
  fi
  trap 'ssh -n "$2" "rm -rf cairnfold-bench/corpus; [ ! -f cairnfold-bench/cairnfold/log/pid ] || kill \$(cat cairnfold-bench/cairnfold/log/pid)" || true; stop' EXIT
  if [ -n "$corpus" ]; then
    scp -qr "$corpus" "$2:cairnfold-bench/corpus"
    at=$(ssh -n "$2" pwd)/cairnfold-bench/corpus
    sed "s|corpus:|$at/|g" "$out/stress.json" | ssh "$2" 'cat > cairnfold-bench/cairnfold/log/stress.json'
  fi
  # shellcheck disable=SC2016 # expanded on the headset
  "${@:4}" --seconds $((limit + 60)) -- 'cd ~/cairnfold-bench/cairnfold
    export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)} DISPLAY=${DISPLAY:-:0}
    status=0; timeout '"$limit"' ./cairnfold -- '"$play"' --metrics "$PWD/log/metrics.json" --capture-dir "$PWD/log" > log/godot.log 2>&1 & echo $! > log/pid; wait $! || status=$?
    rm log/pid; echo "bench: $(cat REVISION) exit $status"; exit $status' &
  remote=$!
  if [ "$players" -gt 1 ]; then
    join ssh -n "$2" cat cairnfold-bench/cairnfold/log/godot.log -- \
      "$(ssh -n "$2" "ip -4 route get 1.1.1.1" | awk '{for (i = 1; i < NF; i++) if ($i == "src") print $(i + 1)}')"
  fi
  wait "$remote" || game=$?
  scp -rq "$2:cairnfold-bench/cairnfold/log/*" "$out/"
  if [ -n "$replay" ]; then
    [ ! -f "$out/metrics.json" ] || python3 "$here/sessions.py" "$(dirname "$replay")" --replayed "$out/metrics.json" | tee "$out/replayed.txt"
    exit "$game"
  fi
else
  same "$build"
  setsid env CAIRNFOLD_QUIT_AFTER="$limit" CAIRNFOLD_TIMEOUT=$((limit + 300)) "$here/render.sh" "$out/stress.json" "$out" -- --seed "$seed" ${hosting:+--port "$hosting"} > "$out/godot.log" 2>&1 &
  measured=$!
  [ "$players" -eq 1 ] || join cat "$out/godot.log" -- 127.0.0.1
  wait "$measured"
  measured=
fi
if [ "$players" -gt 1 ] && grep -qs "driver: until .* timed out" "$out"/godot.log "$out"/logcat.txt "$out"/guest*.log; then
  echo "bench: not all $players players joined" >&2
  exit 1
fi
scene=$(basename "$source" .json)
record=$here/../perf/$rig/$scene/$(date -u +%Y%m%dT%H%M%SZ)-${build:0:7}.json
failed=
PYTHONPATH=$here python3 - "$out" "$device" "$record" "$players" <<'PY' || failed=1
import bisect, hashlib, json, os, re, sys
from files_drawn import said
import spells
from past_budget import past_budget
out, device, record, players = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
hashes = os.path.join(out, "corpus.sha256")
corpus = dict(line.split() for line in open(hashes)) if os.path.exists(hashes) else {}
for name in ["logcat.txt", "godot.log"]:
    path = os.path.join(out, name)
    if os.path.exists(path):
        with open(path, errors="replace") as log:
            for line in log:
                if "When supplying a custom region, it must be contained within the framebuffer rectangle" in line:
                    sys.exit(f"bench: invalid framebuffer region; rendering failed, see {name}")
                # A shader that fails to compile draws nothing, so the frame times still pass.
                if "SHADER ERROR" in line:
                    at = next(log, "")
                    at = at[at.index("at:"):].strip() if "at:" in at else ""
                    sys.exit(f"bench: {line[line.index('SHADER ERROR'):].strip()} {at}; see {name}")
d = json.load(open(os.path.join(out, "metrics.json")))
script = json.load(open(os.path.join(out, "stress.json")))
labels = {s["name"]: s for s in script if s.get("op") == "label"}
# A phase draws what every step before it left standing: moving the stress scene's trees from before its village to beside
# it tripled the village's GPU time on an unchanged game.
played, scenes, at = hashlib.sha256(), {}, None
for step in script:
    at = step["name"] if step.get("op") == "label" else at
    played.update(json.dumps(step, sort_keys=True).encode())
    scenes[step.get("label", "held" if step.get("op") == "held_cost" else at)] = played.hexdigest()[:12]
budget = d["info"]["budget"]
phases = {}
ARRIVING = next((name for name, step in labels.items() if step.get("arriving")), None)
for s in d["seconds"]:
    if s["label"] not in ("-", ARRIVING):
        phases.setdefault(s["label"], []).append(s)
if not phases:
    sys.exit("bench: the run measured no phase; see the game's log")
OFF_VIEW_M = 0.1
off_view = {name: max(s["view_off_m"] for s in secs if "view_off_m" in s) for name, secs in phases.items() if any(s.get("view_off_m", 0) > OFF_VIEW_M for s in secs)}
if device == "frame" and not d["info"].get("xr"):
    sys.exit("bench: the game ran without an XR session; see the game's log")
if device in ("deck", "pc") and not d["info"].get("flat"):
    sys.exit("bench: the game did not come up in flat mode; see the game's log")
gpu, timewarp, dropped, foreign = {}, {}, set(), {}
# A second that skipped draws whose pipelines were compiling drew less than its scene (after a cold start meadow read
# 3.7 to 6.1 ms against 8.3 whole); a phase with only such seconds is incomplete and gets no verdict.
unready = {id(s) for s in d["seconds"] if s.get("skipped")}
incomplete = set()
if device in ("frame", "deck"):
    for name, secs in phases.items():
        timed = [s for s in secs[1:] if "gpu_ms" in s]
        whole = [s for s in timed if id(s) not in unready]
        if timed and not whole:
            incomplete.add(name)
        gpu[name] = [s["gpu_ms"] / s["frames"] for s in whole or timed]
elif device == "pc":
    for name, secs in phases.items():
        gpu[name] = [s["viewport_gpu_ms"] for s in secs[1:] if "viewport_gpu_ms" in s and id(s) not in unready]
elif device == "quest":
    # Another process rendering shares the GPU, so its seconds leave their phase unless the phase has no other. A
    # line's phase is the metrics second it falls in: logcat drops lines under load, the game's label prints among them.
    ends = [s["unix"] for s in d["seconds"]]
    second = lambda t: d["seconds"][bisect.bisect_left(ends, t)] if t <= ends[-1] else None
    at = lambda t: second(t)["label"] if second(t) else "-"
    phase, step, game_pid, crash, done = "-", None, None, None, False
    lines, others, hands, handed = {}, [], set(), set()
    for line in open(os.path.join(out, "logcat.txt"), errors="replace"):
        m = re.match(r"\s*(\d+\.\d+)\s+(\d+)\s+\d+\s+\w\s+(\S+)", line)
        if not m:
            continue
        t, pid = float(m.group(1)), m.group(2)
        label = at(t)
        # The idle headset's own game may still print as it gives way; the launched one's engine banner names it.
        if m.group(3).startswith("godot") and (game_pid is None or "Godot Engine v" in line):
            game_pid = pid
        if label != "-":
            phase = label
        m = re.search(r"HANDTRACKING hand (\d+) status set to (\w+)", line)
        if m:
            (hands.add if m.group(2) == "Tracked" else hands.discard)(m.group(1))
        if hands and label != "-":
            handed.add(label)
        if pid == game_pid and "driver: done" in line:
            done = True
        # A crash's last seconds have no metrics rows, so the driver's step print places it.
        if pid == game_pid and "driver: {" in line:
            step = line.split("driver: ", 1)[1].strip()
        m = re.search(r"Fatal signal \d+ \(\w+\).*", line)
        if m and pid == game_pid and crash is None:
            where = f"in its step {step}, its last recorded phase {phase}" if step else f"in its last recorded phase {phase}"
            crash = f"bench: the game crashed {where}: {m.group(0).strip()}; see logcat.txt"
        m = re.search(r"VrApi.*FPS=(\d+)/\d+.*App=([\d.]+)ms", line)
        if m and label != "-" and pid == game_pid:
            tw = re.search(r"TW=([\d.]+)ms", line)
            lines.setdefault(label, []).append((t, float(m.group(2)), tw and float(tw.group(1))))
        elif m and not done:
            others.append((t, pid))
    if crash or (game_pid and not done):
        sys.exit(crash or f"bench: the game died during {phase} before its script ended; see logcat.txt")
    if handed:
        sys.exit("bench: the headset tracked a hand during " + ", ".join(sorted(handed)) + ", which the game drew; see logcat.txt")
    # A runtime line and a metrics second each cover the second up to their time, so two overlap within a second.
    near = lambda x: {pid for t, pid in others if pid != game_pid and abs(x - t) < 1}
    for name, secs in phases.items():
        for s in secs:
            if near(s["unix"]):
                dropped.add(id(s))
                foreign.setdefault(name, set()).update(near(s["unix"]))
    # A phase's first second takes its edits; a phase of one second, as a put lands, keeps it.
    for label, v in lines.items():
        v = v[1:] or v
        v = [g for g in v if not near(g[0])] or v
        whole = [g for g in v if id(second(g[0])) not in unready]
        if not whole:
            incomplete.add(label)
        v = whole or v
        gpu[label] = [g[1] for g in v]
        timewarp[label] = [g[2] for g in v if g[2] is not None]
    unmeasured = [name for name in phases if not gpu.get(name) and not name.startswith("sweep/")]
    if unmeasured:
        sys.exit("bench: no runtime GPU time for " + ", ".join(unmeasured) + "; see logcat.txt")
print(f"{device}: budget {budget['gpu_ms']:.2f} ms of GPU time a frame at {budget['refresh_hz']:.0f} Hz, held on a Quest"
      + (f"; no frame over {1.5 * 1000.0 / budget['flat_hz']:.1f} ms, held on a Deck and a PC" if device in ("deck", "pc") else ""))
landings = {}
for s in d["seconds"]:
    for w in s.get("landings", []):
        landings.setdefault(w["label"], []).append(w)
print(f"{'phase':18} {'frame p50':>9} {'p99':>7} {'late':>5} {'draws':>6} {'prims':>9} {'land max':>8} {'land late':>9} {'gpu ms':>7}" + (f" {'cyc/us':>6} {'step':>4} {'others':>6} {'on cpu':>6}" if device == "frame" else f" {'longest':>8}" if device in ("deck", "pc") else ""))
over = []
summary = {}
mid = lambda xs: sorted(xs)[len(xs) // 2] if xs else float("nan")
for name, secs in phases.items():
    tail = secs[1:] or secs
    kept = [s for s in tail if id(s) not in dropped] or tail
    left_out = [s for s in secs if id(s) in dropped and s not in kept]
    late = sum(s["late"] for s in secs if s not in left_out)
    secs = kept
    summary[name] = {"p50": mid([s["p50"] for s in secs]), "p99": max(s["p99"] for s in secs), "late": late,
                     "draws": max(s["draws"] for s in secs), "prims": max(s["prims"] for s in secs)}
    windows = [{"frames": len(w["frames_ms"]), "max": w["max"], "late": w["late"]} for w in landings.get(name, [])]
    landed = f"{max(w['max'] for w in windows):8.2f} {sum(w['late'] for w in windows):9}" if windows else f"{'-':>8} {'-':>9}"
    t = summary[name]
    row = f"{name:18} {t['p50']:9.2f} {t['p99']:7.2f} {late:5} {t['draws']:6} {t['prims']:9} {landed}"
    # A phase's median hides whole seconds at half rate, so its record keeps the second with the most late frames.
    worst = max(secs, key=lambda s: s["late"])
    summary[name]["worst"] = {"late": worst["late"], "p50": worst["p50"], "p99": worst["p99"]}
    if windows:
        summary[name]["landings"] = windows
    if name in foreign:
        summary[name]["foreign"] = {"pids": sorted(foreign[name]), "dropped_s": len(left_out)}
    if name in incomplete:
        summary[name]["incomplete"] = True
    stalls = [{k: st[k] for k in ("ms", "notes", "compiled")} for s in phases[name] for st in s.get("stalls", [])]
    if stalls:
        summary[name]["stalls"] = stalls
    steps = [s["step"] for s in secs if "step" in s]
    if steps:
        summary[name]["step"] = mid(steps)
        pinned = [s["pinned"] for s in secs if "pinned" in s]
        if pinned:
            summary[name]["pinned"] = all(pinned) and len(set(steps)) == 1
    fullest = max(phases[name], key=lambda s: s.get("fill", 0.0))
    fill = fullest.get("fill", 0.0)
    summary[name]["fill"] = fill
    summary[name]["scene"] = scenes.get(name) or scenes.get(name.split("/")[0], played.hexdigest()[:12])
    if "charges" in fullest:
        summary[name]["charges_ms"] = fullest["charges"]
    mains = [s["main_ms"] for s in secs if s.get("main_ms") and all(s["main_ms"].values())]
    if mains:
        summary[name]["main_ms"] = {k: round(mid([m[k]["p50"] for m in mains]), 3) for k in mains[0]}
    on_cpu = [s["on_cpu_ms"]["p50"] for s in secs if "on_cpu_ms" in s]
    if on_cpu:
        summary[name]["on_cpu_ms"] = round(mid(on_cpu), 3)
    for part in ("avatars_ms",):
        timed = [s[part] for s in secs if part in s]
        if timed:
            summary[name][part] = round(mid(timed), 3)
    # The quietest frame of any second: the music played throughout the phase only if this is far above silence (-200).
    music = [s["music_db"] for s in phases[name] if "music_db" in s]
    if music:
        summary[name]["music_db"] = min(music)
    mem = [s["mem_mb"] for s in secs if "mem_mb" in s]
    if mem:
        summary[name]["mem_mb"] = {k: max(m[k] for m in mem) for k in mem[0]}
    drawn = [s["context"]["avatars"] for s in secs if s.get("context", {}).get("avatars")]
    if drawn:
        # A figure drawn another way moves to the end of the list, so its seconds are matched by its file.
        summary[name]["avatars"] = [{**a, "file": corpus.get(a["file"], os.path.basename(a["file"])), "core_ms": mid([b["core_ms"] for d in drawn for b in d if (b["file"], b["own"]) == (a["file"], a["own"])])}
                                    for a in drawn[-1]]
    mhz = [s["gpu_cycles_per_busy_us"] for s in secs if "gpu_cycles_per_busy_us" in s]
    if mhz:
        summary[name]["gpu_cycles_per_busy_us"] = mid(mhz)
    # Each other process's GPU time a refresh period, none in a second it is absent: the compositor draws one frame a refresh.
    procs = {proc for s in secs for proc in s.get("others_gpu_ms", {})}
    if procs:
        summary[name]["others_gpu_ms"] = {proc: round(mid([s.get("others_gpu_ms", {}).get(proc, 0.0) / s["refresh_hz"] for s in secs]), 3)
                                          for proc in sorted(procs)}
    others_total = [sum(s.get("others_gpu_ms", {}).values()) / s["refresh_hz"] for s in secs] if procs else []
    if gpu.get(name):
        g = mid(gpu[name])
        summary[name]["gpu_ms"] = round(g, 3)
        if timewarp.get(name):
            summary[name]["timewarp_ms"] = round(mid(timewarp[name]), 3)
        row += f" {g:7.2f}"
        if device == "frame":
            row += (f" {mid(mhz):6.0f}" if mhz else f" {'-':>6}") + (f" {mid(steps):4}" if steps else f" {'-':>4}")
            row += f" {mid(others_total):6.2f}" if others_total else f" {'-':>6}"
            row += f" {mid(on_cpu):6.2f}" if on_cpu else f" {'-':>6}"
        if name in incomplete:
            row += " incomplete"
        elif device == "quest":
            measured = past_budget(labels.get(name, {"name": name}), fill)
            if g <= budget["gpu_ms"]:
                row += " holds"
            elif measured:
                row += f" past the build budget ({fill:.2f})" if fill > 1 else " measures"
            else:
                row += " OVER"
                over.append(name)
    if device in ("deck", "pc"):
        # A second's frame count swings by one with where the second falls against the display's refresh, so a phase
        # holds by its longest frame: none may miss the refresh after the one it was due for.
        longest = max(s["max"] for s in secs)
        summary[name]["longest_ms"] = longest
        if not gpu.get(name):
            row += f" {'-':>7}"
        row += f" {longest:8.2f}"
        if name in incomplete:
            pass
        elif longest <= 1.5 * 1000.0 / budget["flat_hz"]:
            row += " holds"
        elif past_budget(labels.get(name, {"name": name}), fill):
            row += f" past the build budget ({fill:.2f})" if fill > 1 else " measures"
        else:
            row += " OVER"
            over.append(name)
    files = [a for a in summary[name].get("avatars", []) if a["file"]]
    if files:
        standing = [a for a in files if a["way"].startswith("as a built-in")]
        row += f"  {len(files) - len(standing)} of {len(files)} from their files"
        for a in standing:
            row += "".join(f"\n    {a['file']} {said(way)}" for way in a.get("held_out", []))
    if name in foreign:
        row += f"  pid {', '.join(sorted(foreign[name]))} rendered, {len(left_out)} s left out"
    if name in off_view:
        summary[name]["view_off_m"] = off_view[name]
        row += f"  INVALID: head {off_view[name]:.2f} m off the scene's view"
    print(row)
arrival = {}
if ARRIVING:
    since = next((i for i, s in enumerate(d["seconds"]) if s["label"] == ARRIVING), None)
    if since is None:
        sys.exit(f"bench: the run measured no second of {ARRIVING}; see the game's log")
    until = max(i for i, s in enumerate(d["seconds"]) if s["label"] != "-")
    secs = d["seconds"][since:until + 1]
    longest = max(s["max"] for s in secs)
    stalls = [{"at_s": round(s["t"] - secs[0]["t"], 1), **{k: st[k] for k in ("ms", "main_ms", "main_after_ms", "notes", "compiled") if k in st}}
              for s in secs for st in s.get("stalls", []) if st["ms"] > budget["arrival_ms"]]
    arrival = {"arrival": {"seconds": len(secs), "longest_ms": longest, "late": sum(s["late"] for s in secs), "stalls": stalls}}
    print(f"{ARRIVING} to the last phase: {len(secs)} s, longest frame {longest:.1f} ms" + (" OVER" if longest > budget["arrival_ms"] else " holds"))
    if longest > budget["arrival_ms"]:
        over.append(ARRIVING)
falls = spells.spells(d["seconds"])
if falls:
    print(spells.report(falls))
if any(map(spells.late, falls)):
    over.append("the quality ladder's way back")
if not off_view:
    os.makedirs(os.path.dirname(record), exist_ok=True)
for path in [os.path.join(out, "record.json")] + ([] if off_view else [record]):
    with open(path, "w") as f:
        json.dump({"budget_gpu_ms": budget["gpu_ms"], **({"players": players} if players > 1 else {}), **arrival, "spells": falls, "phases": summary}, f, indent=1)
if over:
    print("over budget: " + ", ".join(over))
if off_view:
    sys.exit("bench: the head stood off the scene's view in " + ", ".join(f"{n} ({m:.2f} m)" for n, m in off_view.items()) + "; nothing recorded under perf/")
print(f"recorded {os.path.relpath(record)}")
if over:
    sys.exit(1)
PY
[ ! -f "$record" ] || python3 "$here/trend.py" "$rig" "$scene" || failed=1
[ "$game" = 0 ] || { echo "bench: the game exited $game; see $out/godot.log" >&2; exit 1; }
[ -z "$failed" ] || exit 1
