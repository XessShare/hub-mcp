# CP-5 · Omarchy auf JNS (später)

> Annahme: „omachy“ = **Omarchy** (Arch Linux + Hyprland). Falls etwas anderes gemeint ist, bitte korrigieren.
> Dieses Gate startet **erst nach CP-1 bis CP-4** und nach Klärung der Blocker unten.

## Blocker (müssen vorher grün sein)

| # | Blocker | Beleg | Lösung |
|---|---|---|---|
| B-1 | **Gate B2 (Kingston-Raw-Image) ungeklärt.** Lief am 30.11. ohne Zweitkopie ab | Tagesdoku 28.11., 01.12. | Status prüfen (read-only). Ohne verifiziertes Image keine Änderung an der Kingston |
| B-2 | Offen, ob JNS fester Proxmox-Host bleibt | Tagesdoku 30.11. | Entscheidung von Jonas (bestimmt die Variante) |
| B-3 | LXC 1601 jns-llm01 (Ollama) liegt auf JNS-Proxmox | STATUS-v2-Entwurf | Vorher per PBS sichern und Restore testen |

## Varianten (E5)

| Variante | Was passiert | Pro | Contra | Empfehlung |
|---|---|---|---|---|
| **V1** · eigene Platte | Omarchy auf eine dritte SSD/NVMe, Win11 und Proxmox bleiben | Nichts geht verloren, RX 7900 XTX läuft nativ (AMD + Linux gut) | Neue Platte nötig (Kaufmaßstab: nur wenn sie dauerhaft genutzt wird) | **wenn JNS Proxmox-Host bleibt** |
| **V2** · statt Proxmox | Omarchy ersetzt Proxmox auf der Kingston 240 GB | Kein Kauf, klare Rollen: JNS = Arbeitsplatz + GPU | JNS fällt als Proxmox-Node weg, Ollama-LXC muss umziehen (pveserver01 oder Ollama direkt unter Omarchy) | **wenn JNS kein Proxmox-Host bleibt** |
| V3 · VM mit GPU-Passthrough | Omarchy als VM auf JNS-Proxmox, einzige GPU durchgereicht | Proxmox bleibt | Host ohne Bild, bekannte Reset-Probleme bei der 7900-Serie, viele Variablen | nicht empfohlen |

Hinweis: Der Omarchy-Installer belegt die **ganze Zielplatte** (mit Verschlüsselung). Bei der Plattenwahl im Installer genau die richtige Platte prüfen. Seriennummer vorher mit `lsblk -o NAME,SIZE,MODEL,SERIAL` notieren.

## Ablauf (nach Freigabe)

1. **Sichern:** PBS-Backup von jns-llm01 + Restore-Test. Kingston/B2-Status geklärt und dokumentiert.
2. **Bestand (read-only):** `lsblk`, UEFI-Bootreihenfolge, Platten-Seriennummern → Logbuch.
3. **Installation:** Omarchy-ISO (offizielle Quelle, Prüfsumme vergleichen) → Zielplatte laut Variante.
4. **Prüfen:** Win11 bootet weiter (Bootmenü), GPU erkannt: `lspci -k | grep -A3 VGA` → Treiber `amdgpu`.
5. **Client-Setup:** `bash ~/controlplane/omarchy/post-install.sh` (prüfen), dann `--apply`.
6. **Mesh:** Tailscale (später NetBird) laut Doku, **ohne** `--ssh`.
7. **Nachweis (DoD):** Tastenkürzel öffnet ein Terminal mit `ctl a infra` auf ctl01.

## Danach möglich (nicht Teil von CP-5)

- Ollama direkt unter Omarchy mit ROCm (V2), Open WebUI nur über das Mesh.
- Sunshine auf JNS für Moonlight vom Handy (Tool-Landschaft R5).
