# TicTacTest

TicTacTest ist ein TicTacToe-Spiel in Java (Build mit Gradle). Es läuft auf der Konsole: Ein Mensch spielt gegen einen Computerspieler. Das Projekt entsteht im BBW-Modul 324/450 und enthält Tests, einen Release-Prozess und ein Deployment in der Cloud.

## Web-App

Das Spiel läuft als Web-Konsole im Browser:

- Web-App: http://34.234.245.203/
- Nur die Konsole: http://34.234.245.203:8080/
- Laufende Version: http://34.234.245.203:8080/version.txt

Hinweise:
- Die App läuft auf einer EC2-Instanz im AWS Learner Lab und ist nur erreichbar, solange das Lab läuft.
- Die Adresse ist eine Elastic IP. Sie bleibt bei einem Neustart gleich, ändert sich aber, wenn die Infrastruktur mit `tofu destroy` entfernt und neu erstellt wird. Dann muss dieser Link angepasst werden.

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
| `docs/deployment.md` | Infrastruktur, Deployment, Robustheits-Experimente |
| `infra/README.md` | OpenTofu-Konfiguration der Infrastruktur |
