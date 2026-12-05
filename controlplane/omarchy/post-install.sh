#!/usr/bin/env bash
# post-install.sh — Omarchy (Arch + Hyprland) auf JNS als Control-Plane-Client.
#   bash post-install.sh           # prüfen
#   bash post-install.sh --apply   # anwenden
# Ruft bootstrap-unix.sh --role client auf und ergänzt ein Hyprland-Tastenkürzel:
#   SUPER+SHIFT+C → Terminal mit "ctl a infra" auf ctl01
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APPLY=0; [[ "${1:-}" == "--apply" ]] && APPLY=1

command -v pacman >/dev/null || { echo "Nur auf Arch/Omarchy." >&2; exit 1; }

bash "$HERE/../bin/bootstrap-unix.sh" --role client --device jns-omarchy "$@"

echo "== 6. Hyprland-Tastenkürzel"
BIND_FILE="$HOME/.config/hypr/bindings.conf"   # [prüfen] Pfad je nach Omarchy-Version
MARK="# jj-controlplane"
# [prüfen] $terminal ist in Omarchy-Bindings definiert; sonst Terminal direkt eintragen (z. B. alacritty)
SNIPPET="$MARK
bindd = SUPER SHIFT, C, Control Plane (ctl01), exec, \$terminal -e $HOME/.local/bin/ctl a infra"

if [[ ! -f "$BIND_FILE" ]]; then
  echo "  [fehlt] $BIND_FILE nicht gefunden – Snippet von Hand eintragen:"; echo "$SNIPPET" | sed 's/^/          /'
elif grep -qF "$MARK" "$BIND_FILE"; then
  echo "  [ok]    Tastenkürzel vorhanden"
elif [[ $APPLY -eq 1 ]]; then
  cp "$BIND_FILE" "$BIND_FILE.bak-$(date +%Y%m%d-%H%M%S)"
  printf '\n%s\n' "$SNIPPET" >> "$BIND_FILE"
  echo "  [tue]   Tastenkürzel ergänzt (Backup angelegt). Neu laden: hyprctl reload"
else
  echo "  [fehlt] Tastenkürzel nicht eingetragen"
fi
