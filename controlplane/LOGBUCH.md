# Logbuch · Control Plane

Format: Datum · Wer · Was · Nachweis. Nur Fakten, keine Pläne.

| Datum | Wer | Schritt | Nachweis |
|---|---|---|---|
| 2026-12-05 | Claude | Stand ermittelt: Tagesdokus 24.11.–03.12., STATUS-v2-Entwurf (28.11.), Tool-Landschaft (05.11.), Stellwerk ADR-020 | Drive JJ-Infra |
| 2026-12-05 | Claude | Entwurf `controlplane/` erstellt: SSH-Config ohne IPs, `ctl` (tmux-Boxen), Bootstrap Win11/Linux/Termux, ctl01-Anlage (Dry-Run), Omarchy-Plan | dieses Verzeichnis |
| 2026-12-05 | Claude | Tests in Cloud-Sandbox: Shell-Syntax + shellcheck fehlerfrei; `ctl` mit echtem tmux; Bootstrap prüfen/anwenden/zweiter Lauf ohne Änderungen; SSH-Config je Host aufgelöst; Dry-Run und Abbruch bei STOP; Abweisung privater Keys | Session-Verlauf |
| 2026-12-05 | Claude | **Nicht getestet:** `windows/bootstrap.ps1` (PowerShell-Lauf in Sandbox blockiert), Omarchy-Tastenkürzel (Pfad/Variable markiert) | – |
| 2026-12-05 | Jonas | Freigabe für Commit und Push auf Session-Branch | Chat 05.12. |
| 2026-12-05 | Claude | Commit + Push auf `ccr-0628ab2d-9n5hpp`, Draft-PR | Git-Historie |

## Offen (Entscheidungen Jonas)

E1 ctl01 als LXC 302 auf pveserver01 · E2 tmux · E3 Start-Boxen · E4 Benutzer `jonas` · E5 Omarchy-Variante (nach Gate B2) · E6 Mesh-Kurznamen
