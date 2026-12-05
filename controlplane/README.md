# JJ Control Plane · Entwurf 2026-12-05

> Status: **ENTWURF zur Freigabe durch Jonas.** Nichts davon ist ausgeführt.
> Nicht committen/pushen ohne Freigabe (Steckbrief Regel 6).
> Schließt ADR-020 („Control Plane benennen“, Stellwerk JJOS) – sobald Jonas entscheidet.

## 1. Idee in einem Satz

Du steuerst von **Win11, Android und später Omarchy auf JNS** – gearbeitet wird
auf **einer** Linux-Steuer-Box (`ctl01`), in benannten tmux-Sessions mit
Claude Code. Die Geräte sind nur Fenster. Fällt ein Gerät aus, läuft die Arbeit weiter.

```
          Control Plane (Fenster)                     Execution Plane (Arbeit)
 ┌───────────────┐ ┌───────────────┐ ┌─────────────┐
 │ Win11         │ │ Android       │ │ JNS Omarchy │   (später, CP-5)
 │ laptop02/JNS  │ │ Termux +      │ │ Hyprland    │
 │ WT + OpenSSH  │ │ Claude-App    │ │ + OpenSSH   │
 └──────┬────────┘ └──────┬────────┘ └──────┬──────┘
        │  ssh / mosh über Mesh (Tailscale → NetBird), OpenSSH-Keys
        └─────────────────┼─────────────────┘
                          ▼
              ┌──────────────────────────┐        ┌──────────────────────┐
              │ ctl01  (LXC auf          │  ssh   │ pveserver01 · jns ·   │
              │ pveserver01, Debian 13)  │ ─────▶ │ pvelaptop01 ·         │
              │ tmux: box-infra,         │        │ jj-hetzner            │
              │ box-vedemo, box-cash …   │        │ (Proxmox nur per CLI) │
              │ Claude Code, Git-Repos,  │        └──────────────────────┘
              │ claude remote-control    │
              └──────────────────────────┘
                     │ vzdump → pbs01 (tank8)
```

## 2. Entscheidungsgrundlage (Belege)

| Punkt | Beleg | Folge für dieses Setup |
|---|---|---|
| Neue Dienste zuerst auf pveserver01 | Tagesdoku 30.11. | `ctl01` als LXC auf pveserver01 (Vorschlag VMID 302) |
| PBS läuft und wurde geprüft | STATUS-v2-Entwurf 28.11. | `ctl01` kommt in den PBS-Backup-Job |
| **Kein Tailscale SSH** | Steckbrief Regel 3 | Nur OpenSSH mit Keys pro Gerät. Das Mesh dient nur dem Transport |
| Mesh-Ziel NetBird, nicht Headscale | Steckbrief „Netz“ | Hostnamen statt IPs in der SSH-Config → beim Umzug ändert sich nur das DNS |
| IPs nur im Netzwerk-Inventar | ADR-013 (Tech-Radar) | Keine IPs in diesen Dateien |
| Win11/Android/Linux-Toolwahl | Tool-Landschaft 05.11. | Übernommen: OpenSSH, Termux (F-Droid), Multiplexer-Sessions als „Boxen“ |
| JNS läuft derzeit Windows, Reboot ok | Tagesdoku 03.12. | Omarchy auf JNS erst in CP-5 |

**Abweichungen zur Tool-Landschaft vom 05.11. (bewusst):**
- Tailscale SSH → gestrichen (Regel 3).
- Headscale → NetBird (Steckbrief).
- Kubuntu-VM auf Lenovo als Box → ersetzt durch `ctl01` auf pveserver01 (Entscheidung 30.11.).
- zellij → **tmux** (Vorschlag: auf allen vier Plattformen vorhanden, funktioniert mit mosh und Termux). Offene Frage 3 vom 05.11.

## 3. Gates

Jedes Gate: erst prüfen (read-only), dann eine Variable ändern, dann verifizieren.

