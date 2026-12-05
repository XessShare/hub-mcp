#!/data/data/com.termux/files/usr/bin/bash
# termux-bootstrap.sh — Android-Client (Termux, F-Droid-Version) für die Control Plane.
#   bash termux-bootstrap.sh           # prüfen
#   bash termux-bootstrap.sh --apply   # anwenden
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ -z "${TERMUX_VERSION:-}" && ! -d /data/data/com.termux ]]; then
  echo "Nur in Termux ausführen." >&2; exit 1
fi
if [[ "${1:-}" == "--apply" ]]; then
  pkg update -y
fi

# PATH für ~/.local/bin dauerhaft setzen (nur mit --apply)
RC="$HOME/.bashrc"
LINE='export PATH="$HOME/.local/bin:$PATH"'
if ! grep -qxF "$LINE" "$RC" 2>/dev/null; then
  if [[ "${1:-}" == "--apply" ]]; then echo "$LINE" >> "$RC"; echo "  [tue]   PATH-Zeile in ~/.bashrc"; export PATH="$HOME/.local/bin:$PATH"
  else echo "  [fehlt] PATH-Zeile in ~/.bashrc"; fi
fi

exec bash "$HERE/../bin/bootstrap-unix.sh" --role client --device "android-$(getprop ro.product.model 2>/dev/null | tr ' ' '-' || echo phone)" "$@"
