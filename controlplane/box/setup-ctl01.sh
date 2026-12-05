#!/usr/bin/env bash
# setup-ctl01.sh — Steuer-Box im Container einrichten (läuft als root IN ctl01).
#
#   bash setup-ctl01.sh --pubkey-file <datei>            # prüfen
#   bash setup-ctl01.sh --pubkey-file <datei> --apply    # anwenden
#
# <datei> enthält die öffentlichen Keys der Geräte (Win11, Android, später Omarchy),
# je eine Zeile "ssh-ed25519 AAAA… jonas@<gerät>-<datum>". Keine privaten Keys!
#
# Tut: Basispakete · Benutzer jonas (sudo) · authorized_keys · sshd key-only ·
#      bootstrap-unix.sh --role box als jonas · Start-Boxen anlegen.
# Tut NICHT: Mesh-Client installieren/anmelden, Claude Code anmelden (Schritte stehen am Ende).

set -euo pipefail

USER_NAME=jonas; PUBKEYS=""; APPLY=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --pubkey-file) PUBKEYS="$2"; shift 2 ;;
    --user) USER_NAME="$2"; shift 2 ;;
    --apply) APPLY=1; shift ;;
    -h|--help) sed -n '2,13p' "$0"; exit 0 ;;
    *) echo "unbekannte Option: $1" >&2; exit 2 ;;
  esac
done

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CP_ROOT="$(cd "$HERE/.." && pwd)"
[[ $EUID -eq 0 ]] || { echo "als root ausführen" >&2; exit 1; }
[[ -f /etc/debian_version ]] || { echo "nur Debian" >&2; exit 1; }
[[ -n "$PUBKEYS" && -f "$PUBKEYS" ]] || { echo "--pubkey-file <datei> fehlt" >&2; exit 2; }
if grep -q "PRIVATE KEY" "$PUBKEYS"; then echo "STOP: Datei enthält einen privaten Key" >&2; exit 1; fi

run() { if [[ $APPLY -eq 1 ]]; then echo "  [tue]   $*"; eval "$*"; else echo "  [plan]  $*"; fi; }

echo "== 1. Pakete"
run "apt-get update"
run "DEBIAN_FRONTEND=noninteractive apt-get install -y sudo git openssh-server tmux mosh curl ca-certificates"

echo "== 2. Benutzer $USER_NAME"
if id "$USER_NAME" >/dev/null 2>&1; then echo "  [ok]    existiert"
else run "adduser --disabled-password --gecos '' $USER_NAME && usermod -aG sudo $USER_NAME"; fi
echo "  Hinweis: sudo-Passwort danach selbst setzen: passwd $USER_NAME (nicht im Chat/Log)"

echo "== 3. authorized_keys ($(grep -c '^ssh-' "$PUBKEYS") Keys)"
H="/home/$USER_NAME"
run "install -d -m 700 -o $USER_NAME -g $USER_NAME $H/.ssh"
run "install -m 600 -o $USER_NAME -g $USER_NAME '$PUBKEYS' $H/.ssh/authorized_keys"

echo "== 4. sshd: nur Key, kein root-Login"
DROPIN=/etc/ssh/sshd_config.d/90-ctl01.conf
run "printf '%s\n' 'PermitRootLogin no' 'PasswordAuthentication no' 'KbdInteractiveAuthentication no' 'X11Forwarding no' 'AllowUsers $USER_NAME' > $DROPIN"
run "sshd -t && systemctl restart ssh"

echo "== 5. Control-Plane-Dateien + Rolle box"
if [[ "$CP_ROOT" == "$H/controlplane" ]]; then
  echo "  [ok]    Quelle ist bereits $H/controlplane – kein Kopieren"
else
  [[ -e $H/controlplane ]] && run "mv $H/controlplane $H/controlplane.bak-$(date +%Y%m%d-%H%M%S)"
  run "cp -a '$CP_ROOT' $H/controlplane && chown -R $USER_NAME:$USER_NAME $H/controlplane"
fi
run "sudo -u $USER_NAME -H bash $H/controlplane/bin/bootstrap-unix.sh --role box --device ctl01 --apply --no-key"
echo "  Hinweis: Key-Erzeugung für ctl01 (für ssh zu Proxmox-Hosts) danach interaktiv als $USER_NAME:"
echo "           bash ~/controlplane/bin/bootstrap-unix.sh --role box --device ctl01 --apply"

echo "== 6. Start-Boxen (E3: infra, vedemo, cash)"
for b in infra vedemo cash; do
  run "sudo -u $USER_NAME -H mkdir -p $H/work/$b"
  run "sudo -u $USER_NAME -H $H/.local/bin/ctl new $b $H/work/$b 2>/dev/null || true"
done
echo "  Repos klonst du anschließend selbst in ~/work/<box>/ (Zugang über eigenen Deploy-Key/gh-Login)."

cat <<'EOF'

== Manuelle Schritte (je eine Variable, danach prüfen)
 a) Mesh in ctl01:   Tailscale-Install laut offizieller Doku, "tailscale up" OHNE --ssh
                     Prüfen: tailscale status ; tailscale debug prefs | grep RunSSH  → false
 b) Claude Code:     als jonas offiziellen Installer laut Doku ausführen, dann "claude" → /login im Browser
 c) Android-Weg A:   in einer Box "claude remote-control" starten → in der Claude-App verbinden
 d) Nachweis:        vom Win11-Client: ssh ctl01 '~/.local/bin/ctl ls'
EOF
[[ $APPLY -eq 0 ]] && echo "Nur Plan angezeigt. Zum Anwenden: --apply"
exit 0
