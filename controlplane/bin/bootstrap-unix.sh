#!/usr/bin/env bash
# bootstrap-unix.sh — Control-Plane-Setup für Linux/Android
#   Plattformen: Debian/Ubuntu (apt) · Arch/Omarchy (pacman) · Termux (pkg)
#   Rollen:      client  = Fenster (Omarchy, Termux): ctl-Wrapper ruft ctl01 per ssh auf
#                box     = Steuer-Box ctl01: echtes ctl + tmux-Sessions
#
# Standard ist NUR PRÜFEN (read-only). Erst mit --apply wird etwas verändert.
#
#   bash bootstrap-unix.sh --role client            # prüfen
#   bash bootstrap-unix.sh --role client --apply    # anwenden
#   bash bootstrap-unix.sh --role box --apply --device ctl01
#   --no-key   Key-Erzeugung überspringen (nicht-interaktive Läufe)

set -euo pipefail

ROLE=""; APPLY=0; NOKEY=0; DEVICE="$(hostname 2>/dev/null || echo unknown)"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --role)   ROLE="${2:-}"; shift 2 ;;
    --apply)  APPLY=1; shift ;;
    --no-key) NOKEY=1; shift ;;
    --device) DEVICE="${2:-}"; shift 2 ;;
    -h|--help) sed -n '2,14p' "$0"; exit 0 ;;
    *) echo "unbekannte Option: $1" >&2; exit 2 ;;
  esac
done
[[ "$ROLE" == client || "$ROLE" == box ]] || { echo "--role client|box angeben" >&2; exit 2; }

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CP_ROOT="$(cd "$HERE/.." && pwd)"
SSH_DIR="$HOME/.ssh"
KEY="$SSH_DIR/id_ed25519_jj"
CONF_SRC="$CP_ROOT/ssh/jj-controlplane.conf"
CONF_DST="$SSH_DIR/config.d/jj-controlplane.conf"
BIN_DST="$HOME/.local/bin"
STAMP="$(date +%Y%m%d-%H%M%S)"

ok()   { printf '  [ok]    %s\n' "$*"; }
miss() { printf '  [fehlt] %s\n' "$*"; }
act()  { printf '  [tue]   %s\n' "$*"; }

# --- Plattform ---------------------------------------------------------------
if [[ -n "${TERMUX_VERSION:-}" || -d /data/data/com.termux ]]; then
  PLAT=termux; SUDO=""; INSTALL=(pkg install -y)
elif command -v pacman >/dev/null; then
  PLAT=arch;   SUDO="sudo"; INSTALL=(pacman -S --needed --noconfirm)
elif command -v apt-get >/dev/null; then
  PLAT=debian; SUDO="sudo"; INSTALL=(apt-get install -y)
else
  echo "Plattform nicht erkannt" >&2; exit 1
fi
[[ $EUID -eq 0 ]] && SUDO=""
echo "== Plattform: $PLAT · Rolle: $ROLE · Gerät: $DEVICE · Modus: $([[ $APPLY -eq 1 ]] && echo ANWENDEN || echo PRÜFEN)"

# Paketnamen je Plattform (Befehl:Paket)
case "$PLAT" in
  termux) PKGS=(git:git ssh:openssh tmux:tmux mosh:mosh curl:curl) ;;
  arch)   PKGS=(git:git ssh:openssh tmux:tmux mosh:mosh curl:curl) ;;
  debian) PKGS=(git:git ssh:openssh-client tmux:tmux mosh:mosh curl:curl) ;;
esac

# --- 1. Pakete ---------------------------------------------------------------
echo "== 1. Pakete"
MISSING=()
for p in "${PKGS[@]}"; do
  cmd="${p%%:*}"; pkg="${p#*:}"
  if command -v "$cmd" >/dev/null; then ok "$cmd"; else miss "$cmd (Paket $pkg)"; MISSING+=("$pkg"); fi
done
if [[ "$ROLE" == box && "$PLAT" == debian ]]; then
  if [[ -x /usr/sbin/sshd ]]; then ok "sshd"; else miss "sshd (Paket openssh-server)"; MISSING+=(openssh-server); fi
