# Testkonzept TicTacTest

| | |
|---|---|
| Projekt | TicTacTest |
| Autor | Kajinth |
| Version | 0.3 (IST und SOLL) |
| Datum | 2026-12-13 |
| Scope | Abschnitte 1 bis 10: aktuelle Testpraxis (IST). Abschnitte 11 bis 15: Tests, Quality Gates, Freigabe, Rollback und Kapazität für die Umgebungen dev, staging und prod (SOLL, Umgebungen siehe `docs/environments.md`) |

## 1. Einleitung

TicTacTest ist ein Java-Projekt (Build mit Gradle) mit einem TicTacToe-Spiel. Es besteht aus der Klasse `TicTacToeMain` (Spielablauf, Gewinnerkennung, Ausgabe), dem Interface `TicTacToePlayer` (mit dem Enum `Stone`) und den Spielern `GreedyPlayer`, `HumanPlayer` und `MinimaxPlayer` (perfekter Spieler). Das Programm wird über `TicTacToeMain.main` gestartet: Ein Mensch (`HumanPlayer`, Eingabe über die Standardeingabe) spielt gegen den `GreedyPlayer`.

Ausgangslage: Das Projekt hatte keine Tests. Dieses Dokument beschreibt, was heute im Repository tatsächlich an Tests, Tooling und Automatisierung vorhanden ist. Geplante, aber noch nicht umgesetzte Dinge stehen ausschliesslich im Abschnitt «Bekannte Lücken und offene Risiken».

Rollen: Entwickler und Tester ist Kajinth (Einzelarbeit). Die Bewertung erfolgt durch Dominik Berner (BBW).

## 2. Testziele

| ID | Testziel | Stand |
|---|---|---|
| TZ-01 | Die Gewinnerkennung `isWin` erkennt für Spieler X alle 8 Gewinnlinien (3 Zeilen, 3 Spalten, 2 Diagonalen). | abgedeckt |
| TZ-02 | Die Gewinnerkennung `isWin` erkennt Gewinnlinien für Spieler O. | teilweise (3 von 8 Linien) |
| TZ-03 | Die Gewinnerkennung meldet keinen Gewinner bei leerem Board, bei Unentschieden und bei einer unvollständigen Partie. | abgedeckt |
| TZ-04 | Der Spielablauf `play` ermittelt Sieg X, Sieg O und Unentschieden korrekt und weist ungültige Züge ab. | abgedeckt |
| TZ-05 | Die Spieler verhalten sich korrekt: `GreedyPlayer` wählt das erste freie Feld, `HumanPlayer` liest Eingaben, `MinimaxPlayer` nutzt Gewinnzüge, blockt und verliert nie. | abgedeckt |
| TZ-06 | Das komplette Spiel läuft von der ersten Eingabe bis zum Resultat (Sieg X, Sieg O, Unentschieden). | abgedeckt (E2E) |
| TZ-07 | Ungültige und böswillige Benutzereingaben führen zu einem definierten, dokumentierten Verhalten. | abgedeckt (Ist-Verhalten dokumentiert, Abweichungen als Funde F-02 bis F-05) |
| TZ-08 | Verhalten, das zu einem Denial of Service führen kann, ist durch Timeouts abgesichert. | teilweise (Eingabe ohne Zeilenende nicht testbar, siehe F-06) |
| TZ-09 | Die Tests sind lesbar und ohne Wiederholung geschrieben (Helper, Parameterized Tests). | abgedeckt |
| TZ-10 | Die Tests laufen bei jedem Push automatisch in der CI. Die Branch Coverage von mindestens 90 % wird erzwungen, Reports werden aufbewahrt. | abgedeckt |
| TZ-11 | Ein Release entsteht nur, wenn alle Tests grün sind. | abgedeckt (Release-Workflow) |

## 3. Teststrategie und Teststufen (IST)

| Teststufe | Stand |
|---|---|
| Unit-Tests | vorhanden, automatisiert, White-Box, mit JUnit Jupiter und AssertJ (Gradle-Task `test`) |
| Integrationstests | vorhanden: `TicTacToeMain.play` wird mit Test-Spielern (`ScriptedPlayer`) und mit `GreedyPlayer` und `MinimaxPlayer` zusammen geprüft |
| Systemtests | vorhanden: End-to-End-Tests über `TicTacToeMain.main` mit JUnit Pioneer (Gradle-Task `e2eTest`). Nach jedem Release wird das veröffentlichte JAR zusätzlich manuell gestartet. |
| Acceptance-Tests | keine |

Begründung: Der Einstieg erfolgte über die reine Logik. `isWin` ist statisch und lässt sich schnell und stabil testen. Danach folgen Spielablauf und Spieler, zuletzt das Gesamtsystem über die Standardeingabe und -ausgabe. Die Tests prüfen die Verifikation (macht der Code, was er soll) und dienen bei jedem Push gleichzeitig als Regressionstests.

Weitere Testarten und -ziele:

| Testart | Umsetzung |
|---|---|
| Regressionstests | alle automatisierten Tests bei jedem Push |
| Smoke-Test | manuelles Starten des veröffentlichten JAR nach jedem Release |
| Performance-/Timeout-Tests | `@Timeout` bei den DoS-Tests (riesige Eingabe, Minimax auf leerem Board) |
| Tests mit böswilliger Eingabe | `InvalidInputE2ETest` und `DenialOfServiceE2ETest` |
| Mutation Testing | PIT (Gradle-Task `pitest`) |
| Approval Tests | Die gesamte Spielausgabe eines Spiels wird mit einer genehmigten Datei verglichen |

### Teststrukturen

- **Helper `TestBoards.boardFrom(String)`:** Baut aus einem lesbaren Layout wie `"XXX OO. ..."` das `Stone[9]`-Board. Index 0 ist oben links, `.` steht für ein leeres Feld. Der Helper liegt in einer eigenen Klasse und wird von mehreren Testklassen verwendet.
- **Helper-Assertions `assertWinner` und `assertNoWinner`:** Kapseln die eigentliche Prüfung, damit der Testkörper kurz bleibt.
- **Parameterized Tests:** `@ParameterizedTest` mit `@MethodSource` und `@CsvSource`. Boards werden mit `Arguments.of(...)` übergeben, damit JUnit das Array als einen einzigen Parameter behandelt.
- **Eigene Test-Spieler statt Mocking:** `ScriptedPlayer` spielt eine feste Liste von Zügen. Es wird kein Mocking-Framework verwendet, weil das Assignment es ausschliesst.
- **JUnit Pioneer (`@StdIo`, `StdOut`):** Ersetzt die Standardeingabe und fängt die Standardausgabe ab. Damit werden `HumanPlayer` und das ganze Spiel getestet.
- **Tag `e2e`:** Markiert die End-to-End-Tests. Die Task `test` schliesst sie aus, die Task `e2eTest` führt nur sie aus.
- **`@Timeout`:** Sichert die DoS-Tests ab. Bei blockierendem Lesen läuft der Timeout in einem eigenen Thread.
- **Approval Tests:** Die Ausgabe wird ohne Farbcodes mit der Datei `*.approved.txt` verglichen. Neue Ausgaben müssen von Hand geprüft und genehmigt werden.
- **Fixtures (`@BeforeEach`):** Werden nicht verwendet, weil die Tests keinen gemeinsamen Ausgangszustand brauchen.

## 4. Testobjekte und Testabdeckung (IST)

| Testobjekt | Testziele | Stand |
|---|---|---|
| `TicTacToeMain.isWin` | TZ-01 bis TZ-03 | getestet |
| `TicTacToeMain.play` (Spielablauf, Fehlerfälle) | TZ-04 | getestet |
| `TicTacToeMain.toString` | TZ-04, TZ-06 | getestet (indirekt über Spielausgabe und Approval Test) |
| `TicTacToeMain.main` | TZ-06 bis TZ-08 | nur von den E2E-Tests aufgerufen |
| `TicTacToePlayer.Stone.opponent()` | TZ-05 | getestet |
| `GreedyPlayer` | TZ-05 | getestet |
| `HumanPlayer` | TZ-05, TZ-07 | getestet |
| `MinimaxPlayer` | TZ-05, TZ-08 | getestet |

