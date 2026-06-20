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

output_name="$(swaymsg -t get_outputs | jq -r '.[] | select(.focused == true) | .name' | head -n1)"
if [[ -z "$output_name" || "$output_name" == "null" ]]; then
  exit 0
fi

toplevel_id="$($windows_bin -o "$output_name")"
if [[ -z "$toplevel_id" ]]; then
  exit 0
fi

container_id="$(swaymsg -t get_tree | jq -r ".. | objects | select(.foreign_toplevel_identifier? == \"$toplevel_id\") | .id" | head -n1)"
if [[ -z "$container_id" || "$container_id" == "null" ]]; then
  exit 0
fi

swaymsg "[con_id=$container_id] focus" >/dev/null
