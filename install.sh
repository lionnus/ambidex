#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

bin=~/.local/bin
apps=~/.local/share/applications
uuid=ambidex@lionnus.github.io
ext=~/.local/share/gnome-shell/extensions/$uuid

if [[ ${1:-} == --uninstall ]]; then
  rm -rf "$bin/ambidex" "$apps/ambidex.desktop" "$ext" ~/.config/autostart/ambidex-daily.desktop
  echo "Removed ambidex."
  exit
fi
[[ -z ${1:-} ]] || { echo "Usage: $0 [--uninstall]" >&2; exit 2; }

install -Dm755 ambidex "$bin/ambidex"
mkdir -p "$apps"
sed "s|^Exec=ambidex|Exec=$bin/ambidex|" ambidex.desktop > "$apps/ambidex.desktop"
echo "Installed $bin/ambidex and the Switch Mouse Hand app."

if command -v gnome-shell >/dev/null; then
  src=gnome-extension
  (( $(gnome-shell --version | grep -o '[0-9]*' | head -n1) >= 45 )) || src=gnome-extension-legacy
  mkdir -p "$ext"
  cp "$src"/* "$ext"/
  enabled=$(gsettings get org.gnome.shell enabled-extensions)
  if [[ $enabled != *"'$uuid'"* ]]; then
    if [[ $enabled == *'[]' ]]; then enabled="['$uuid']"; else enabled="${enabled%]}, '$uuid']"; fi
    gsettings set org.gnome.shell enabled-extensions "$enabled"
  fi
  echo "Installed the GNOME top-bar button. It appears after you log out and back in."
fi