Gemessene Coverage (2026-10-19):

| Messwert | JaCoCo 0.8.14 (Task `test`) | PIT 1.22.0 (Task `pitest`) |
|---|---|---|
| Instructions | 97 % (12 von 509 verpasst) | – |
| Branches | 100 % (0 von 104 verpasst) | – |
| Lines | 72 von 75 abgedeckt | 96 % (72 von 75) |
| Methoden | 12 von 14 abgedeckt | – |
| Mutation Coverage | – | 98 % (78 von 80 Mutanten getötet) |
| Test Strength | – | 98 % (78 von 80) |

Aufschlüsselung nach Package:

| Package | JaCoCo Branches | PIT Mutation Coverage |
|---|---|---|
| `ch.bbw.m450.tictactoe` | 100 % (74 von 74) | 96 % (49 von 51) |
| `ch.bbw.m450.tictactoe.players` | 100 % (30 von 30) | 100 % (29 von 29) |

Die 12 verpassten Instruktionen der JaCoCo-Messung betreffen den Standardkonstruktor von `TicTacToeMain` und die Methode `main`. `main` wird nur von den E2E-Tests aufgerufen, und diese fliessen nicht in die JaCoCo-Auswertung ein. PIT führt die E2E-Tests ebenfalls nicht aus (`excludedGroups = ['e2e']`), damit die Mutation-Läufe schnell bleiben.

Zahl der Tests: 41 Tests in der Task `test` (inklusive Approval Test) und 14 Tests in der Task `e2eTest`.

## 5. Testrahmen und Erfolgskriterien

- **Rollen:** Kajinth führt alle Tests aus.
- **Zeitpunkt:** Lokal vor einem Commit mit `./gradlew test` und `./gradlew e2eTest`, automatisch bei jedem Push auf jeden Branch (GitHub Actions). Die Mutation Tests laufen mit `./gradlew pitest`.
- **Bestanden:** Alle Tests sind grün, der Build ist grün.
- **Nicht bestanden:** Mindestens ein Test schlägt fehl oder die Branch Coverage liegt unter 90 %. Der Build wird rot, der Report wird trotzdem als Artifact gespeichert.
- **Abbruchbedingung:** Ein Kompilierfehler, ein fehlschlagender Test oder die verletzte Coverage-Regel beendet den Lauf.
- **Coverage-Kriterium:** Die JaCoCo-Regel «Branch Coverage mindestens 90 %» ist erzwungen. Der Report-Task ist mit der Prüfung (`jacocoTestCoverageVerification`) verbunden, daher schlägt jeder `./gradlew test`-Lauf mit zu tiefer Coverage fehl. Aktuell liegt die Branch Coverage bei 100 %.
- **Release-Kriterium:** Der Release-Workflow führt die Tests und die E2E-Tests aus und erstellt nur bei grünem Ergebnis ein Release.

## 6. Testumgebung und Testinfrastruktur

- **Sprache und Build:** Java, Gradle (Wrapper, Gradle 9.7.0)
- **Testframeworks:** JUnit Jupiter 6.1.3 (inklusive Parameterized Tests), AssertJ 3.27.7, `junit-platform-launcher` zur Laufzeit, JUnit Pioneer (Standardeingabe und -ausgabe), ApprovalTests 31.0.0
- **Coverage und Mutation Testing:** JaCoCo 0.8.14 (Reports als HTML und XML unter `build/reports/jacoco/test/`), PIT 1.22.0 mit dem Gradle-Plugin `info.solidsoft.pitest` (Report unter `build/reports/pitest/`)
- **Gradle-Tasks:** `test` (Unit- und Integrationstests, ohne Tag `e2e`), `e2eTest` (nur Tests mit Tag `e2e`), `jacocoTestReport`, `jacocoTestCoverageVerification`, `pitest`, `jar`
- **CI:** GitHub Actions auf `ubuntu-24.04`, Temurin JDK 21
  - `.github/workflows/test.yml`: Trigger sind Push auf jeden Branch und Pull Request auf `main`. Schritte: Checkout, JDK einrichten, Gradle einrichten, Build (`./gradlew assemble`), Tests (`./gradlew test`), End-to-End-Tests (`./gradlew e2eTest`), Mutation Tests (`./gradlew pitest`), Upload von `build/reports` als Artifact `build-reports`.
  - `.github/workflows/coverage-history.yml`: Bei Push auf `main` wird die Branch Coverage gemessen und der Verlauf auf GitHub Pages veröffentlicht.
  - `.github/workflows/release.yml`: Läuft nur bei Tags `v*` (siehe `RELEASE.md`).
- **Lokal:** Windows, VS Code, Gradle Wrapper

### Entscheid zu weiteren Testwerkzeugen

- **ApprovalTests** wurde als zusätzliches Testframework gewählt. Es passt zur E2E-Aufgabe, weil es die komplette Spielausgabe absichert.
- **jqwik** wurde geprüft und nicht eingesetzt: Ab Version 1.10 enthalten die Release-Notes eine Klausel gegen die Verwendung mit KI-Werkzeugen, und die Version basiert auf JUnit Platform 1.x, während das Projekt JUnit 6 verwendet.

## 7. Testfallbeschreibungen (IST)

### 7.1 Unit- und Integrationstests

Alle Testklassen liegen unter `src/test/java/ch/bbw/m450/tictactoe/`. Die Boards werden zeilenweise gelesen, Zeilen sind durch Leerzeichen getrennt.

| IDs | Ziel | Testklasse und Methode | Prüft | Erwartung |
|---|---|---|---|---|
| TC-01 bis TC-08 | TZ-01 | `TicTacToeMainTest.detectsWinsForX` | je ein Board für alle 8 Gewinnlinien von X | `isWin(board, CROSS)` ist `true` |
| TC-09 bis TC-11 | TZ-02 | `TicTacToeMainTest.detectsWinsForO` | Zeile oben, Spalte links, Diagonale für O | `isWin(board, CIRCLE)` ist `true` |
| TC-12 bis TC-14 | TZ-03 | `TicTacToeMainTest.detectsNoWinner` | leeres Board (`... ... ...`), Unentschieden (`XOX OXO OXO`), unvollständig (`XO. OX. ...`) | `isWin` für beide Spieler `false` |
| TC-15, TC-16 | TZ-05 | `StoneTest.opponentIsTheOtherColor` | `CROSS` und `CIRCLE` | `opponent()` liefert die andere Farbe |
| TC-17 bis TC-19 | TZ-05 | `GreedyPlayerTest` | leeres Board, belegte Felder, volles Board | Feld 0, erstes freies Feld, `IllegalStateException` (`cannot play at all`) |
| TC-20 bis TC-22 | TZ-04 | `TicTacToeMainPlayTest` | Spiele mit festen Zügen (`ScriptedPlayer`) | Sieg X, Sieg O, Unentschieden (`null`) |
| TC-23 bis TC-26 | TZ-04 | `TicTacToeMainPlayTest` | gleicher Spieler zweimal, Zug auf -1 und 9, Zug auf belegtes Feld | `IllegalArgumentException` (`players must differ`), `IllegalStateException` (`cannot play to position ...`) |
| TC-27 bis TC-30 | TZ-05 | `HumanPlayerTest` | Eingabe `4`, Prompt-Text, Eingabe `abc`, mehrere Züge aus demselben Eingabestrom | Rückgabe 4, Prompt für die Farbe, `NumberFormatException`, Züge 4 und 2 |
| TC-31 bis TC-33 | TZ-05 | `MinimaxPlayerTest.takesTheWinningMove` | drei Boards mit Gewinnzug | Spieler wählt den Gewinnzug |
| TC-34, TC-35 | TZ-05 | `MinimaxPlayerTest.blocksTheOpponentsWinningMove` | zwei Boards mit Drohung des Gegners | Spieler blockt das Feld |
| TC-36 bis TC-38 | TZ-05 | `MinimaxPlayerTest` | Board bleibt unverändert, volles Board, zwei Minimax-Spieler | unverändertes Board, `IllegalStateException`, Unentschieden |
| TC-39, TC-40 | TZ-05 | `MinimaxPlayerTest` | Minimax gegen `GreedyPlayer` als X und als O | Minimax gewinnt |
| TC-41 | TZ-06 | `GameOutputApprovalTest` | komplette Ausgabe von Greedy (X) gegen Minimax (O) | Ausgabe entspricht der genehmigten Datei (Sieg O) |