fi
if [[ $APPLY -eq 1 && ${#MISSING[@]} -gt 0 ]]; then
  act "installiere: ${MISSING[*]}"
  [[ "$PLAT" == debian ]] && $SUDO apt-get update
  $SUDO "${INSTALL[@]}" "${MISSING[@]}"
fi

# --- 2. SSH-Key pro Gerät ------------------------------------------------------
echo "== 2. SSH-Key ($KEY)"
if [[ -f "$KEY" ]]; then
  ok "vorhanden: $(ssh-keygen -lf "$KEY.pub" 2>/dev/null || echo '?')"
elif [[ $NOKEY -eq 1 ]]; then
  miss "Key fehlt (--no-key: übersprungen, später interaktiv erzeugen)"
elif [[ $APPLY -eq 1 ]]; then
  mkdir -p "$SSH_DIR"; chmod 700 "$SSH_DIR"
  act "erzeuge Key (Passphrase wird abgefragt – bitte setzen)"
  ssh-keygen -t ed25519 -f "$KEY" -C "jonas@$DEVICE-$(date +%Y%m%d)"
else
  miss "Key fehlt"
fi

# --- 3. SSH-Config-Include ---------------------------------------------------
echo "== 3. SSH-Config"
if [[ -f "$CONF_DST" ]] && cmp -s "$CONF_SRC" "$CONF_DST"; then
  ok "$CONF_DST aktuell"
elif [[ $APPLY -eq 1 ]]; then
  mkdir -p "$SSH_DIR/config.d"
  [[ -f "$CONF_DST" ]] && cp "$CONF_DST" "$CONF_DST.bak-$STAMP" && act "Backup $CONF_DST.bak-$STAMP"
  cp "$CONF_SRC" "$CONF_DST"; chmod 600 "$CONF_DST"; act "kopiert → $CONF_DST"
else
  miss "$CONF_DST fehlt oder veraltet"
fi
if [[ -f "$SSH_DIR/config" ]] && grep -qE '^[[:space:]]*Include[[:space:]]+config\.d/\*\.conf' "$SSH_DIR/config"; then
  ok "Include in ~/.ssh/config vorhanden"
elif [[ $APPLY -eq 1 ]]; then
  touch "$SSH_DIR/config"; cp "$SSH_DIR/config" "$SSH_DIR/config.bak-$STAMP"
  { echo "Include config.d/*.conf"; echo; cat "$SSH_DIR/config.bak-$STAMP"; } > "$SSH_DIR/config"
  chmod 600 "$SSH_DIR/config"; act "Include oben eingetragen (Backup config.bak-$STAMP)"
else
  miss "Include-Zeile fehlt in ~/.ssh/config"
fi

# --- 4. ctl ------------------------------------------------------------------
echo "== 4. ctl"
mkdir_bin() { mkdir -p "$BIN_DST"; }
if [[ "$ROLE" == box ]]; then
  if [[ -x "$BIN_DST/ctl" ]] && cmp -s "$CP_ROOT/bin/ctl" "$BIN_DST/ctl"; then ok "ctl installiert"
  elif [[ $APPLY -eq 1 ]]; then mkdir_bin; install -m 755 "$CP_ROOT/bin/ctl" "$BIN_DST/ctl"; act "ctl → $BIN_DST/ctl"
  else miss "ctl nicht installiert"; fi
else
  WRAP='#!/usr/bin/env sh
# ctl-Wrapper (Client): führt ctl auf der Steuer-Box aus
exec ssh -t ctl01 "~/.local/bin/ctl $*"'
  if [[ -x "$BIN_DST/ctl" ]] && [[ "$(cat "$BIN_DST/ctl")" == "$WRAP" ]]; then ok "ctl-Wrapper installiert"
  elif [[ $APPLY -eq 1 ]]; then mkdir_bin; printf '%s\n' "$WRAP" > "$BIN_DST/ctl"; chmod 755 "$BIN_DST/ctl"; act "ctl-Wrapper → $BIN_DST/ctl"
  else miss "ctl-Wrapper nicht installiert"; fi
fi
case ":$PATH:" in *":$BIN_DST:"*) ok "$BIN_DST im PATH" ;; *) miss "$BIN_DST nicht im PATH → in ~/.bashrc/.zshrc: export PATH=\"\$HOME/.local/bin:\$PATH\"" ;; esac

# --- 5. Mesh (nur prüfen, nie ändern) ------------------------------------------
echo "== 5. Mesh"
if command -v tailscale >/dev/null; then
  tailscale status --peers=false 2>/dev/null | head -n 3 | sed 's/^/  /' || miss "tailscale nicht verbunden"
elif command -v netbird >/dev/null; then
  netbird status 2>/dev/null | head -n 5 | sed 's/^/  /' || true
else
  miss "kein Mesh-Client gefunden (Termux: Mesh läuft als Android-App – dann ok)"
fi

echo
if [[ -f "$KEY.pub" ]]; then
  echo "Öffentlicher Key dieses Geräts (auf Zielhosts in ~/.ssh/authorized_keys eintragen):"
  cat "$KEY.pub"
fi
[[ $APPLY -eq 0 ]] && echo "Nur geprüft. Zum Anwenden: --apply"
exit 0
