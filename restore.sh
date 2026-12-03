#!/usr/bin/env bash
#
# Switch back to this theme and restore the saved desktop configuration.
#
#   ./restore.sh                  apply the theme and the snapshot
#   ./restore.sh --yes            skip the confirmation prompt
#   ./restore.sh --dry-run        show what would happen
#   ./restore.sh --skip-theme     only restore the config files
#   ./restore.sh --no-restart     do not reload Hyprland or the shell
#   ./restore.sh --restart-terminal
#                                also restart terminals after restoring
#
# Existing files are backed up under
# ~/.config/omarchy/backups/theme-restore-<timestamp>/ before being replaced.
#
set -euo pipefail

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
snap_dir="$repo_dir/config-snapshot"
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
theme_slug="$(basename "$repo_dir")"
stamp="$(date +%Y%m%d-%H%M%S)"
backup_dir="$config_home/omarchy/backups/theme-restore-$stamp"

assume_yes=false
dry_run=false
skip_theme=false
do_restart=true
restart_terminal=false

for arg in "$@"; do
  case "$arg" in
    --yes|-y) assume_yes=true ;;
    --dry-run|-n) dry_run=true ;;
    --skip-theme) skip_theme=true ;;
    --no-restart) do_restart=false ;;
    --restart-terminal) restart_terminal=true ;;
    --help|-h)
      sed -n '2,18p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      printf 'Unknown option: %s\n' "$arg" >&2
      exit 2
      ;;
  esac
done

