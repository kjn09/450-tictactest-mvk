# Changelog

## 1.0.1 - 2026-10-16

### Added
- Keine

### Changed
- Keine

### Fixed
- Eingabe über Pipe oder Datei: Das Spiel bricht nach dem ersten Zug nicht mehr mit `NoSuchElementException` ab, weil `HumanPlayer` für alle Züge denselben `Scanner` verwendet

## 1.0.0 - 2026-10-16

### Added
- Erste veröffentlichte Version von TicTacTest als ausführbares JAR (`java -jar tictactest-1.0.0.jar`)
- Spielbares TicTacToe: Mensch gegen computergesteuerten Spieler
- Perfekt spielender `MinimaxPlayer` als zusätzliche Spieler-Implementierung, er verliert nie
- Automatisierte Tests mit JUnit, AssertJ und JUnit Pioneer; die Pipeline erzwingt mindestens 90 % Branch Coverage
- Mutation Testing mit PIT und Coverage-Verlauf auf GitHub Pages

### Changed
- Keine (erste Version)

### Fixed
- Keine (erste Version)

## 1.1.0 - 2026-11-29

### Added
- Statisches Frontend (`frontend/`) mit eingebettetem Terminal der Web-Konsole
- Das Release enthält zusätzlich das Frontend-Archiv `tictactest-frontend-1.1.0.zip`
- Dokumentation der Web-Konsole (`docs/webkonsole.md`)
- OpenTofu-Konfiguration (`infra/`) für eine EC2-Instanz

### Changed
- Keine

### Fixed
- Keine

## 1.2.0 - 2026-12-04

### Added
- Keine

### Changed
- Frontend: Überschrift in Grün

### Fixed
- Keine

## 1.3.0 - 2026-12-09

### Added
- Keine

### Changed
- Frontend: Überschrift in Blau

### Fixed
- Keine

## 1.4.0 - 2026-12-13

### Added
- Keine

### Changed
- Backend: Kommentar in `main()` (Nachweis fuer ein Release, das nur das Backend aendert)

### Fixed
- Keine

## 1.5.0 - 2026-12-13

### Added
- Keine

### Changed
- Frontend: Ueberschrift in Orange
- Backend: Kommentar in `main()` (Nachweis fuer ein Release, das Backend und Frontend aendert)

### Fixed
- Keine

## 1.6.0 - 2026-12-13

### Added
- Keine

### Changed
- Testfall fuer ein kaputtes Release: `Main-Class` im Jar zeigt absichtlich auf eine Klasse, die es nicht gibt. Diese Version laesst sich nicht starten und wird nicht produktiv eingesetzt.

### Fixed
- Keine

## 1.6.1 - 2026-12-13

### Added
- Keine

### Changed
- Keine

### Fixed
- `Main-Class` im Jar zeigt wieder auf `TicTacToeMain`. Version 1.6.0 liess sich nicht starten (absichtlicher Testfall) und wurde nicht produktiv eingesetzt, die Pipeline hat sie beim Smoke-Test abgelehnt.

## 1.7.0 - 2026-12-14

### Added
- Umgebungsprüfungen (`./gradlew environmentTest`): prüfen von aussen, ob staging und prod so konfiguriert sind, wie es die Umgebungsmatrix verlangt (Backend der eigenen Umgebung, STAGING-Hinweis nur auf staging, kein SSH und keine Serverversion auf prod)
- Das Frontend zeigt die Umgebung im Footer und auf staging einen roten Hinweis "STAGING". Die Werte kommen aus `config.js` der Umgebung, nicht aus dem Artefakt.

### Changed
- Die Pipeline deployt pro Umgebung nur, was sich gegenüber der dort laufenden Version geändert hat. Prod erhält dieselben Artefakte wie staging nach Gates und Freigabe.

### Fixed
- Keine

## 1.7.1 - 2026-12-14

### Added
- Keine

### Changed
- Keine

### Fixed
- Hotfix: Der Prompt im Spiel enthielt den Tippfehler "where to to put" und lautet jetzt "where to put the next ..." (F-05)

## 1.8.0 - 2026-12-14

### Added
- Keine

### Changed
- Einleitungstext der Seite überarbeitet: Er beschreibt das Spielfeld jetzt als neun nummerierte Felder

### Fixed
- Keine

## 1.8.1 - 2026-12-14

### Added
- Regressionstest `FrontendTextTest`: prüft, dass der Einleitungstext der Seite die Felder 0 bis 8 nennt

### Changed
- Keine

### Fixed
- Der Einleitungstext nennt wieder die Felder 0 bis 8 (Version 1.8.0 nannte 1 bis 9 und wurde bei der Abnahme abgelehnt, F-06)
