#!/usr/bin/env bash

set -euo pipefail

if ! command -v swaymsg >/dev/null 2>&1; then
  echo "swaymsg is required" >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "jq is required" >&2
  exit 1
fi

windows_bin="$HOME/.local/bin/windows"
if [[ ! -x "$windows_bin" ]]; then
  windows_bin="$(command -v windows || true)"
fi

if [[ -z "$windows_bin" || ! -x "$windows_bin" ]]; then
  echo "windows is required" >&2
  exit 1
fi

focus_container_id() {
  local container_id="$1"
  if [[ -z "$container_id" || "$container_id" == "null" ]]; then
    return 0
  fi

  swaymsg "[con_id=$container_id] focus" >/dev/null
}

fallback_focus_with_rofi() {
  if ! command -v rofi >/dev/null 2>&1; then
    return 0
  fi

  local choice
  choice="$(swaymsg -t get_tree | jq -r '
    .. | objects |
    select(.type? == "con" and .id? != null and (.name? // "") != "") |
    "\(.id)\t\(.app_id // .window_properties.class // "app") | \(.name)"
  ' | rofi -dmenu -i -p "windows" -format s || true)"

  if [[ -z "$choice" ]]; then
    return 0
  fi

  focus_container_id "${choice%%$'\t'*}"
}

output_name="$(swaymsg -t get_outputs | jq -r '.[] | select(.focused == true) | .name' | head -n1)"
if [[ -z "$output_name" || "$output_name" == "null" ]]; then
  exit 0
fi

if toplevel_id="$("$windows_bin" -o "$output_name" 2>/dev/null)"; then
  :
else
  toplevel_id=""
fi

if [[ -z "$toplevel_id" ]]; then
  fallback_focus_with_rofi
  exit 0
fi

container_id="$(swaymsg -t get_tree | jq -r ".. | objects | select(.foreign_toplevel_identifier? == \"$toplevel_id\") | .id" | head -n1)"
focus_container_id "$container_id"