say() { printf '%s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }

if [[ ! -d "$snap_dir" ]]; then
  printf 'No snapshot found at %s\n' "$snap_dir" >&2
  exit 1
fi

if [[ "$dry_run" == false && "$assume_yes" == false ]]; then
  say "This will:"
  say "  - back up current files to $backup_dir"
  say "  - restore $snap_dir into $config_home"
  [[ "$skip_theme" == false ]] && say "  - apply the '$theme_slug' theme and its wallpaper"
  [[ "$do_restart" == true ]] && say "  - reload Hyprland and restart the Omarchy shell"
  printf '\nContinue? [y/N] '
  read -r reply
  [[ "$reply" =~ ^[Yy]$ ]] || { say "Aborted."; exit 1; }
fi

run() {
  if [[ "$dry_run" == true ]]; then
    printf '  would run: %s\n' "$*"
  else
    "$@"
  fi
}

backup_file() {
  local rel="$1" src="$config_home/$rel"
  [[ -e "$src" ]] || return 0
  if [[ "$dry_run" == true ]]; then
    printf '  would back up %s\n' "$rel"
  else
    mkdir -p "$backup_dir/$(dirname "$rel")"
    cp -a "$src" "$backup_dir/$rel"
  fi
}

backup_dir_tree() {
  local rel="$1" src="$config_home/$rel"
  [[ -d "$src" ]] || return 0
  if [[ "$dry_run" == true ]]; then
    printf '  would back up %s/\n' "$rel"
  else
    mkdir -p "$backup_dir/$(dirname "$rel")"
    cp -a "$src" "$backup_dir/$rel"
  fi
}

restore_file() {
  local rel="$1"
  local src="$snap_dir/$rel"
  local dst="$config_home/$rel"

  [[ -f "$src" ]] || return 0
  backup_file "$rel"
  if [[ "$dry_run" == true ]]; then
    printf '  would restore %s\n' "$rel"
  else
    mkdir -p "$(dirname "$dst")"
    cp -a "$src" "$dst"
    printf '  restored %s\n' "$rel"
  fi
}

restore_tree() {
  local rel="$1"
  local src="$snap_dir/$rel"
  local dst="$config_home/$rel"

  [[ -d "$src" ]] || return 0
  backup_dir_tree "$rel"
  if [[ "$dry_run" == true ]]; then
    printf '  would restore %s/\n' "$rel"
  else
    mkdir -p "$dst"
    if command -v rsync >/dev/null 2>&1; then
      rsync -a "$src/" "$dst/"
    else
      cp -a "$src/." "$dst/"
    fi
    printf '  restored %s/\n' "$rel"
  fi
}

say "Restoring snapshot from $snap_dir"

files=(
  ghostty/config
  ghostty/appearance.conf
  hypr/autostart.lua
  hypr/bindings.lua
  hypr/hyprland.lua
  hypr/input.lua
  hypr/looknfeel.lua
  hypr/monitors.lua
  hypr/hyprglass.lua
  hypr/hyprlock.conf
  hypr/hyprsunset.conf
  hypr/xdph.conf
  gtk-3.0/gtk.css
  gtk-3.0/settings.ini
  gtk-4.0/gtk.css
  gtk-4.0/settings.ini
  xdg-terminals.list
  omarchy/shell.json
  omarchy/themed/shell.toml.tpl
  omarchy/hooks/theme-set
)

trees=(
  ghostty/shaders
  hypr/hyprlock
  omarchy/gtk
  omarchy/hooks/theme-set.d
  omarchy/plugins/zaman.lock
  omarchy/plugins/zaman.monitor
)

for rel in "${files[@]}"; do
  restore_file "$rel"
done

for rel in "${trees[@]}"; do
  restore_tree "$rel"
done

# Make copied hooks runnable.
if [[ "$dry_run" == false ]]; then
  chmod +x "$config_home/omarchy/hooks/theme-set" 2>/dev/null || true
  if [[ -d "$config_home/omarchy/hooks/theme-set.d" ]]; then
    find "$config_home/omarchy/hooks/theme-set.d" -maxdepth 1 -type f -exec chmod +x {} +
  fi
fi

# Re-apply the local Battery+ patch when the plugin is installed.
plugin_dir="$config_home/omarchy/plugins/io.github.amikeal.battery-plus"
patch_file="$snap_dir/patches/io.github.amikeal.battery-plus-charging-state.patch"
base_file="$snap_dir/patches/io.github.amikeal.battery-plus-base.txt"
if [[ -d "$plugin_dir/.git" && -s "$patch_file" ]]; then
  base_rev="$(cat "$base_file" 2>/dev/null || true)"
  head_rev="$(git -C "$plugin_dir" rev-parse --short HEAD)"
  if [[ -n "$base_rev" && "$base_rev" != "$head_rev" ]]; then
    warn "Battery+ is at $head_rev but the patch was generated for $base_rev"
  fi
  if [[ "$dry_run" == true ]]; then
    printf '  would apply Battery+ patch if needed\n'
  elif git -C "$plugin_dir" apply --reverse --check "$patch_file" >/dev/null 2>&1; then
    say "  Battery+ patch is already applied"
  elif git -C "$plugin_dir" apply --check "$patch_file" >/dev/null 2>&1; then
    git -C "$plugin_dir" apply "$patch_file"
    say "  applied Battery+ patch"
  else
    warn "Battery+ patch does not apply cleanly; left the plugin untouched"
  fi
fi

# Apply the theme itself (palette, shell.toml, generated app configs).
if [[ "$skip_theme" == false ]] && command -v omarchy >/dev/null 2>&1; then
  say "Applying theme '$theme_slug'"
  run omarchy theme set "$theme_slug"

  background_file="$snap_dir/omarchy/current-background.txt"
  if [[ -f "$background_file" ]]; then
    background_name="$(head -n1 "$background_file")"
    background_path="$repo_dir/backgrounds/$background_name"
    if [[ -f "$background_path" ]]; then
      run omarchy theme bg set "$background_path"
    else
      warn "saved background '$background_name' is missing from backgrounds/"
    fi
  fi

  run omarchy default terminal ghostty
fi

if [[ "$do_restart" == true ]]; then
  if command -v hyprctl >/dev/null 2>&1; then
    run hyprctl reload
    if [[ "$dry_run" == false ]]; then
      hyprctl configerrors
    fi
  fi
  if command -v omarchy >/dev/null 2>&1; then
    run omarchy restart shell
  fi
fi

if [[ "$restart_terminal" == true ]]; then
  warn "Restarting terminals; any session running in them will be reloaded."
  run omarchy restart terminal
fi

say "Done."
if [[ "$dry_run" == false && -d "$backup_dir" ]]; then
  say "Previous files were backed up to $backup_dir"
fi