### 7.2 End-to-End-Tests mit erwartetem und tatsächlichem Verhalten

Alle E2E-Tests liegen unter `src/test/java/ch/bbw/m450/tictactoe/e2e/` und rufen `TicTacToeMain.main` mit einer simulierten Standardeingabe auf. Der Mensch spielt X, der `GreedyPlayer` spielt O und wählt immer das erste freie Feld. Die Spalte «Ergebnis» beschreibt, was der Test festhält.

| ID | Ziel | Eingabe | Erwartetes Verhalten (Soll) | Tatsächliches Verhalten (Ist) | Ergebnis |
|---|---|---|---|---|---|
| E2E-01 | TZ-06 | `4`, `2`, `6` | Letzte Zeile `...and the winner is: CROSS` | wie Soll | bestanden |
| E2E-02 | TZ-06 | `3`, `4`, `8` | Letzte Zeile `...and the winner is: CIRCLE` | wie Soll | bestanden |
| E2E-03 | TZ-06 | `1`, `3`, `4`, `6`, `8` | Letzte Zeile `it's a draw!` | wie Soll | bestanden |
| E2E-04 | TZ-07 | `abc` | verständliche Meldung, erneute Eingabe | Abbruch mit `NumberFormatException` | Abweichung F-02 |
| E2E-05 | TZ-07 | leere Zeile | verständliche Meldung, erneute Eingabe | Abbruch mit `NumberFormatException` | Abweichung F-02 |
| E2E-06 | TZ-07 | `4.0` | verständliche Meldung, erneute Eingabe | Abbruch mit `NumberFormatException` | Abweichung F-02 |
| E2E-07 | TZ-07 | ` 4` (führendes Leerzeichen) | Eingabe wird akzeptiert oder verständlich abgelehnt | Abbruch mit `NumberFormatException` | Abweichung F-02 |
| E2E-08 | TZ-07 | `99999999999` | verständliche Meldung, erneute Eingabe | Abbruch mit `NumberFormatException` | Abweichung F-02 |
| E2E-09 | TZ-07 | `9` | Meldung «Feld ausserhalb», erneute Eingabe | Abbruch mit `IllegalStateException` (`cannot play to position 9`) | Abweichung F-03 |
| E2E-10 | TZ-07 | `-1` | Meldung «Feld ausserhalb», erneute Eingabe | Abbruch mit `IllegalStateException` (`cannot play to position -1`) | Abweichung F-03 |
| E2E-11 | TZ-07 | `4`, `4` | Meldung «Feld belegt», erneute Eingabe | Abbruch mit `IllegalStateException` (`cannot play to position 4`) | Abweichung F-03 |
| E2E-12 | TZ-08 | Zeile mit 5 000 000 Ziffern | rasche Ablehnung mit kurzer Meldung (Timeout 10 s) | Ablehnung mit `NumberFormatException` in rund 0.7 s, Meldung enthält die ganze Eingabe | bestanden (Timeout), Abweichung F-04 |
| E2E-13 | TZ-08 | `MinimaxPlayer` auf leerem Board | erster Zug innerhalb von 5 s | rund 20 bis 80 ms (gemessen) | bestanden |
| E2E-14 | TZ-08 | keine Eingabe (leerer Eingabestrom) | Programm endet, wartet nicht endlos (Timeout 5 s) | Abbruch mit `NoSuchElementException`, endet sofort | bestanden, Abweichung F-03 |

Die Tests E2E-04 bis E2E-11 und E2E-14 halten das Ist-Verhalten fest. Sie sind grün, solange sich das Verhalten nicht ändert. Die Abweichung vom Soll steht als Fund in Abschnitt 8.

## 8. Gefundene Fehler und Beobachtungen

| ID | Beschreibung | Gefunden mit | Status |
|---|---|---|---|
| F-01 | `HumanPlayer` erzeugt bei jedem Zug einen neuen `Scanner` auf der Standardeingabe. Bei Eingabe über Pipe oder Datei liest der erste Scanner alle Zeilen in seinen Puffer. Der zweite Zug findet nichts mehr und das Spiel bricht nach dem ersten Zug mit `NoSuchElementException: No line found` ab. | Pipe-Eingabe `"4","2","6"` an `java -jar tictactest-1.0.0.jar` | **behoben** in Version 1.0.1, test-first: roter Test (Commit `6d6e47e`), Fix (Commit `53500a6`) |
| F-02 | Text, Dezimalzahlen, Zahlen mit Leerzeichen, leere Zeilen und zu grosse Zahlen beenden das Spiel mit `NumberFormatException`, statt eine Meldung anzuzeigen. | E2E-04 bis E2E-08 | offen, bewusst nicht behoben: Der Originalcode soll nicht wesentlich geändert werden |
| F-03 | Eine Position ausserhalb von 0 bis 8, ein belegtes Feld oder fehlende Eingabe beenden das Spiel mit einer Exception, statt erneut zu fragen. | E2E-09 bis E2E-11, E2E-14 | offen, wie F-02 |
| F-04 | Die Fehlermeldung bei einer ungültigen Zahl enthält die komplette Eingabe. Bei einer Eingabe von 5 MB entsteht rund 5 MB Ausgabe (Log-Flooding). | E2E-12 | offen |
| F-05 | Beobachtung: Nicht-ASCII-Ziffern (zum Beispiel die arabische Ziffer für 4) sowie `+4` und `04` werden als gültige Zahl akzeptiert. Das ist das Verhalten von `Integer.parseInt`. Die Beobachtung ist nicht automatisiert getestet. Ebenfalls Beobachtung: Der Prompt enthielt einen Tippfehler («where to to put»), den der Test festhielt. Er wurde mit dem Hotfix 1.7.1 behoben (Test zuerst geändert und rot, dann die Korrektur, siehe `docs/deployment.md`, Fall 4). | manuelle Prüfung | Tippfehler behoben (1.7.1), Rest offen, kosmetisch |
| F-06 | Risiko: Eine Eingabe ohne Zeilenende und ohne Ende des Stroms füllt den Speicher, weil `Scanner.nextLine` die Zeile unbegrenzt puffert. Das ist nicht automatisiert getestet, weil der Test den Speicher des Test-Prozesses füllen würde. | Überlegung zum Verhalten von `Scanner`, nicht gemessen | offen |

## 9. Testplan und Zuständigkeiten (IST)

- **Zuständig:** Kajinth für alle Tests, Dominik Berner für die Bewertung.
- **Durchführung:** Bei jedem Commit lokal und bei jedem Push in der CI. Vor jedem Release zusätzlich der manuelle Test des veröffentlichten JAR.
- **Änderungsprozess:** Änderungen entstehen auf Feature-Branches und werden direkt nach `main` gemergt. Ein formaler Review per Pull Request findet nicht statt. Fehler werden nach Möglichkeit test-first behoben (zuerst der fehlschlagende Test, dann der Fix).

## 10. Bekannte Lücken und offene Risiken (IST)

