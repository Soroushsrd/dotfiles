#!/usr/bin/env bash
# Undo laptop-only.sh for one output, using the layout it saved.
#   restore-external.sh OUTPUT          re-enable it now
#   restore-external.sh --watch OUTPUT  re-enable it once it is unplugged and replugged
# laptop-only.sh's disabled=true rule outlives the cable, so Hyprland would
# otherwise ignore the display when it comes back.
set -uo pipefail
watch=0
if [[ "${1:-}" == "--watch" ]]; then watch=1; shift; fi
out="${1:?usage: restore-external.sh [--watch] OUTPUT}"
state="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/laptop-only-$out"
drm="${DRM_ROOT:-/sys/class/drm}" # overridable for testing

if ((watch)); then
    exec 9>"$state.lock"
    flock -w 3 9 || exit 0 # another watcher already covers this output

    # Compare connector status rather than trusting hotplug events: NVIDIA emits
    # those on every enable/disable, even when the cable has not moved.
    unplugged=0
    while :; do
        [[ -f "$state" ]] || exit 0 # restored by hand, or the session ended
        status=""
        read -r status 2>/dev/null < <(cat "$drm"/card*-"$out"/status 2>/dev/null)
        if [[ "$status" == "disconnected" ]]; then
            unplugged=1
        elif [[ "$status" == "connected" ]] && ((unplugged)); then
            break
        fi
        sleep 1
    done
    sleep 1 # let the link settle and Hyprland read the EDID
fi

[[ -f "$state" ]] || exit 0
layout=$(<"$state")
result=$(hyprctl eval "hl.monitor{output=\"$out\", $layout, disabled=false}")
if [[ "$result" != "ok" ]]; then
    notify-send "Display" "Could not re-enable $out: $result"
    exit 1
fi
rm -f "$state"
notify-send "Display" "$out re-enabled"
