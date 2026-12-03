#!/usr/bin/env bash
#
# Capture the live Omarchy desktop configuration into config-snapshot/.
# Run this whenever the appearance is in the state you want to keep.
#
#   ./snapshot.sh            capture into the repo
#   ./snapshot.sh --commit   capture and create a git commit
#
set -euo pipefail

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
snap_dir="$repo_dir/config-snapshot"
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"

say() { printf '%s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }

save_file() {
  local rel="$1"
  local src="$config_home/$rel"
  local dst="$snap_dir/$rel"

  if [[ -f "$src" ]]; then
    mkdir -p "$(dirname "$dst")"
    cp -a "$src" "$dst"
    say "  saved $rel"
  else
    warn "missing $src (kept the existing snapshot copy)"
  fi
}

save_dir() {
  local rel="$1"
  local src="$config_home/$rel"
  local dst="$snap_dir/$rel"

  if [[ -d "$src" ]]; then
    mkdir -p "$dst"
    if command -v rsync >/dev/null 2>&1; then
      rsync -a --delete \
        --exclude='.git/' \
        --exclude='*.bak' \
        --exclude='*.bak.*' \
        --exclude='*.backup' \
        --exclude='*.sample' \
        --exclude='*.swp' \
        "$src/" "$dst/"
    else
      cp -a "$src/." "$dst/"
    fi
    say "  saved $rel/"
  else
    warn "missing $src (kept the existing snapshot copy)"
  fi
}

say "Snapshotting $config_home into $snap_dir"

# Ghostty
save_file ghostty/config
save_file ghostty/appearance.conf
save_dir ghostty/shaders

# Hyprland
for file in autostart.lua bindings.lua hyprland.lua input.lua looknfeel.lua monitors.lua hyprglass.lua hyprlock.conf hyprsunset.conf xdph.conf; do
  save_file "hypr/$file"
done
save_dir hypr/hyprlock

# GTK glass and pointer settings
for file in gtk.css settings.ini; do
  save_file "gtk-3.0/$file"
  save_file "gtk-4.0/$file"
done

# Default terminal order
save_file xdg-terminals.list

# Omarchy shell, theme hooks, and cloned plugins
save_file omarchy/shell.json
save_dir omarchy/gtk
save_file omarchy/themed/shell.toml.tpl
save_file omarchy/hooks/theme-set
save_dir omarchy/hooks/theme-set.d
save_dir omarchy/plugins/zaman.lock
save_dir omarchy/plugins/zaman.monitor

# Remember which of this theme's wallpapers is active right now.
theme_slug="$(basename "$repo_dir")"
current_theme="$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null || true)"
background_link="$HOME/.local/state/omarchy/current/background"
if [[ "$current_theme" == "$theme_slug" && -L "$background_link" ]]; then
  background_name="$(basename "$(readlink -f "$background_link")")"
  if [[ -f "$repo_dir/backgrounds/$background_name" ]]; then
    printf '%s\n' "$background_name" > "$snap_dir/omarchy/current-background.txt"
    say "  saved background $background_name"
  else
    warn "current background '$background_name' is not in backgrounds/ (kept the existing snapshot value)"
  fi
fi

# Regenerate the local Battery+ patch from its git baseline.
plugin_dir="$config_home/omarchy/plugins/io.github.amikeal.battery-plus"
patch_dir="$snap_dir/patches"
patch_file="$patch_dir/io.github.amikeal.battery-plus-charging-state.patch"
base_file="$patch_dir/io.github.amikeal.battery-plus-base.txt"
if [[ -d "$plugin_dir/.git" ]]; then
  mkdir -p "$patch_dir"
  git -C "$plugin_dir" rev-parse --short HEAD > "$base_file"
  git -C "$plugin_dir" diff --no-ext-diff > "$patch_file"
  if [[ -s "$patch_file" ]]; then
    say "  saved patches/$(basename "$patch_file") (base $(cat "$base_file"))"
  else
    warn "Battery+ has no local changes; wrote an empty patch"
  fi
else
  warn "Battery+ is not installed; kept the existing patch"
fi

if [[ "${1:-}" == "--commit" ]]; then
  git -C "$repo_dir" add -A
  git -C "$repo_dir" commit -m "Snapshot current desktop configuration"
  say "Committed snapshot."
fi

say "Done."
