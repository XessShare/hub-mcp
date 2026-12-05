# Android als Control Plane (Gate CP-3)

Das Handy rechnet nicht selbst. Es ist ein Fenster auf `ctl01`.

## Zwei Wege

| Weg | Wofür | Wie |
|---|---|---|
| **A · Claude-App** | Claude-Code-Sessions vom Sofa steuern, Freigaben erteilen | In einer Box auf ctl01 `claude remote-control` starten → in der Claude-App verbinden. Zusätzlich gibt es Cloud-Sessions (claude.ai/code) für reine Repo-Arbeit, so wie diese hier |
| **B · Termux** | Volle Shell: `ctl a infra`, `ctl st`, Logs ansehen | Termux + OpenSSH + Key + diese Config |

## Weg B einrichten

1. **Apps:** Termux **nur aus F-Droid** (die Play-Store-Version ist veraltet). Mesh-App: aktuell Tailscale, später NetBird (CP-6).
   Tailscale-App: **kein** „Tailscale SSH“ verwenden (Regel 3).
2. **Dateien aufs Handy:** den Ordner `controlplane/` als ZIP nach *Downloads* (z. B. per USB oder Syncthing), dann in Termux:
   ```bash
   termux-setup-storage          # Zugriff auf ~/storage erlauben
   pkg install -y unzip
   unzip ~/storage/downloads/controlplane.zip -d ~
   bash ~/controlplane/android/termux-bootstrap.sh            # prüfen
   bash ~/controlplane/android/termux-bootstrap.sh --apply    # anwenden
   ```
3. **Key freischalten:** Den angezeigten öffentlichen Key auf ctl01 in `~/.ssh/authorized_keys` eintragen (vom Win11-Client aus, der schon Zugang hat):
   ```powershell
   # Windows, Key-Text aus Termux kopiert in die Datei android.pub
   type android.pub | ssh ctl01 "cat >> ~/.ssh/authorized_keys"
   ```
4. **Nachweis (DoD CP-3):**
   ```bash
   ctl ls          # zeigt Boxen
   ctl a infra     # hängt an die laufende Session an; Abkoppeln: Strg+b, dann d
   ```

## Tipps

- Bei wechselndem Netz (WLAN ↔ Mobil): `mosh ctl01 -- ~/.local/bin/ctl a infra` statt ssh. Die Verbindung überlebt Funklöcher.
- Termux-Extra-Tasten (Strg, Esc, Pfeile) sind für tmux nötig. Sie sind standardmäßig an.
- Den Akku-Optimierer für Termux ausschalten, sonst bricht die Sitzung im Hintergrund ab.