- Die offenen Funde F-02 bis F-06 sind nicht behoben. Das Spiel bricht bei ungültigen Eingaben ab, statt zu antworten.
- Die JaCoCo-Messung enthält die E2E-Tests nicht. `main` und der Standardkonstruktor von `TicTacToeMain` gelten deshalb als nicht abgedeckt.
- PIT meldet zwei überlebende Mutanten im Package `ch.bbw.m450.tictactoe`. Sie sind nicht einzeln untersucht (Details im PIT-Report).
- Für Spieler O sind nur 3 von 8 Gewinnlinien getestet.
- Einige Tests prüfen mit `isTrue()` und `isFalse()` statt mit ausdrucksstärkeren Assertions.
- Es gibt keine Acceptance-Tests und keine automatisierten Tests des fertigen JAR. Das JAR wird nur manuell geprüft.

## 11. Tests pro Umgebung (SOLL ab Version 0.3)

Dieser und die folgenden Abschnitte beschreiben, wie getestet wird, wenn TicTacTest mit den Umgebungen dev, staging und prod betrieben wird. Die Umgebungen selbst, die Matrix und die Abläufe (Promotion, Hotfix, Rollback) stehen in [`docs/environments.md`](docs/environments.md) und werden hier nicht wiederholt. Die Entscheidungspunkte DP1 bis DP4 sind dort definiert. Der IST-Zustand der Abschnitte 1 bis 10 bleibt unverändert. Was zusätzlich erst geplant ist, steht mit dem Stand "geplant" in der Tabelle.

### 11.1 Teststufen und Testarten pro Umgebung

| Umgebung | Läuft dort | Läuft bewusst nicht dort, Begründung | Wer testet | Werkzeuge | Testdaten |
|---|---|---|---|---|---|
| lokal/dev | Unit- und Integrationstests, E2E-Tests (`e2eTest`), bei Bedarf Mutation Testing | Smoke- und Umgebungsprüfung: Es gibt keine echte Umgebung mit Netzwerk, nginx und systemd. Lasttest: Der Laptop sagt nichts über die Instanz aus. | Entwicklerin oder Entwickler, manuell vor dem Commit | Gradle, JUnit Jupiter, AssertJ, JUnit Pioneer, ApprovalTests, PIT | frei wählbar, in den Tests erzeugt (Boards, `ScriptedPlayer`, simulierte Standardeingabe) |
| CI (GitHub Actions) | Build, Unit-, Integrations- und E2E-Tests, Coverage-Regel, Mutation Testing, im Release-Workflow die Tests nochmals und der Bau des Artefakts | Tests gegen die echte Infrastruktur: Die CI-Umgebung ist kurzlebig und hat weder die Instanz noch die Security Group. | automatisch (Pipeline) | GitHub Actions, Gradle, JaCoCo, PIT | synthetisch, jede Ausführung beginnt in einer frischen Umgebung |
| staging | Smoke-Test, Umgebungsprüfung (`environmentTest`, 450-2), Abnahme, Validierung (Dogfooding, Beta-Test), Kapazitätstest, Rollback-Probe | Unit- und E2E-Tests: Sie sind in der CI schon für genau dieses Artefakt gelaufen. Eine Wiederholung auf staging brächte keine neue Aussage. Mutation Testing: prüft die Tests, nicht die Umgebung. | Pipeline (Smoke, Umgebungsprüfung), Menschen (Abnahme, Validierung) | `curl` und SSM in der Pipeline, JUnit (`environmentTest`), Abnahmeprotokoll, Lastwerkzeug (siehe 15) | nur synthetische Testdaten, keine echten Daten. Zustand darf zurückgesetzt werden. |
| prod | Smoke-Test nach jedem Deployment (nur lesend), Überwachung im Betrieb (K) | Lasttests, böswillige Eingaben, Umgebungsprüfungen mit Schreibzugriff, Abnahme, Experimente: Sie würden echte Spielerinnen und Spieler stören oder gefährden. | Pipeline (automatisch), im Betrieb der Betrieb | `curl` und SSM in der Pipeline | keine eigenen Testdaten (siehe unten) |

**Testdaten.** TicTacTest speichert heute keine Daten. Gäbe es Spielstände oder eine Rangliste:
- Auf **staging** dürfen keine echten Daten liegen (Datenschutz, und staging ist weniger streng abgesichert). Auch keine Kopie von prod ohne Anonymisierung. Es werden synthetische Testspiele erzeugt.
- Auf **prod** dürfen keine Testdaten entstehen: Ein Smoke-Test schreibt nichts. Ist ein schreibender Test unvermeidbar, nutzt er einen eigens gekennzeichneten Testbenutzer (`smoke-test`), der in der Rangliste nicht erscheint und danach gelöscht wird.

### 11.2 Fehler, die erst auf staging auffallen

Diese Fehler finden die Unit- und E2E-Tests in der CI nicht:

1. **Falsche oder fehlende Adresse der Web-Konsole in `config.js`.** Die E2E-Tests rufen `TicTacToeMain.main` direkt auf und gehen nie über den Browser. Auf staging lädt die Seite, aber das Terminal bleibt leer. Zugehörig: ein Frontend-Deployment, das `config.js` löscht.
2. **Ein Dienst oder ein Port ist nicht erreichbar.** Zum Beispiel fehlt Port 8080 in der Security Group, oder nginx reicht die WebSocket-Verbindung von ttyd nicht durch. Die CI kennt weder nginx noch ttyd noch die Security Group.
3. **Das Jar startet in der Zielumgebung nicht.** Zum Beispiel zeigt `Main-Class` im Manifest auf eine fehlende Klasse (Testfall v1.6.0 in `docs/deployment.md`). Die Tests rufen `main` direkt auf und merken das nicht. Zugehörig: eine andere Java-Version auf der Instanz (Corretto 25) als in der CI (Temurin 21).
4. **Speichermangel bei mehreren Partien.** Jede Verbindung startet eine eigene JVM, die Instanz hat 1 GB. Die CI testet immer nur eine Partie.
5. **Das Deployment selbst:** SSM-Agent offline, abgelaufene Zugangsdaten, falscher Symlink `current.jar`, `version.txt` ohne neue Version. Das Deployment wird erst auf der Zielumgebung geprüft.

### 11.3 Neue Testziele

