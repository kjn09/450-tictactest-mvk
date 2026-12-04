# Web-Konsole für TicTacTest

Stand: Auftrag 1, Teile 1 bis 4 (lokal). Der Betrieb in der Cloud (EC2, systemd, ttyd 1.7.7 mit `-W`, nginx auf Port 80 und 8080) steht in `docs/deployment.md`.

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

## Versionsabfrage

Die laufende Backend-Version ist per HTTP abfragbar: `GET /version.txt` liefert die Versionsnummer als Text, zum Beispiel `1.1.0`.

- **Quelle der Version:** der Release-Tag (`v1.1.0` ergibt `1.1.0`). Er ist die einzige Quelle, die jeder Schritt der Pipeline kennt und die nie von Hand gepflegt wird. Der Dateiname des Jars wird aus dem Tag abgeleitet, und das Manifest steckt im Jar, das nicht verändert werden darf.
- **Auslieferung:** nginx liegt vor ttyd. Er liefert `version.txt` aus und leitet alle anderen Anfragen an ttyd weiter (inklusive WebSocket).
- **CORS:** Das Frontend läuft auf einer anderen Adresse (anderer Port) als die Web-Konsole. Ohne den Header `Access-Control-Allow-Origin` darf der Browser die Version per JavaScript nicht lesen.
- **Aktuell lokal:** `version.txt` wird von Hand gesetzt. In Auftrag 2 und 3 schreibt das Deployment die Datei aus dem Tag.

Konfiguration (`/etc/nginx/conf.d/tictactest.conf`):

```
server {
    listen 8080;

    location = /version.txt {
        root /var/www/tictactest;
        default_type text/plain;
        add_header Access-Control-Allow-Origin "*" always;
        add_header Cache-Control "no-store" always;
    }

    location / {
        proxy_pass http://127.0.0.1:7682;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_read_timeout 3600s;
    }
}
```

ttyd wird nur noch auf Loopback gestartet (`ttyd -i lo -p 7682 java -jar ...`), das Spiel ist also nur über nginx erreichbar.

Test: `curl -i http://localhost:8080/version.txt` liefert `200 OK`, den CORS-Header und die Version.

## Frontend

Eine statische Seite in plain HTML, CSS und JavaScript im Ordner `frontend/`, ohne Framework und ohne Build-Schritt.

| Datei | Inhalt |
|---|---|
| `index.html` | Titel, Spielregeln, eingebettetes Terminal (`<iframe>`), Anzeige der Versionen |
| `app.js` | setzt die URL des iframes und holt Backend- und Frontend-Version per `fetch` |
| `style.css` | Layout |
| `config.js` | Adressen der Web-Konsole und der Versionsabfrage |
| `frontend-version.txt` | Frontend-Version, im Repository `dev` |

Die URL der Web-Konsole steht nicht im Code. `config.js` wird vor `app.js` geladen und setzt `window.TICTACTEST_CONFIG`. Lokal zeigt sie auf `localhost`, in der Cloud schreibt die Infrastruktur (OpenTofu) eine Datei mit der Adresse des Servers. Der Code bleibt in jeder Umgebung gleich.

Lokal getestet mit zwei getrennten Servern: Web-Konsole (nginx, Port 8080) und Frontend (`python3 -m http.server 8000`). Das Terminal ist eingebettet, und der Footer zeigt beide Versionen.

## Release

Ein Tag `v*` erzeugt einen GitHub-Release mit:
- `tictactest-<version>.jar`
- `tictactest-frontend-<version>.zip`

Der Workflow (`.github/workflows/release.yml`) hat dafür einen zusätzlichen Schritt "Package frontend". Er schreibt die Version aus dem Tag in `frontend-version.txt` und packt den Inhalt des Ordners `frontend/` direkt in das Zip (ohne `config.js`).

**Warum `config.js` nicht im Zip ist:** Die Datei gehört der Infrastruktur. Sie enthält die Adresse des Servers, die nur OpenTofu kennt. Läge sie im Zip, würde jedes Frontend-Deployment sie überschreiben, und das Frontend würde die Web-Konsole nicht mehr finden.

**Start-Skript und Unit-Datei:** Sie gehören zur Infrastruktur und nicht zum Release. Sie hängen vom Server ab (Pfade, Benutzer, Neustartverhalten) und nicht von der Applikationsversion. Sie ändern sich nur, wenn sich die Infrastruktur ändert.

**Test:** Release `v1.1.0` wurde heruntergeladen, und alles wurde nur aus den Assets gestartet (Jar in ttyd, Frontend aus dem entpackten Zip, `config.js` von Hand erstellt). Der Footer zeigte "Backend: 1.1.0, Frontend: 1.1.0".

**Warum das Frontend als Release-Asset, obwohl es nur aus wenigen Dateien besteht?**
- Es hat eine feste Version, und jede Version lässt sich später genau so wieder deployen (Rollback).
- Deployt wird dasselbe Artefakt, das getestet wurde, und es wird nicht neu gebaut oder aus dem Branch kopiert.
- Der Release ist nachvollziehbar: Tag, Jar und Frontend gehören zusammen.
- Die Pipeline in Auftrag 3 kann Frontend und Backend gleich behandeln: Artefakt holen, deployen, Version prüfen.
