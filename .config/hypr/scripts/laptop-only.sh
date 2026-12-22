#!/usr/bin/env bash
# Force "laptop screen only": disable every external output Hyprland still thinks
# is connected (e.g. a stale HDMI after the NVIDIA driver misses an unplug), make
# sure eDP-1 is on, and move all workspaces to it.
# The external comes back when it is replugged (restore-external.sh --watch), or
# when this is run again while it is off, in case the unplug was never detected.
# Runtime-only: a config reload or relogin also re-enables externals.
set -uo pipefail
INTERNAL="eDP-1"
RESTORE="$(dirname "$(readlink -f "$0")")/restore-external.sh"
STATE="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/laptop-only"

monitors=$(hyprctl monitors all -j)
active=$(jq -r --arg i "$INTERNAL" '.[] | select(.name != $i and .name != "FALLBACK" and (.disabled | not)) | .name' <<<"$monitors")
if [[ -z "$active" ]]; then
    restored=0
    for out in $(jq -r --arg i "$INTERNAL" '.[] | select(.name != $i and .disabled) | .name' <<<"$monitors"); do
        [[ -f "$STATE-$out" ]] && "$RESTORE" "$out" && restored=1
    done
    ((restored)) && exit 0
fi

hyprctl eval "hl.monitor{output=\"$INTERNAL\", mode=\"1920x1080@144\", position=\"0x0\", scale=1, disabled=false}" >/dev/null
sleep 0.2

disabled=()
for out in $(hyprctl monitors -j | jq -r --arg i "$INTERNAL" '.[] | select(.name != $i and .name != "FALLBACK") | .name'); do
    # Remember the layout so it can be restored exactly.
    hyprctl monitors -j | jq -r --arg o "$out" '.[] | select(.name == $o) |
        "mode=\"\(.width)x\(.height)@\(.refreshRate)\", position=\"\(.x)x\(.y)\", scale=\(.scale), transform=\(.transform)"' >"$STATE-$out"
    hyprctl eval "hl.monitor{output=\"$out\", disabled=true}" >/dev/null
    setsid -f "$RESTORE" --watch "$out" </dev/null >/dev/null 2>&1
    disabled+=("$out")
done
sleep 0.2

for ws in $(hyprctl workspaces -j | jq -r '.[] | select(.id > 0) | .id'); do
    hyprctl dispatch "hl.dsp.workspace.move{workspace=$ws,monitor=\"$INTERNAL\"}" >/dev/null 2>&1
done
hyprctl dispatch "hl.dsp.focus{monitor=\"$INTERNAL\"}" >/dev/null 2>&1

if ((${#disabled[@]})); then
    notify-send "Display" "Laptop only — disabled ${disabled[*]}"
else
    notify-send "Display" "Laptop only — no external outputs were active"
fi
