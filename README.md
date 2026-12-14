# TicTacTest

TicTacTest ist ein TicTacToe-Spiel in Java (Build mit Gradle). Es läuft auf der Konsole: Ein Mensch spielt gegen einen Computerspieler. Das Projekt entsteht im BBW-Modul 324/450 und enthält Tests, einen Release-Prozess und ein Deployment in der Cloud.

## Web-App

Das Spiel läuft als Web-Konsole im Browser:

| Umgebung | Web-App | Laufende Version |
|---|---|---|
| **staging** (Abnahme und Tests) | http://52.55.55.23/ | http://52.55.55.23:8080/version.txt |
| **prod** (Produktion) | http://13.216.178.125/ | http://13.216.178.125:8080/version.txt |

Staging zeigt oben einen roten Hinweis "STAGING" und im Footer "Umgebung: staging", prod zeigt im Footer "Umgebung: prod". Nur die Konsole ohne Seite liegt auf Port 8080 der jeweiligen Adresse.

Hinweise:
- Die App läuft auf einer EC2-Instanz im AWS Learner Lab und ist nur erreichbar, solange das Lab läuft.
- Die Adressen sind Elastic IPs. Sie bleiben bei einem Neustart und beim Ersetzen der Instanz gleich, ändern sich aber, wenn die Infrastruktur mit `tofu destroy` entfernt und neu erstellt wird. Dann müssen diese Links angepasst werden.
- Auf prod gelangt nur ein Release, das auf staging abgenommen und im GitHub Environment `prod` freigegeben wurde (siehe `docs/deployment.md`).

## Lokal spielen

Das JAR aus dem neuesten Release unter **Releases** herunterladen und starten:

```
java -jar tictactest-X.Y.Z.jar
```

Eingabe: die Nummer des Feldes (zum Beispiel `4`, `2`, `6`).

## Bauen und testen

```
./gradlew test
./gradlew jar "-Pversion=X.Y.Z"
```

Unter Windows PowerShell muss der Parameter in Anführungszeichen stehen.

## Dokumentation

| Datei | Inhalt |
|---|---|
| `RELEASE.md` | Wie aus einem Tag ein Release (JAR und Frontend-Archiv) entsteht |
| `CHANGELOG.md` | Änderungen pro Version |
| `docs/webkonsole.md` | Web-Konsole mit ttyd, Versionsabfrage, Frontend |
| `docs/deployment.md` | Infrastruktur, Deployment, Pipeline mit Promotion nach prod, Hotfix, Robustheits-Experimente |
| `docs/environments.md` | Umgebungskonzept (dev, staging, prod), Matrix, Szenarien, Umsetzung |
| `TESTKONZEPT.md` | Testkonzept, Quality Gates, Abnahme-Testsuite, Umgebungstests |
| `docs/abnahme/` | Abnahmeprotokolle pro Version |
| `docs/nachweise/` | Belege (Checksumme, Verstoss-Nachweis) |
| `infra/README.md` | OpenTofu-Konfiguration der Infrastruktur |
