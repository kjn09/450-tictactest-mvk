# Web-Konsole für TicTacTest

Stand: Auftrag 1, Teil 1 (lokal). Die Abschnitte zu Versionsabfrage, Frontend und Release folgen in den Teilen 2 bis 4.

## Ziel

TicTacTest ist eine Konsolen-Applikation. Eine Web-Konsole startet für jeden Besucher das unveränderte Release-Jar und überträgt Ein- und Ausgabe in ein Terminal im Browser. Das Spiel selbst wird nicht verändert.

## Werkzeug: ttyd

Gewählt wurde **ttyd**.

| Werkzeug | Beurteilung |
|---|---|
| ttyd | Volles Terminal (xterm.js im Browser enthalten), ANSI-Farben funktionieren ohne Zusatzarbeit, in Ubuntu als Paket verfügbar, wird gepflegt. |
| GoTTY | Ähnlich, aber weniger gepflegt. |
| websocketd | Überträgt nur Textzeilen, kein echtes Terminal. Es bräuchte eine eigene HTML/JS-Seite, und die ANSI-Codes müssten selbst behandelt werden. |

## Start lokal

Umgebung: WSL (Ubuntu 22.04), ttyd 1.6.3 und OpenJDK 25 aus den Ubuntu-Paketen.

Das Jar stammt aus dem GitHub-Release `v1.0.1` und wurde nicht lokal gebaut. Es liegt ausserhalb des Repositorys in `~/webkonsole/`.

```
cd ~/webkonsole
ttyd -p 7682 java -jar tictactest-1.0.1.jar
```

Danach `http://localhost:7682` im Browser öffnen.

- `-p 7682` setzt den Port.
- Alles nach den Optionen ist der Befehl, den ttyd für jede Verbindung startet. Hier ist das ausschliesslich das Jar.

### Tippen im Browser

Bei ttyd 1.6.3 ist das Terminal standardmässig schreibbar. Die Option `-W` existiert in dieser Version nicht (`invalid option -- 'W'`). In neueren Versionen ist das Terminal standardmässig schreibgeschützt, dort ist `-W` nötig. Bei einer anderen ttyd-Version muss dies erneut geprüft werden.

## Beobachtetes Verhalten

- **Spielende:** Der Java-Prozess beendet sich, und es startet automatisch ein neues Spiel. Mit `ps` ist sichtbar, dass dabei eine neue PID entsteht.
- **Ungültige Eingabe:** Es startet ebenfalls ein neues Spiel.
- **F5 im Browser:** Im Terminal erscheint `^[[15~`. Das ist die Escape-Sequenz der Taste F5. Das Terminal im Browser schickt sie als Eingabe an das Spiel, das sie als ungültige Eingabe liest. Das ist kein Fehler im Spiel.
  Beim Neuladen schliesst der Browser die Verbindung. ttyd sendet dem alten Prozess `SIGHUP` (Konfiguration: "close signal: SIGHUP"), und für die neue Verbindung startet eine neue JVM.
- **Zwei Tabs gleichzeitig:**

  ```
  PID   RSS    CMD
  15062 47124  java -jar tictactest-1.0.1.jar
  15505 47020  java -jar tictactest-1.0.1.jar
  ```

  Jede Verbindung erhält eine eigene JVM. Spielzustände sind nicht gemeinsam, und die Tabs beeinflussen sich nicht.

## Folgen für einen kleinen Server (1 GB RAM)

Eine JVM braucht rund 47 MB (`rss`). Nach Betriebssystem und Webserver bleiben ungefähr 600 bis 700 MB, daher sind rund 12 bis 14 gleichzeitige Spiele möglich. Der Speicher kann beim Spielen wachsen, und die Rechnung ist eine Schätzung. Für einen sicheren Betrieb wären ein Speicherlimit für die JVM (`-Xmx`) oder eine Obergrenze für gleichzeitige Verbindungen sinnvoll.

## Sicherheit

Eine Web-Konsole ist für alle erreichbar, die die URL kennen. Sie darf **nur das Jar starten, niemals eine Shell** (`bash`, `sh`, `login`).

Wenn ttyd eine Shell startet, bekommt jede Person mit der URL ein Terminal auf dem Server. Sie kann Dateien lesen und löschen, Programme installieren und starten (zum Beispiel Kryptominer) und von dort aus weitere Systeme angreifen. Läuft ttyd als `root`, hat sie vollen Zugriff auf die ganze Maschine.

**Konkretes Beispiel:** Das Ubuntu-Paket von ttyd hat bei der Installation automatisch einen Dienst eingerichtet, der als root lief:

```
/usr/bin/ttyd -i lo -p 7681 -O login
```

Er war nur über Loopback (`-i lo`) erreichbar, startete aber `login`. Er wurde mit `sudo systemctl disable --now ttyd` gestoppt und deaktiviert. Der eigene Aufruf startet nur das Jar, als normaler Benutzer.

**Massnahmen:**
- Nur den Jar-Befehl starten, keine Shell.
- Nicht als root laufen lassen (eigener Dienst-Benutzer).
- Nur die nötigen Ports öffnen.
- Paket-Dienste nach der Installation prüfen.

## Noch offen

- Versionsabfrage per HTTP (Teil 2)
- Frontend mit eingebettetem Terminal und Konfiguration (Teil 3)
- Release um das Frontend-Archiv erweitern (Teil 4)
