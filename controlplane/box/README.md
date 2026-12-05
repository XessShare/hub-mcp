# Steuer-Box ctl01 (Gates CP-2 und CP-4)

Vorschlag: unprivilegierter LXC **302 `ctl01`** auf **pveserver01**, Debian 13, 2 Kerne, 4 GB RAM, 16 GB Platte.
Grund: Neue Dienste starten zuerst auf pveserver01 (Entscheidung 30.11.), und PBS (tank8) läuft dort.

## CP-2 · Anlegen (auf pveserver01, als root, per CLI)

```bash
# 0. Dateien auf pveserver01 bringen (vom Win11-Client):
#    scp -r controlplane pveserver01:/root/
# 1. Prüfen + Befehl ansehen (ändert nichts)
bash /root/controlplane/box/create-ctl01.sh --storage <rootfs-storage>
# 2. Anlegen
bash /root/controlplane/box/create-ctl01.sh --storage <rootfs-storage> --apply
pct start 302 && pct status 302
# 3. Dateien in den Container
tar -C /root -cf - controlplane | pct exec 302 -- tar -C /root -xf -
# 4. Öffentliche Keys der Geräte sammeln (nur *.pub!) → /root/controlplane/keys.pub
pct push 302 /root/controlplane/keys.pub /root/controlplane/keys.pub
# 5. Einrichten: erst Plan, dann anwenden
pct exec 302 -- bash /root/controlplane/box/setup-ctl01.sh --pubkey-file /root/controlplane/keys.pub
pct exec 302 -- bash /root/controlplane/box/setup-ctl01.sh --pubkey-file /root/controlplane/keys.pub --apply
```

`--dev0 /dev/net/tun` gibt dem Container das TUN-Gerät für den Mesh-Client (Tailscale/NetBird) ohne privilegierten Modus.

**DoD CP-2:** vom Win11-Client `ssh ctl01 '~/.local/bin/ctl ls'` zeigt `infra`, `vedemo`, `cash`.

## CP-4 · Sichern

1. CT 302 in den bestehenden PBS-Job auf `pbs01` aufnehmen. Zeitplan und Aufbewahrung sind noch offen (Entscheidung 4 im STATUS-v2-Entwurf).
2. Einmal manuell: `vzdump 302 --storage pbs01 --mode snapshot`.
3. Test-Restore auf eine freie VMID, starten, `ctl ls` prüfen, Test-CT wieder löschen.

**DoD CP-4:** Restore erfolgreich, im Logbuch mit Datum.

## Arbeiten mit ctl

```bash
ctl ls                 # Boxen + Zustand
ctl a infra            # anhängen (Strg+b d = abkoppeln, Session läuft weiter)
ctl new kunde1 ~/work/kunde1
ctl st                 # Git-Status aller Boxen
```
In jeder Box läuft bei Bedarf `claude`, bzw. für das Handy `claude remote-control`.
