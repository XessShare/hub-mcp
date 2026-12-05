#!/usr/bin/env bash
# create-ctl01.sh — Steuer-Box ctl01 als unprivilegierten LXC auf pveserver01 anlegen.
# Läuft als root AUF pveserver01 (Proxmox nur per CLI, Steckbrief Regel 4).
#
# Standard ist DRY-RUN: zeigt Prüfungen und den pct-Befehl, ändert nichts.
#
#   bash create-ctl01.sh --storage <rootfs-storage>             # prüfen + Befehl anzeigen
#   bash create-ctl01.sh --storage <rootfs-storage> --apply     # anlegen (nicht starten)
#
# Optionen: --vmid 302  --storage <name>  --tmpl-storage local  --bridge vmbr0
#           --cores 2  --memory 4096  --disk 16
# Netz: DHCP. Reservierung in der FritzBox danach eintragen (IP nur ins Netzwerk-Inventar).

set -euo pipefail

VMID=302; STORAGE=""; TMPL_STORAGE=local; BRIDGE=vmbr0
CORES=2; MEMORY=4096; DISK=16; APPLY=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --vmid) VMID="$2"; shift 2 ;;
    --storage) STORAGE="$2"; shift 2 ;;
    --tmpl-storage) TMPL_STORAGE="$2"; shift 2 ;;
    --bridge) BRIDGE="$2"; shift 2 ;;
    --cores) CORES="$2"; shift 2 ;;
    --memory) MEMORY="$2"; shift 2 ;;
    --disk) DISK="$2"; shift 2 ;;
    --apply) APPLY=1; shift ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    *) echo "unbekannte Option: $1" >&2; exit 2 ;;
  esac
done

fail=0
chk() { if eval "$2" >/dev/null 2>&1; then echo "  [ok]    $1"; else echo "  [STOP]  $1"; fail=1; fi; }

echo "== Prüfungen (read-only)"
chk "läuft auf einem Proxmox-Host (pct vorhanden)"   "command -v pct"
chk "Host heißt pveserver01"                         "[[ \$(hostname -s) == pveserver01 ]]"
chk "VMID $VMID ist frei"                            "! pct status $VMID && ! qm status $VMID"
chk "Hostname ctl01 nicht schon vergeben"            "! grep -rqs '^hostname: ctl01$' /etc/pve/lxc/"
chk "--storage angegeben"                            "[[ -n '$STORAGE' ]]"
[[ -n "$STORAGE" ]] && chk "Storage '$STORAGE' aktiv"  "pvesm status --storage '$STORAGE' | grep -q active"
chk "Bridge $BRIDGE vorhanden"                       "ip link show $BRIDGE"

echo "== Debian-13-Template"
TMPL=$(pveam list "$TMPL_STORAGE" 2>/dev/null | awk '{print $1}' | grep -E 'debian-13-standard_.*_amd64\.tar\.zst$' | sort -V | tail -n1 || true)
if [[ -n "$TMPL" ]]; then
  echo "  [ok]    $TMPL"
else
  echo "  [fehlt] kein Debian-13-Template auf '$TMPL_STORAGE'. Laden mit:"
  echo "          pveam update && pveam available --section system | grep debian-13"
  echo "          pveam download $TMPL_STORAGE <debian-13-standard_...tar.zst>"
  fail=1
fi

echo "== Speicher (Info)"
pvesm status 2>/dev/null | sed 's/^/  /' || true

CMD=(pct create "$VMID" "${TMPL:-<TEMPLATE>}"
  --hostname ctl01
  --unprivileged 1
  --features nesting=1
  --cores "$CORES" --memory "$MEMORY" --swap 1024
  --rootfs "${STORAGE:-<STORAGE>}:${DISK}"
  --net0 "name=eth0,bridge=${BRIDGE},ip=dhcp,firewall=1"
  --dev0 /dev/net/tun
  --onboot 1
  --description "Steuer-Box Control Plane (ctl01) – angelegt $(date +%F) per create-ctl01.sh")

echo "== Befehl"
echo "  ${CMD[*]}"

if [[ $APPLY -eq 0 ]]; then
  echo "DRY-RUN. Nichts geändert. Zum Anlegen: --apply"
  exit 0
fi
if [[ $fail -ne 0 ]]; then
  echo "Abbruch: mindestens eine Prüfung ist STOP/fehlt." >&2
  exit 1
fi

"${CMD[@]}"
echo "== Angelegt. Nachweis:"
pct config "$VMID"
cat <<EOF

Nächste Schritte (je eine Variable):
  1. pct start $VMID && pct status $VMID
  2. pct push $VMID <repo>/controlplane /root/controlplane  (oder: git clone im Container)
     – einfacher: Ordner per scp nach pveserver01, dann:
       tar -C <repo> -cf - controlplane | pct exec $VMID -- tar -C /root -xf -
  3. pct exec $VMID -- bash /root/controlplane/box/setup-ctl01.sh --pubkey-file /root/controlplane/keys.pub
  4. CT $VMID in den PBS-Backup-Job (Gate CP-4)
EOF