| ID | Testziel | Stand |
|---|---|---|
| TZ-12 | Nach dem Deployment läuft die richtige Version, und das Jar lässt sich starten (Smoke-Test). | abgedeckt (Schritte `Verify backend version`, `Verify frontend version`, `Smoke test jar on instance` im Workflow `Deploy`) |
| TZ-13 | Die Umgebung erfüllt die Anforderungen aus der Umgebungsmatrix (Ports, Java-Version, ttyd-Version, erreichbare Adressen, Isolation von staging und prod). | abgedeckt: `environmentTest` mit TZ-U01 bis TZ-U07 (Abschnitt 17), läuft auf staging und prod |
| TZ-14 | Ein Release gelangt nur nach prod, wenn die Gates auf staging erfüllt sind und eine freigabeberechtigte Person zugestimmt hat. | abgedeckt: `promote.yml` und Environment `prod`, Nachweis Release 1.7.0 (`docs/deployment.md`) |
| TZ-15 | Eine frühere Version lässt sich zurückspielen, und der Betrieb läuft danach wieder (Rollback). | abgedeckt: auf staging (Nachweis in `docs/deployment.md`) und auf prod (Rollback 1.8.1 → 1.7.0, `Deploy` #8) |
| TZ-16 | Die Applikation lässt sich von den Nutzenden bedienen und erfüllt ihren Zweck (Validierung und Abnahme). | geplant, manuell (Abschnitt 13) |
| TZ-17 | Prod erträgt die geforderte Zahl gleichzeitiger Partien (Kapazität). | nur konzeptionell (Abschnitt 15) |
| TZ-18 | Ein abgelehnter Release gelangt nicht nach prod, auch nicht über ein manuelles Re-Deployment. | abgedeckt: `Promote` #2 und `Deploy` #7 mit Version 1.8.0 scheiterten im Gate, auch nach erteilter Freigabe (`docs/deployment.md`, Fall 2) |

## 12. Quality Gates

Ein Gate legt fest, was erfüllt sein muss, damit ein Release in die nächste Stufe darf. Die Entscheidungspunkte (DP) und der Ablauf stehen in `docs/environments.md`, Abschnitt "Mein Ablauf". Die Spalte "Umsetzung in der Pipeline" nennt, wo das Gate seit Auftrag 324-3 umgesetzt ist (Workflows in `.github/workflows/`, Skripte in `scripts/`).

**Regeln für alle Gates:** Ein nicht erfülltes automatisches Kriterium stoppt den Übergang (die Pipeline wird rot, es gibt kein Weiterschalten von Hand). Die Kriterien G1.1 bis G1.4, G2.1, G2.3 und G3.x kennen keine Ausnahme. Eine Ausnahme bei menschlichen Kriterien (G1.5, G4.2, G4.3) darf bei einem Team der Product Owner gemeinsam mit der Release-Verantwortlichen bewilligen. Sie wird mit Begründung im Release-Issue festgehalten. Bei einer Einzelperson gibt es keine zweite Person, deshalb keine Ausnahme (siehe Abschnitt 13).

| Gate | Übergang | Kriterium (überprüfbar) | Testziel | Prüft | Automatisch oder Mensch, Begründung | Wo dokumentiert | Bei Nichterfüllung | Umsetzung in der Pipeline |
|---|---|---|---|---|---|---|---|---|
| G1.1 | Commit → `main` (DP1) | `./gradlew assemble` läuft ohne Fehler. | TZ-10 | Pipeline | automatisch | Actions-Lauf "Run Tests" | Pull Request nicht mergen. Keine Ausnahme. | Workflow `Run Tests` (bei Pull Request und Push auf `main`). |
| G1.2 | Commit → `main` | `./gradlew test`: 0 fehlgeschlagene Tests. | TZ-01 bis TZ-05, TZ-09 | Pipeline | automatisch | Actions-Lauf, Report `build-reports` | wie G1.1 | Workflow `Run Tests`. |
| G1.3 | Commit → `main` | `./gradlew e2eTest`: 0 fehlgeschlagene Tests. | TZ-06 bis TZ-08 | Pipeline | automatisch | Actions-Lauf | wie G1.1 | Workflow `Run Tests` und nochmals im Release (`release.yml`). |
| G1.4 | Commit → `main` | Branch Coverage ≥ 90 % (JaCoCo-Regel, Ist 100 %). | TZ-10 | Pipeline | automatisch | JaCoCo-Report | Build rot. Keine Ausnahme. | JaCoCo-Regel im Gradle-Build, der Build wird bei Unterschreitung rot. |
| G1.5 | Commit → `main` | Pull Request wurde von einer zweiten Person gelesen und freigegeben (bei einer Einzelperson: Selbst-Review mit Checkliste, siehe 13). | – | Reviewerin oder Reviewer | Mensch: Ob eine Änderung verständlich ist und das Richtige tut, lässt sich nicht automatisch prüfen. | Pull Request | Änderung nachbessern. Ausnahme für Hotfix: Review innerhalb eines Arbeitstags nachholen. | nicht automatisiert: Pull Request mit Selbst-Review (Einzelperson). |
| G2.1 | `main` → Release (DP2) | Alle Tests (`test`, `e2eTest`) laufen auf dem getaggten Commit im Release-Workflow grün. | TZ-11 | Pipeline | automatisch | Actions-Lauf "Release" | Kein Release wird erstellt. Keine Ausnahme. | `release.yml`: Tests laufen vor dem Bau des Releases. Schlagen sie fehl, entsteht kein Release. |
| G2.2 | `main` → Release | Mutation Coverage (PIT) ≥ 90 % (Ist 98 %), gemessen mit `./gradlew pitest` vor dem Tag. | TZ-01 bis TZ-05 | Entwicklerin oder Entwickler | halbautomatisch: PIT läuft lokal, weil es heute nicht in der CI läuft. Der Schwellenwert ist heute nicht erzwungen (Lücke, siehe 10). | PIT-Report, Vermerk im Release-Issue | Tag nicht setzen, Tests ergänzen. | nicht in der Pipeline, PIT läuft lokal. |
| G2.3 | `main` → Release | Der Tag heisst `vMAJOR.MINOR.PATCH` und liegt auf `main` (bei Hotfix auf `hotfix/*`). | TZ-11 | Pipeline (Release-Workflow) | automatisch | Actions-Lauf | Release bricht ab. Keine Ausnahme. | `release.yml`: Der Tag muss auf `main` liegen oder auf `origin/hotfix/*`, sonst bricht der Workflow ab. |
| G2.4 | `main` → Release | `CHANGELOG.md` hat einen Eintrag für die Version. Der Inhalt beschreibt die Änderungen richtig. | – | Person, die den Tag setzt | Mensch (Inhalt): Ob ein Text die Änderung richtig beschreibt, kann keine Pipeline beurteilen. Das Vorhandensein prüft die Pipeline (Release-Notes). | `CHANGELOG.md`, Release-Notes | Tag nicht setzen. | `release.yml`: Release-Notes aus `CHANGELOG.md`. Der Inhalt wird von Hand geprüft. |
| G2.5 | `main` → Release | `tictactest-<Version>.jar` und `tictactest-frontend-<Version>.zip` hängen am Release. | TZ-11 | Pipeline | automatisch | GitHub-Release | Release unvollständig, nicht verwenden, neue Version. | `release.yml`: Jar und Frontend-Zip werden am Release veröffentlicht. |
| G3.1 | Release → staging (DP3) | Workflow `Deploy` ist grün: AWS-Zugangsdaten gültig, SSM-Befehl erfolgreich. | TZ-12 | Pipeline | automatisch | Actions-Lauf "Deploy" | staging nicht weiter, Ursache beheben, Workflow wiederholen. | `deploy.yml` (Aufruf aus `release.yml`, `environment: staging`): Schritt `Check AWS credentials`, danach SSM-Befehl. |
| G3.2 | Release → staging | `version.txt` meldet innerhalb von 2 Minuten die Version (Backend), `frontend-version.txt` innerhalb von 1 Minute (Frontend). Nur die deployten Teile werden geprüft. | TZ-12 | Pipeline | automatisch | Actions-Lauf | wie G3.1 | `deploy.yml`: Schritte `Verify backend version` und Frontend-Prüfung, nur für die deployten Teile (`scripts/detect-changes.sh`). |
| G3.3 | Release → staging | Smoke-Test: Das Jar startet (keine `ClassNotFoundException`, `Invalid or corrupt jarfile` und Ähnliches). | TZ-12 | Pipeline | automatisch | Actions-Lauf | Release als abgelehnt markieren, Rollback auf die vorherige Version. | `deploy.yml`: Schritt `Smoke test jar on instance` (`scripts/smoke-jar.sh`). |
| G3.4 | Release → staging | `environmentTest` (450-2) gegen staging: 0 fehlgeschlagene Tests. | TZ-13 | Pipeline | automatisch | Actions-Lauf, Testreport | Promotion gesperrt. Ursache beheben. | `deploy.yml`: Schritt `Environment tests` (`./gradlew environmentTest`, `TARGET_ENV=staging`), Report als Artefakt. |
| G4.1 | staging → prod (DP4) | G3.1 bis G3.4 sind für genau diese Version erfüllt, und staging läuft mit dieser Version. | TZ-12, TZ-13 | Pipeline | automatisch | Actions-Lauf | Promotion gesperrt. | `promote.yml`, Job `gates` (`environment: staging`): Staging wird auf genau diese Version gebracht (Änderungserkennung gegen die laufende Version), Smoke-Tests (`scripts/smoke-http.sh`) und `environmentTest`. Der Job `prod` braucht `gates`. |
| G4.2 | staging → prod | Abnahmeprotokoll der Version ist "bestanden", ohne offene Prüfpunkte. | TZ-16 | Product Owner | Mensch: Abnahme ist eine Validierung ("bauen wir das Richtige?") und braucht ein Urteil über Nutzen und Bedienbarkeit. | `docs/abnahme/<Version>.md` (450-2) | Release wird abgelehnt (Abschnitt 13). Ausnahme: gemeinsam Product Owner und Reviewerin, mit Begründung. | `scripts/check-approval.sh`: liest `docs/abnahme/<Version>.md` von `origin/main`, verlangt die Zeile `Freigabeentscheid: freigegeben`. |
| G4.3 | staging → prod | Zur Version gibt es keinen offenen Fehler der Klassen kritisch oder hoch. | TZ-04, TZ-07, TZ-12 | Testerin oder Tester | Mensch: Die Einstufung eines Fehlers braucht Urteil. | Fehlerliste (GitHub Issues mit Label) | Promotion gesperrt. Mittlere und geringe Fehler erlaubt (siehe unten). | nicht automatisiert: Bestätigung im Abnahmeprotokoll (bekannte Fehler und Einstufung). |
| G4.4 | staging → prod | Eine freigabeberechtigte Person, die den Release weder erstellt noch abgenommen hat, gibt im GitHub Environment `prod` frei (Vier-Augen-Prinzip). | TZ-14 | Required Reviewer | Mensch: Verantwortung für prod bleibt bei einer Person. | GitHub Deployment-Review | Kein Deployment. Keine Ausnahme. | GitHub Environment `prod` mit Required Reviewer. Der Job `prod / deploy` wartet auf "Review deployments". |
| G4.5 | staging → prod | Die Version ist nicht als abgelehnt markiert. | TZ-18 | Pipeline | automatisch | Actions-Lauf | Deployment bricht ab. Keine Ausnahme. | `scripts/check-approval.sh`: `Freigabeentscheid: abgelehnt` oder fehlendes Protokoll stoppt den Workflow. Gilt auch für das manuelle `Deploy` nach prod. |
| G4.6 | staging → prod | Die Abnahme ist höchstens 5 Arbeitstage alt, und seit der Abnahme lief auf staging keine andere Version. | TZ-14 | Pipeline und Reviewerin | automatisch (Alter, Version) | Actions-Lauf, Abnahmeprotokoll | Abnahme wiederholen. | `scripts/check-approval.sh` (Modus `detect`): `Datum:` höchstens 5 Tage alt. Staging läuft im Job `gates` immer mit genau dieser Version. |
| G5.1 | Hotfix → prod | Tests auf dem Hotfix-Branch grün, Smoke-Test und Umgebungsprüfung auf staging grün, Freigabe wie G4.4. Die Abnahme durch den Product Owner entfällt und wird innerhalb eines Arbeitstags nachgeholt. | TZ-12, TZ-13, TZ-14 | Pipeline, Required Reviewer | automatisch und Mensch (Freigabe) | Actions-Lauf, Review | Hotfix nicht nach prod. | `release.yml` erlaubt Tags auf `hotfix/*` (Release nicht als "Latest" markiert), danach derselbe Weg: staging, Protokoll (verkürzt) auf `main`, `promote.yml`, Freigabe. |

### Fehlerklassifikation

| Klasse | Bedeutung | Beispiel aus TicTacTest | Freigabe nach prod |
|---|---|---|---|
| kritisch | Das Spiel lässt sich nicht starten oder nicht erreichen, oder es geht etwas verloren. | Das Jar startet nicht (`Main-Class` fehlt, v1.6.0). Die Web-Konsole ist nicht erreichbar. | verhindert die Freigabe |
| hoch | Eine Kernfunktion arbeitet falsch, oder das Spiel bricht bei gültiger Nutzung ab. | `isWin` meldet einen falschen Gewinner. Das Spiel bricht bei einem gültigen Zug ab (so wie F-01 vor der Korrektur). | verhindert die Freigabe |
| mittel | Falsche oder fehlende Reaktion bei ungültiger Eingabe, eine Funktion ist eingeschränkt. | Eine Eingabe wie `abc` beendet das Spiel mit `NumberFormatException` (F-02, F-03, heute offen und als bewusst offen geführt). | erlaubt, wenn als bekannter Fehler (Known Issue) mit Begründung im Release vermerkt |
| gering | Kosmetik oder Verhalten ohne Wirkung auf die Nutzung. | Nicht-ASCII-Ziffern werden als Zahl akzeptiert (F-05). | erlaubt |

Regel: Kritische und hohe Fehler verhindern die Freigabe nach prod. Mittlere Fehler brauchen einen Eintrag als Known Issue und die Zustimmung des Product Owners. Geringe Fehler sind erlaubt.

## 13. Freigabe nach prod

### 13.1 Rollen im Team

Gedacht ist ein Team von fünf bis acht Personen mit echten Spielerinnen und Spielern.

| Rolle | Aufgabe bei der Promotion nach prod |
|---|---|
| Entwicklerin oder Entwickler | baut und testet, erstellt den Release (Tag), behebt Fehler |
| Testerin oder Tester | führt die Tests auf staging durch, stuft Fehler ein, pflegt die Fehlerliste |
| Product Owner | nimmt auf staging ab (Abnahmeprotokoll), entscheidet über mittlere Fehler und Ausnahmen |
| Betrieb (Release-Verantwortliche) | gibt als Required Reviewer die Promotion frei, löst den Rollback aus, überwacht prod |
| Beta-Testerinnen und -Tester | spielen auf staging und geben Rückmeldung |

### 13.2 Verifikation oder Validierung

| Kriterium (Gate staging → prod) | Verifikation oder Validierung | Wer prüft |
|---|---|---|
| G4.1 (Smoke-Test, Umgebungsprüfung, Deployment auf staging) | Verifikation: Erfüllt die Umgebung die festgelegten Anforderungen? | Pipeline |
| G4.2 (Abnahme) | Validierung: Hilft das Spiel den Nutzenden, und lässt es sich so bedienen, wie gedacht? | Product Owner |
| G4.3 (keine kritischen oder hohen Fehler) | beides: Funde aus Tests sind Verifikation, Funde aus der Nutzung Validierung | Testerinnen und Tester |
| G4.4 (Freigabe) | weder noch: Es ist die Entscheidung auf Grundlage der Ergebnisse | Required Reviewer |
| G4.5, G4.6 (nicht abgelehnt, Frist) | Verifikation: Regeln des Prozesses | Pipeline |

### 13.3 Validierung auf staging

| Validierung | Wer führt sie durch | Wie lange | Rückmeldung |
|---|---|---|---|
| Dogfooding: interne Belegschaft spielt die neue Version | interne Teammitglieder, jede Person mindestens 10 Partien | ca. 30 Minuten pro Person, zwei Tage | kurzer Fragebogen und ein Kanal für Fehler |
| Beta-Test: ausgewählte Spielerinnen und Spieler | 5 bis 10 externe Personen | eine Woche | Fragebogen (Bedienung verständlich? Ist der Computergegner zu stark oder zu schwach?), Rückmeldung im Fehlerkanal |
| Abnahme (UAT): Product Owner prüft neue Funktionen anhand der Anforderungen | Product Owner | ca. 1 Stunde | Abnahmeprotokoll (`docs/abnahme/<Version>.md`) mit "bestanden" oder "abgelehnt" |

Die Rückmeldungen laufen als GitHub Issues mit Label (Fehlerklasse) in die Fehlerliste, die Tester pflegen. Der Product Owner fasst sie im Abnahmeprotokoll zusammen.

### 13.4 Freigabe

- **Wer gibt nach prod frei?** Eine Person mit der Rolle Betrieb, als Required Reviewer im GitHub Environment `prod` eingetragen.
- **Darf die Person, die den Release erstellt oder abgenommen hat, auch freigeben?** Nein (Vier-Augen-Prinzip). In GitHub: "Prevent self-review" im Environment `prod`. Die Person, die den Tag gesetzt hat, und die Person, die abgenommen hat, dürfen nicht selbst freigeben.
- **Konflikt: Die Verifikation ist grün, aber die Beta-Testerinnen und -Tester finden die Bedienung verwirrend. Darf der Release nach prod? Wer entscheidet?** Das hängt von der Einstufung ab. Können die Testenden ein Spiel ohne Hilfe nicht starten, gilt das als hoher Fehler (verhindert die Freigabe). Ist es eine Verständnisfrage ohne Wirkung auf die Nutzung, gilt es als mittlerer Fehler (erlaubt als Known Issue). Die Einstufung nimmt die Testerin oder der Tester vor, die Entscheidung über Ausnahmen trifft der Product Owner, die Freigabe gibt der Betrieb.
- **Meine Realität als Einzelperson:** Ich kann Rollen nur nacheinander einnehmen. Ich entwickle, nehme ab und gebe frei. Das ist nur teilweise umsetzbar: Die Gates der Pipeline (G1 bis G4.1, G4.5, G4.6) laufen unabhängig von mir. Die Freigabe im Environment `prod` gebe ich mir selbst (GitHub erlaubt das nur, wenn "Prevent self-review" aus ist). Es geht verloren: der Blick einer zweiten Person auf Fehler, die ich selbst nicht sehe, und das Vier-Augen-Prinzip. Ich gehe damit um, indem ich (a) Abnahme und Freigabe zeitlich trenne (mindestens eine Stunde Pause und die Abnahme-Checkliste neu lesen), (b) die Review-Partnerin oder den Review-Partner aus der Klasse bitte, den Pull Request oder das Abnahmeprotokoll anzusehen, und (c) die Kriterien so streng wie möglich automatisiere.
- **Worauf stützt sich die Freigabe?** Auf die Gate-Ergebnisse (Actions-Läufe G1 bis G3), das Abnahmeprotokoll der Version, die Fehlerliste (keine kritischen oder hohen Fehler) und die Rückmeldungen aus der Validierung.
- **Wie lange gilt die Freigabe?** Für genau diese Version und höchstens fünf Arbeitstage. Vergeht mehr Zeit oder läuft auf staging inzwischen eine andere Version, ist die Abnahme zu wiederholen (G4.6).
- **Abgelehnter Release (Szenario B):** Ein Release, der auf staging durchfällt, wird als abgelehnt markiert (GitHub-Release als Pre-Release und mit "[ABGELEHNT]" im Titel). Seine Versionsnummer bleibt belegt, eine Korrektur bekommt eine neue Version. Damit er nie nach prod gelangt, auch nicht über ein manuelles Re-Deployment: (1) Der Deployment-Workflow für prod prüft, ob die Version als abgelehnt markiert ist, und bricht dann ab (G4.5). (2) Das Deployment nach prod verlangt die Freigabe im Environment `prod`, bei der die Reviewerin die Version sieht. (3) Der Rollback darf nur auf freigegebene Versionen zielen (Abschnitt 14).

## 14. Rollback

- **Gelten dieselben Bedingungen wie für eine Promotion?** Nein, sie sind leichter, weil der Zustand schon einmal auf prod lief. Es gelten nur G4.4 (Freigabe) in verkürzter Form und G4.5 (nicht abgelehnt). Abnahme und Gate G3 entfallen, weil die Version schon freigegeben war.
- **Wer darf auslösen, braucht es eine Freigabe?** Die Person mit der Rolle Betrieb. Bei einem Notfall (kritischer Fehler auf prod) darf eine einzelne berechtigte Person den Rollback ohne zweite Freigabe auslösen. Das Environment `prod` verlangt die Freigabe auch hier. Die Reviewerin soll in diesem Fall innerhalb von Minuten reagieren, und die Auslöserin darf sich selbst freigeben. Die Begründung und der Zeitpunkt werden danach im Release-Issue festgehalten.
- **Auf welche Versionen darf zurückgesetzt werden?** Nur auf Versionen, die schon einmal auf prod gelaufen sind und als freigegeben gelten. Nicht auf abgelehnte Releases (Szenario B in `docs/environments.md`) und nicht auf Versionen, bei denen sich das Datenformat gegenüber der aktuellen unterscheidet.
- **Wie wird nach einem Rollback geprüft, dass prod wieder funktioniert?** (1) `version.txt` und `frontend-version.txt` melden die Zielversion. (2) Der Smoke-Test ist grün (Jar startet). (3) Die lesende Umgebungsprüfung gegen prod ist grün. (4) Eine Partie lässt sich im Browser starten und beenden. (5) Beobachtung für 15 Minuten ohne neue Fehlermeldung. Das Ergebnis steht im Release-Issue.

## 15. Kapazität (theoretisch)

Es wird kein Lasttest durchgeführt.

1. **Anforderung (prod):** Mindestens 10 gleichzeitige Partien, bei denen die Ausgabe des ersten Spielzugs (Prompt) nach dem Verbindungsaufbau für mindestens 95 % der Verbindungen innerhalb von 3 Sekunden erscheint und keine Partie abbricht. Begründung: Ein Spiel dauert wenige Minuten, bei 10 gleichzeitig Spielenden bleibt eine Reserve gegenüber der Schätzung unten. Die Zahl 10 ist eine Annahme, in einem echten Projekt kommt sie aus einer Schätzung der Nutzerzahl.
2. **Abschätzung:** Jede Verbindung startet eine eigene JVM mit rund 47 MB (gemessen, `docs/webkonsole.md`). Die Instanz hat 1 GB. Nach Betriebssystem, nginx und ttyd bleiben rund 600 bis 700 MB. Daraus folgt: etwa 12 bis 14 Partien gleichzeitig, mit Sicherheitsmarge 12. Die Anforderung von 10 ist damit knapp erfüllt. Für die Abschätzung braucht es den Speicherbedarf einer JVM (aus `ps` oder `free -m` auf der Instanz, gemessen mit einer Partie), den freien Speicher ohne Spiele und die Instanzgrösse.
3. **Lasttest planen:**
   - **Umgebung:** staging, mit gleicher Instanzgrösse wie prod. Nicht auf prod: Der Test würde echte Spielerinnen und Spieler verdrängen und könnte den Dienst zum Absturz bringen.
   - **Werkzeug:** k6 (unterstützt WebSockets, die ttyd braucht). Alternativen: Gatling, Locust mit WebSocket-Client.
   - **Szenario:** Die Zahl der Verbindungen steigt in 2 Minuten von 1 auf 20, jede Verbindung spielt eine Partie (alle zwei Sekunden ein Zug) und hält sie 5 Minuten offen.
   - **Gemessen:** Zeit bis zum ersten Prompt (95. Perzentil), Anteil abgebrochener Verbindungen, Speichernutzung der Instanz (`free -m` über SSM) und Neustarts durch den Out-of-Memory-Killer.
   - **Bestanden:** 10 gleichzeitige Partien mit 95. Perzentil ≤ 3 s, 0 Abbrüche und höchstens 85 % belegter Speicher. **Abbruch:** der Out-of-Memory-Killer beendet einen Prozess, oder mehr als 5 % der Verbindungen schlagen fehl.
4. **Aussagekraft:** Ist staging gleich gross wie prod (gleicher Instanztyp, gleiche Konfiguration), sagt der Test viel aus. Ist staging kleiner, lassen sich die Zahlen nur grob umrechnen und der Test gilt nur als Hinweis. Auch mit gleicher Grösse unterscheidet sich das Verhalten der echten Nutzenden (Zeit zwischen den Zügen, Verbindungsabbrüche).
5. **Verhalten bei Überlast:** Ohne Schutz würde bei zu vielen Verbindungen der Speicher knapp, der Out-of-Memory-Killer beendet einen Prozess (möglicherweise nginx oder eine laufende Partie), und alle spüren es. Wünschenswert: Neue Verbindungen werden abgelehnt oder mit der Meldung "zurzeit ausgelastet" abgewiesen, laufende Partien bleiben unberührt. Technisch möglich: Begrenzung der Clients von ttyd (`--max-clients`) und ein Speicherlimit je Prozess.

## 16. Abnahme-Testsuite (staging)

Die Abnahme prüft auf staging von Hand, ob das Spiel für Nutzende brauchbar ist (Validierung, siehe 13.2). Das Ergebnis steht in `docs/abnahme/<Version>.md`. Die Suite ist bewusst klein (rund zwei bis drei Minuten) und ergänzt die automatisierten Tests, ersetzt sie nicht.

| ID | Prüfschritt | Erwartet | Hinweis |
|---|---|---|---|
| AT-01 | Seite auf staging öffnen | roter Hinweis "STAGING" oben, Footer "Umgebung: staging" | teilweise automatisch (TZ-U02, TZ-U03) |
| AT-02 | Footer lesen | Backend- und Frontend-Version entsprechen dem Release | automatisch über Smoke-Test, hier Sichtprüfung |
| AT-03 | Einleitungstext lesen | Der Text nennt die Felder 0 bis 8 (links oben bis rechts unten) | nur von Hand: Ein Fehler im Text fällt keinem automatischen Test auf |
| AT-04 | Eingaben `4`, `2`, `6` | CROSS gewinnt | durch E2E-Tests schon abgedeckt, hier als Gesamtprobe im Browser |
| AT-05 | Eingaben `3`, `4`, `8` | CIRCLE gewinnt | wie AT-04 |
| AT-06 | Eingaben `1`, `3`, `4`, `6`, `8` | unentschieden | wie AT-04 |
| AT-07 | Nach Spielende Seite neu laden (F5) | ein neues Spiel startet | Bedienbarkeit |
| AT-08 | Browserfenster schmal ziehen | Konsole und Text bleiben lesbar | Bedienbarkeit |
| AT-09 | Eingabe `abc` | bekanntes Verhalten: Das Spiel bricht ab (F-02, mittel, Known Issue) | Bekannter Fehler darf nicht neu bewertet werden, nur bestätigt |

**Regeln.** Eine Version gilt als "freigegeben", wenn AT-01 bis AT-08 bestanden sind und AT-09 dem bekannten Verhalten entspricht. Das Protokoll hält fest: Version, Umgebung, Datum, testende Person, Dauer, Ergebnisse der automatisierten Gates mit Beleg, Ergebnis der Abnahmeschritte, bekannte Fehler und die Zeile `Freigabeentscheid: freigegeben` oder `abgelehnt` (mit Begründung). Die Pipeline liest diese Zeile (G4.2, G4.5). Ein Protokoll mit `abgelehnt` sperrt die Version dauerhaft für prod.

**Reflexion.**
- *Dauer:* Die Abnahme von 1.7.0 dauerte 2 Minuten 26 Sekunden. Das ist kurz genug, um sie bei jedem Release zu machen.
- *Was liesse sich automatisieren?* AT-04 bis AT-06 sind durch E2E-Tests schon abgedeckt, im Protokoll bleiben sie als Gesamtprobe. AT-01 und AT-02 sind mit TZ-U02 und dem Smoke-Test grösstenteils automatisch. Nicht automatisiert werden AT-03, AT-07 und AT-08: Sie brauchen ein Urteil über Verständlichkeit und Bedienbarkeit.
- *Wer sollte abnehmen?* Nicht die Person, die den Release gebaut hat, sondern der Product Owner oder eine Testerin (Rollen in 13.1). Als Einzelperson trenne ich Bau und Abnahme zeitlich und halte mich an die feste Checkliste.
- *Risiken von Tests auf prod:* Schreibende oder böswillige Eingaben würden echte Spielende stören, und ein Test wie das Öffnen von Port 22 senkt die Sicherheit der echten Umgebung. Auf prod laufen deshalb nur lesende Prüfungen (TZ-U04 bis TZ-U07).

## 17. Umgebungstests (`environmentTest`, 450-2)

Die Umgebungstests prüfen von aussen, ob eine laufende Umgebung die Anforderungen der Matrix erfüllt. Sie liegen im eigenen Source Set `src/environmentTest/java/ch/bbw/m450/tictactoe/environment/EnvironmentTest.java` und werden mit `./gradlew environmentTest` gestartet. Sie sind nicht Teil von `./gradlew test`. Das Ziel kommt aus `TARGET_ENV` (`staging` oder `prod`) und `TARGET_FRONTEND_URL`. Jeder Test hat ein Zeitlimit von 20 Sekunden, Tests, die nur für eine Umgebung gelten, werden in der anderen übersprungen.

| ID | Prüft | Gilt für | Zugehörige Anforderung |
|---|---|---|---|
| TZ-U01 | Das Frontend verwendet das Backend derselben Umgebung (keine fremde IP in `config.js`) | staging, prod | Isolation von staging und prod |
| TZ-U02 | `config.js` nennt die Umgebung, auf der sie liegt | staging, prod | Umgebung erkennbar |
| TZ-U03 | Der STAGING-Hinweis ist konfiguriert | nur staging | Umgebung erkennbar, niemand testet aus Versehen auf prod |
| TZ-U04 | Kein STAGING-Hinweis auf prod | nur prod | wie oben |
| TZ-U05 | Port 22 ist von aussen nicht erreichbar | nur prod | Zugriff: Deployment über SSM, kein offenes SSH |
| TZ-U06 | Der interne ttyd-Port 7682 ist von aussen nicht erreichbar | staging, prod | nur nginx ist öffentlich |
| TZ-U07 | Der Webserver gibt keine Versionsnummer preis (`Server`-Header, Fehlerseite) | nur prod | keine internen Informationen auf prod |

**Wo laufen sie?** In der Pipeline nach jedem Deployment: auf staging im Workflow `Deploy` (G3.4), auf prod nach der Freigabe im selben Workflow. Zusätzlich lassen sie sich lokal gegen eine Umgebung starten.

**Nachweis, dass ein Verstoss erkannt wird.** Port 22 wurde auf der prod-Security-Group kurz für `0.0.0.0/0` geöffnet. Der lokale Lauf mit `TARGET_ENV=prod` schlug bei TZ-U05 fehl (`BUILD FAILED`, alle anderen Tests PASSED). Nach dem Entfernen der Regel war der Lauf wieder grün. Beleg: `docs/nachweise/verstoss-tz-u05.txt`.

**Anforderungen, die von aussen nicht prüfbar sind.** Die Java-Version auf der Instanz, die Version von ttyd, die Instanzgrösse und das Instance Profile lassen sich über das Netzwerk nicht sehen. Sie sind durch die OpenTofu-Konfiguration und das `user_data`-Skript festgelegt (Code als Beleg) und werden indirekt geprüft: Der Schritt `Smoke test jar on instance` führt das Jar per SSM mit der installierten Java-Version aus. Eine direkte Prüfung bräuchte einen Befehl auf der Instanz (SSM) und wäre ein eigener Testtyp.

## Versionshistorie

| Version | Datum | Änderung |
|---|---|---|
| 0.1 | 2026-10-09 | Erste Fassung, IST-Zustand |
| 0.2 | 2026-10-19 | Neue Tests (Spielablauf, Spieler, Minimax, Pioneer, Approval, E2E), erzwungene Coverage-Regel, PIT, Release-Prozess, E2E-Testfälle mit Soll und Ist, gefundene Fehler, aktuelle Messwerte |
| 0.3 | 2026-12-13 | Neue Abschnitte 11 bis 15: Tests pro Umgebung, Fehler nur auf staging, Testziele TZ-12 bis TZ-18, Quality Gates mit Fehlerklassifikation, Freigabe nach prod (Verifikation und Validierung, Rollen, abgelehnter Release), Rollback, Kapazität. Verweis auf `docs/environments.md`. Abschnitte 1 bis 10 unverändert. |
| 0.4 | 2026-12-14 | Spalte "Umsetzung in der Pipeline" ausgefüllt, TZ-13 und TZ-14 als abgedeckt geführt. Neue Abschnitte 16 (Abnahme-Testsuite AT-01 bis AT-09 mit Reflexion) und 17 (Umgebungstests TZ-U01 bis TZ-U07, Nachweis eines Verstosses). |