| Gate | Wo | Was | Fertig, wenn (DoD) | Skript |
|---|---|---|---|---|
| **CP-0** Baseline | alle Geräte | Bestand aufnehmen: Keys, `ssh`, `git`, Mesh-Status | Liste je Gerät im Logbuch | `windows/bootstrap.ps1` ohne `-Apply`, `bin/bootstrap-unix.sh` ohne `--apply` |
| **CP-1** Win11-Client | laptop02 (+ JNS-Windows) | Pakete, Key `id_ed25519_jj`, SSH-Config-Include | `ssh pveserver01 hostname` klappt per Key | `windows/bootstrap.ps1 -Apply` |
| **CP-2** Steuer-Box | pveserver01 | LXC `ctl01` anlegen, Benutzer, Mesh, Claude Code, `ctl` | `ssh ctl01 ctl ls` zeigt Boxen | `box/create-ctl01.sh`, dann `box/setup-ctl01.sh` |
| **CP-3** Android | Smartphone | Termux + Key + Config. Claude-App mit Remote Control | Vom Handy aus `ctl a infra` → laufende Session sichtbar | `android/termux-bootstrap.sh` |
| **CP-4** Sichern | pveserver01 | `ctl01` in den PBS-Job, Test-Restore | Restore von `ctl01` erfolgreich | manuell, siehe `box/README.md` |
| **CP-5** Omarchy | JNS | Entscheidung zur Installationsart, dann Installation und Client-Setup | `ctl a infra` aus Hyprland per Tastenkürzel | `omarchy/PLAN.md`, `omarchy/post-install.sh` |
| **CP-6** NetBird | alle | Mesh tauschen, SSH-Config bleibt | Alle `ssh <host>` grün ohne Config-Änderung | – (eigenes Gate NET-03) |

## 4. Offene Entscheidungen (Jonas)

| # | Frage | Vorschlag |
|---|---|---|
| E1 | Steuer-Box auf pveserver01 als LXC (302)? | Ja. Alternative: pvelaptop01 (24/7, aber 16 GB und nur ein NIC) |
| E2 | tmux statt zellij? | tmux |
| E3 | Welche Boxen zum Start? | `infra`, `vedemo`, `cash` (entspricht S1–S3 im Tagesplan) |
| E4 | Benutzername auf ctl01 | `jonas` |
| E5 | Omarchy auf JNS: eigene Platte, VM oder statt Proxmox? | siehe `omarchy/PLAN.md`, **erst nach Klärung von Gate B2** |
| E6 | Mesh-DNS: Kurznamen (`pveserver01`) funktionieren? | In CP-0 prüfen. Falls nicht, Suffix in `ssh/jj-controlplane.conf` ergänzen |

## 5. Dateien

```
controlplane/
├── README.md                 # dieses Dokument
├── ssh/jj-controlplane.conf  # eine SSH-Config für alle Geräte (keine IPs)
├── bin/ctl                   # Box-Verwaltung auf ctl01 (tmux-Wrapper)
├── bin/bootstrap-unix.sh     # Client/Box-Setup: Debian, Arch/Omarchy, Termux
├── windows/bootstrap.ps1     # Win11-Client (Prüfung standardmäßig, -Apply ändert)
├── windows/ctl.ps1           # Win11: ctl-Befehle auf ctl01 ausführen
├── android/README.md         # Android: Termux + Claude-App
├── android/termux-bootstrap.sh
├── box/README.md             # Steuer-Box ctl01: Anlage, Setup, Backup
├── box/create-ctl01.sh       # pct create auf pveserver01 (Dry-Run standardmäßig)
├── box/setup-ctl01.sh        # im Container: Benutzer, Pakete, ctl
└── omarchy/{PLAN.md,post-install.sh}
```

## 6. Sicherheitsregeln dieses Setups

- Ein Key pro Gerät (`~/.ssh/id_ed25519_jj`, Kommentar `jonas@<gerät>`), **mit Passphrase**. Keys werden nie kopiert.
- Keine Secrets in Repo, Logs oder Chats. API-Keys für Claude Code: Login per Browser (`claude` → `/login`), kein Key in Dateien.
- Proxmox-Änderungen nur per CLI (`pct`), mit Dry-Run zuerst.
- Kein Port wird ins Internet geöffnet. Zugriff von außen nur über das Mesh.
