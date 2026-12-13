# Umgebungskonzept TicTacTest

Stand: Auftrag 324-1 (Konzept, es wird noch nichts gebaut). Das Dokument ist die Grundlage für 324-2 (staging und prod aufbauen), 324-3 (Promotion und Hotfix in der Pipeline) und 450-1 (Testkonzept und Quality Gates, siehe `TESTKONZEPT.md`).

Kennzeichnung: **(U)** = wird in diesem Projekt umgesetzt (in den Aufträgen 324-2, 324-3 und 450-2), **(K)** = gilt nur konzeptionell, weil das Projekt es nicht braucht oder es im Learner Lab nicht möglich ist.

## 1. Wozu mehrere Umgebungen?

### Diskussionsfragen

**1. Was gehört bei meiner AWS-Umgebung zur Umgebung? (die fünf Bestandteile)**

| Bestandteil | Bei TicTacTest |
|---|---|
| Infrastruktur | EC2-Instanz (`t2.micro`), Elastic IP, Security Group, Key-Pair, Instance Profile `LabInstanceProfile`. Auf der Instanz: Java 25, nginx, ttyd 1.7.7, systemd-Dienst (alles durch `user_data` eingerichtet, beschrieben in `infra/`). |
| Konfiguration | `config.js` des Frontends (Adresse der Web-Konsole), die Variable `TICTACTEST_ENV` im systemd-Dienst, die nginx-Konfiguration, in GitHub die Variablen `INSTANCE_ID`, `VERSION_URL`, `FRONTEND_URL`, `AWS_REGION`. |
| Artefakt | das Jar (`/opt/tictactest/current.jar`) und das Frontend (`/var/www/frontend`) aus einem GitHub-Release, dazu `version.txt` und `frontend-version.txt`. |
| Daten | TicTacTest speichert keine Spielstände. Es gibt nur die Versionsdateien und Logs der Instanz. |
| Personen | ich (Zugriff auf AWS Learner Lab, SSH von meiner IP, Schreibzugriff auf das Repository), Spielerinnen und Spieler (nur im Browser), die Lehrperson (liest Repository und Doku). |

**2. Welche Probleme aus den Web-App-Aufträgen hätte eine zweite Umgebung verhindert, welche nicht?**

Verhindert hätte sie:
- Experiment 2 (Änderung an `user_data`) ersetzte die Instanz, danach lieferte die Seite `403` und `version.txt` `404`, bis ich von Hand deployt hatte. Auf einer zweiten Umgebung wäre das ohne Folgen für die laufende Version passiert.
- Experiment 3 (`tofu destroy` und `tofu apply`) änderte die Elastic IP, und der Link im README war falsch. Auf einer Probe-Umgebung hätte ich das vorher gesehen.
- Fehler im Deployment selbst (zum Beispiel ein Frontend-Deployment, das `config.js` löscht) hätten zuerst nur die Probe-Umgebung getroffen.
- Ein kaputtes Jar (Testfall v1.6.0 in `docs/deployment.md`) hätte nur staging getroffen.

Nicht verhindert hätte sie:
- Abgelaufene Credentials im Learner Lab, die gelten für das ganze Konto.
- Fehler, die nur bei echter Nutzung oder Last auftreten, wenn niemand sie auf staging provoziert.
- Fehler in der Pipeline selbst: Dieselbe Pipeline deployt auf beide Umgebungen.
- Einschränkungen des Learner Labs (zum Beispiel das gesperrte S3 `GetBucketObjectLockConfiguration`), sie gelten für beide Umgebungen gleich.

**3. Warum genügt es nicht, lokal oder im Devcontainer zu prüfen, bevor man einen Release nach prod bringt?**

Lokal läuft die Entwicklung auf Windows mit dem lokalen Build, die CI mit Temurin 21, die Instanz mit Amazon Linux 2023 und Corretto 25. Im Devcontainer fehlen nginx, ttyd, systemd, die Security Group und der Weg über SSM, auf dem das Deployment passiert. Lokal prüfe ich ausserdem nicht das veröffentlichte Release-Artefakt, sondern meinen eigenen Build, und ich habe nicht die Speichergrenze von 1 GB. Typische Fehler, die man erst auf einer echten Umgebung sieht: falsche Adresse der Web-Konsole in `config.js`, ein WebSocket, der durch nginx nicht durchkommt, ein Port, der in der Security Group fehlt, ein Dienst, der nach dem Neustart nicht hochkommt.

**4. Warum testet man nicht einfach direkt auf prod?**

Ein Fehler trifft sofort alle, die spielen. Testläufe würden echte Daten verändern oder Testdaten erzeugen (hätte TicTacTest eine Rangliste, stünden Testeinträge darin). Ein Lasttest auf prod würde die Spielerinnen und Spieler verdrängen. Ein Rollback ist zwar schnell (unter einer Minute im Test), aber die Spielerinnen und Spieler haben den Fehler bis dahin gesehen. Hinzu kommt der Vertrauensverlust.

**5. Wer arbeitet in welcher Umgebung? Wer würde einen Fehler auf staging bemerken, wer auf prod?**

| Umgebung | Wer arbeitet dort | Wer bemerkt einen Fehler |
|---|---|---|
| dev | Entwicklerin oder Entwickler (ich) | ich selbst, die lokalen Tests |
| staging | Entwicklung, Testerinnen und Tester, Product Owner (Abnahme), Beta-Testerinnen und -Tester, die Pipeline (Smoke-Test) | Pipeline (Smoke-Test, Umgebungsprüfung), Tester, Product Owner, interne Nutzende (Dogfooding) |
| prod | Spielerinnen und Spieler, der Betrieb | zuerst die Spielerinnen und Spieler. Eine Überwachung (K) mit Alarm würde es zuerst bemerken. |

Ziel ist, dass ein Fehler auf staging auffällt, bevor ihn auf prod jemand sieht.

**6. Was wird komplizierter, sobald es mehrere Umgebungen gibt? (mindestens drei Punkte)**

1. **Aufwand und Kosten:** Jede Umgebung muss aufgebaut, aktuell gehalten und überwacht werden. Zwei Instanzen mit Elastic IP brauchen im Learner Lab doppelt Budget.
2. **Konfiguration:** Variablen und Secrets gibt es pro Umgebung. Sie können auseinanderlaufen (Drift), und eine falsche `INSTANCE_ID` deployt auf die falsche Umgebung.
3. **Versionen:** In jeder Umgebung kann eine andere Version laufen. Die Änderungserkennung der Pipeline (Vergleich mit dem vorherigen Tag) funktioniert dann nicht mehr (Szenario B).
4. **Pipeline:** Promotion, Freigaben, Environments und Rollback müssen gebaut und getestet werden.
5. **Verwechslungsgefahr:** Man kann auf prod testen, weil man glaubt, auf staging zu sein.
6. **Prozess:** Ein Release braucht länger bis zu den Nutzenden, und es braucht einen Hotfix-Weg, der an staging vorbei führt.

**7. Gibt es Situationen, in denen eine einzige Umgebung genügt?**

Ja: ein Prototyp oder Schulprojekt mit nur einer Nutzerin oder einem Nutzer, ohne Daten und ohne Verfügbarkeitsanforderung, bei dem ein Ausfall nichts kostet und ein Neuaufbau in Minuten geht. TicTacTest war bis Web-App-Auftrag 3 in dieser Lage: Ich war die einzige Nutzerin und der einzige Nutzer. Sobald andere es spielen oder der Ausfall Folgen hat, lohnt sich die zweite Umgebung.

### Die drei wichtigsten Gründe und eine Komplikation

1. **Isolation:** Ein Fehler auf staging trifft niemanden, der spielt.
2. **Realistische Prüfung (Produktionsnähe):** Auf staging läuft dasselbe Artefakt auf derselben Art von Infrastruktur und mit demselben Deployment wie später auf prod.
3. **Kontrollierte Promotion und Rückweg:** Ein Release geht erst weiter, wenn die Kriterien erfüllt sind, und es gibt einen geübten Weg zurück.

Komplizierter wird: die Verwaltung der **Versionen pro Umgebung** (welche Version läuft wo, und womit vergleicht die Änderungserkennung?).

### Plenum

Die Ergebnisse aus dem Plenum der Klasse sind in dieser Fassung noch nicht eingetragen (Ergänzung folgt, sobald sie vorliegen).

## 2. Umgebungsmatrix

| Kriterium | dev | staging | prod |
|---|---|---|---|
| **Zweck** | entwickeln, ausprobieren | ein Release prüfen und abnehmen (Smoke-Test, Umgebungsprüfung, Abnahme), Deployment und Rollback üben | TicTacTest für echte Spielerinnen und Spieler anbieten |
| **Wer benutzt die Umgebung?** | Entwicklerin oder Entwickler (ich) | Entwicklung, Testerinnen und Tester, Product Owner, Beta-Testerinnen und -Tester (K), die Pipeline | Spielerinnen und Spieler |
| **Wo läuft sie?** | Devcontainer, lokal (`./gradlew run`, lokale Web-Konsole) | AWS (die bestehende Umgebung: EC2, nginx, ttyd, Elastic IP) | AWS (neu: eigene EC2-Instanz, eigene Elastic IP, eigene Security Group, eigener State) |
| **Was wird deployt?** | lokaler Build (`0.0.0-dev`) | Release-Artefakt (Jar und Frontend-Zip aus dem GitHub-Release) | dasselbe Release-Artefakt, das auf staging abgenommen wurde (nicht neu gebaut) |
| **Was löst das Deployment aus?** | von Hand (lokal starten) | ein Release (Tag `v*`), automatisch | Freigabe nach bestandenen Gates auf staging (Required Reviewer im GitHub Environment `prod`), danach Workflow `Deploy` mit Version. Hotfix: Tag `v*` auf einem `hotfix/*`-Branch, dieselbe Freigabe. |
| **Debug-Ausgaben, Fehlermeldungen, Log-Level** | Debug, vollständige Stacktraces | wie prod (INFO), Debug nur gezielt und zeitlich begrenzt | INFO und WARN, keine Stacktraces für die Nutzenden (K, das Spiel gibt heute Exceptions aus, siehe Funde F-02 bis F-04 im Testkonzept) |
| **Daten** (TicTacTest speichert nichts. Es gälte:) | Testdaten, dürfen verloren gehen, kein Backup | nur synthetische Testdaten, keine echten Spielstände, darf zurückgesetzt werden, kein Backup nötig | echte Spielstände (hätte es eine Rangliste), dürfen nicht verloren gehen, tägliches Backup (K) |
| **Zugriff** (Applikation, Logs, SSH) | ich: alles | Team: SSH nur von der eigenen IP, Deployment nur über die Pipeline (SSM), Abnahme-Personen nur im Browser | Pipeline per SSM nach Freigabe, SSH nur für den Betrieb und nur von der eigenen IP, Spielerinnen und Spieler nur im Browser (Port 80 und 8080) |
| **Grösse der Infrastruktur** | mein Laptop | `t2.micro` (1 GB), gleich gross wie prod | `t2.micro` (1 GB). Bei echter Last grösser, dann staging gleich gross wählen (für Lasttests). |
| **Darf die Umgebung jederzeit abgebaut werden?** | ja | ja, `tofu destroy` und danach Deployment durch die Pipeline (die Elastic IP ändert sich dabei, siehe Experiment 3 in `docs/deployment.md`) | nein. Nur nach Freigabe, `prevent_destroy` in der OpenTofu-Konfiguration (U). |
| **Woran erkennt man die Umgebung?** | `localhost`, Footer "Umgebung: dev" | Footer und Banner "Umgebung: staging" (aus der `config.js` der Umgebung), eigene IP, Tag `Environment=staging` | Footer "Umgebung: prod", eigene IP, Tag `Environment=prod`, Namen mit Präfix `tictactest-prod-` |
| **Welche Tests laufen dort?** | Unit-Tests, lokal E2E | Smoke-Test, Umgebungsprüfung (450-2), Abnahme, Kapazitätstest (K) | Smoke-Test nach jedem Deployment, kein Lasttest |
| **Secrets und Variablen** | keine | GitHub Environment `staging`: `INSTANCE_ID`, URLs. Secrets für den AWS-Zugriff | GitHub Environment `prod`: eigene `INSTANCE_ID`, eigene URLs, Required Reviewer |
| **Kosten (Lab-Guthaben)** | keine | läuft nur in Lab-Sessions | läuft nur in Lab-Sessions (im Betrieb 24/7, K) |

Umgesetzt und nur konzeptionell: Umgesetzt (U) werden in diesem Projekt zwei getrennte AWS-Umgebungen staging und prod mit eigenen OpenTofu-States (324-2), GitHub Environments mit gleichen Variablennamen und unterschiedlichen Werten (324-2), Required Reviewer für prod, Smoke-Tests und die Promotion desselben Artefakts (324-3) sowie die Umgebungsprüfungen (450-2). Nur konzeptionell (K) bleiben echte Spielstände mit Backups, Beta-Testerinnen und -Tester, Überwachung mit Alarm, ein Lasttest, ein Betrieb rund um die Uhr und ein zweiter Reviewer als eigene Person.

### Was muss auf staging und prod identisch sein?

- das **Artefakt** (dasselbe Jar und dasselbe Frontend-Zip, byte-genau, ein Release wird einmal gebaut),
- das **Betriebssystem** (Amazon Linux 2023) und die **Java-Version** (Corretto 25),
- die **ttyd-Version** mit Prüfsumme (1.7.7), die nginx-Konfiguration und der systemd-Dienst,
- der **Aufbau des Netzwerks** (Ports 22, 80, 8080 mit gleichen Regeln, 7682 nur auf Loopback),
- der **Weg des Deployments** (dasselbe Skript `tictactest-deploy`, derselbe Workflow, derselbe SSM-Aufruf),
- die **OpenTofu-Beschreibung**: dasselbe Modul, nur andere Werte.

### Was darf oder muss sich unterscheiden?

| Was | Woher der Unterschied kommt |
|---|---|
| Name, Tags, Elastic IP, Instanz-ID | Infrastruktur (Variablen der OpenTofu-Umgebung) |
| Anzeige des Umgebungsnamens (`config.js`), Log-Level | Konfiguration (gehört der Infrastruktur, nicht dem Artefakt) |
| Quelle der erlaubten SSH-Adresse | Infrastruktur |
| GitHub-Variablen und Secrets, Reviewer | Konfiguration im GitHub Environment |
| Grösse der Instanz (wenn die Last es verlangt) | Infrastruktur. Auf staging dann gleich gross, damit Lasttests etwas aussagen. |
| Daten | Umgebung selbst |

Nie im Artefakt: Der Unterschied darf nie ein anderes Jar oder ein anderes Frontend sein. Sonst hätte man auf staging etwas anderes geprüft als das, was auf prod läuft.

### Wie stelle ich sicher, dass niemand aus Versehen auf prod testet?

1. **Sichtbar:** Der Umgebungsname steht im Footer jeder Seite (und auf staging als farbiges Banner). Wer auf der Seite ist, sieht, wo er ist.
2. **Getrennte Adressen und Namen:** eigene Elastic IP, Namen mit Präfix (`tictactest-prod-…`), Tag `Environment`.
3. **Getrennte GitHub Environments:** `staging` und `prod` mit denselben Variablennamen, aber eigenen Werten. Ein falscher Eintrag ist ein Eintrag im falschen Environment.
4. **Schutz für prod:** Required Reviewer (kein Deployment ohne Freigabe), Deployment nur für Tags `v*`.
5. **Getrennter State:** Jede Umgebung hat ihren eigenen OpenTofu-State und ihr eigenes Verzeichnis. `tofu destroy` im falschen Verzeichnis bleibt dadurch auf eine Umgebung beschränkt.
6. **Tests laufen auf staging:** Die Pipeline testet nur gegen die Adresse der Umgebung `staging`. Lasttests und Experimente laufen nie auf prod.

### Plenum

Der Vergleich mit der Matrix einer anderen Gruppe ist hier noch nicht eingetragen.

## 3. Szenarien durchgespielt

Die Versionsnummern der Tabellen sind Beispiele aus der Aufgabe. `main` bezeichnet den Stand des Branches `main`.

### Szenario A: normale Promotion

**Ausgangslage:** `v1.2.0` läuft auf staging und prod. Ich erstelle `v1.3.0`. Er wird auf staging abgenommen und nach prod befördert.

| Schritt | main | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | `v1.2.0` + 3 Commits | lokal | `v1.2.0` | `v1.2.0` |
| Tag `v1.3.0` auf `main` pushen (Release-Workflow baut Jar und Zip, Tests grün) | `v1.3.0` | lokal | `v1.2.0` | `v1.2.0` |
| Deployment nach staging (automatisch) | `v1.3.0` | lokal | `v1.3.0` | `v1.2.0` |
| Smoke-Test, Umgebungsprüfung und Abnahme auf staging bestanden | `v1.3.0` | lokal | `v1.3.0` | `v1.2.0` |
| Freigabe (Required Reviewer), Deployment nach prod | `v1.3.0` | lokal | `v1.3.0` | `v1.3.0` |

- **Artefakt:** das Jar `tictactest-1.3.0.jar` und das Zip `tictactest-frontend-1.3.0.zip` aus dem GitHub-Release `v1.3.0`.
- **Für prod neu gebaut?** Nein. Das Artefakt wird einmal gebaut und dann weitergereicht (build once, deploy many). Würde man für prod neu bauen, hätte man auf staging etwas anderes geprüft als das, was ausgeliefert wird. Ein neuer Build könnte durch andere Abhängigkeiten oder einen anderen Compiler-Stand ein anderes Jar ergeben.
- **Was löst welches Deployment aus?**
  - dev: von Hand.
  - staging: der Tag `v1.3.0` (automatisch, Release-Workflow ruft `Deploy` auf).
  - prod: die Freigabe nach den Gates, ausgelöst durch einen Menschen im GitHub Environment `prod`. Ein Push auf `main` löst nirgends etwas aus.
- **Entscheidungspunkte (DP):** Was dort geprüft wird und wer entscheidet, steht in `TESTKONZEPT.md` (Abschnitt "Quality Gates").

| DP | Übergang | Entscheidet |
|---|---|---|
| DP1 | Commit → `main` | die Pipeline (Build und Tests) und die Reviewerin oder der Reviewer des Pull Requests |
| DP2 | `main` → Release (Tag) | die Pipeline (Tests, Coverage, Mutation Score) und die Person, die den Tag setzt (Changelog geprüft) |
| DP3 | Release → staging | die Pipeline (Deployment und Versionsprüfung, Smoke-Test) |
| DP4 | staging → prod | Product Owner (Abnahme) und Required Reviewer (Freigabe), unterstützt von der Pipeline (Smoke-Test, Umgebungsprüfung) |

### Szenario B: abgelehnter Release

**Ausgangslage:** `v1.3.0` ändert nur das Backend und fällt auf staging bei der Abnahme durch. `v1.4.0` ändert nur das Frontend, enthält aber auch die Änderungen aus `v1.3.0` (inklusive Korrektur) und wird freigegeben.

| Schritt | main | staging | prod |
|---|---|---|---|
| Ausgangslage | `v1.2.0` | `v1.2.0` | `v1.2.0` |
| `v1.3.0` (Backend) nach staging | `v1.3.0` | `v1.3.0` (Backend neu) | `v1.2.0` |
| Abnahme von `v1.3.0` fällt durch: Release als abgelehnt markiert | `v1.3.0` | `v1.3.0` (nicht freigegeben) | `v1.2.0` |
| Korrektur (Frontend) und Tag `v1.4.0` | `v1.4.0` | `v1.3.0` | `v1.2.0` |
| `v1.4.0` nach staging, Abnahme besteht | `v1.4.0` | `v1.4.0` | `v1.2.0` |
| Freigabe, `v1.4.0` nach prod | `v1.4.0` | `v1.4.0` | `v1.4.0` |

- **Was muss nach prod deployt werden?** Beides. Prod läuft noch mit `v1.2.0`, und `v1.4.0` enthält gegenüber `v1.2.0` die Backend-Änderungen von `v1.3.0` und die Frontend-Änderungen.
- **Funktioniert der Vergleich mit dem vorherigen Release-Tag noch?** Nein. Der Vergleich `v1.3.0..v1.4.0` zeigt nur das Frontend. Würde die Pipeline danach entscheiden, bekäme prod das neue Frontend, aber das Backend von `v1.3.0` bliebe aus (prod hätte `v1.2.0`-Backend mit `v1.4.0`-Frontend, eine Kombination, die nie getestet wurde). Auch auf staging stimmt der Vergleich nur, weil das fehlerhafte Backend von `v1.3.0` zufällig schon dort liegt.
- **Womit muss künftig verglichen werden?** Mit der **Version, die in der Zielumgebung läuft**, getrennt für Backend und Frontend. Die Pipeline liest `version.txt` und `frontend-version.txt` der Zielumgebung und vergleicht den zu deployenden Tag mit dem Tag dieser Version (`git diff --name-only v<laufend> v<neu>`). Gibt es keine laufende Version (neue Umgebung), wird beides deployt. Diese Regel gilt für staging und prod.

### Szenario C: Hotfix

**Ausgangslage:** Auf prod läuft `v1.2.0`. Spielerinnen und Spieler melden einen Fehler, der sofort behoben werden muss (zum Beispiel stürzt die Web-Konsole bei einer bestimmten Eingabe ab). Gleichzeitig liegt `v1.3.0` auf staging und ist noch in der Abnahme, und `main` hat schon weitere Commits für `v1.4.0`.

| Schritt | main | hotfix/1.2.1 | staging | prod |
|---|---|---|---|---|
| Ausgangslage | `v1.2.0` + Commits (`v1.3.0` getaggt, danach `v1.4.0`-Arbeit) | – | `v1.3.0` (in Abnahme) | `v1.2.0` |
| Branch `hotfix/1.2.1` ab dem Tag `v1.2.0` | unverändert | von `v1.2.0` | `v1.3.0` | `v1.2.0` |
| Fix und Changelog auf dem Hotfix-Branch, Tests grün | unverändert | Fix | `v1.3.0` | `v1.2.0` |
| Tag `v1.2.1` auf dem Hotfix-Branch, Test auf staging | unverändert | `v1.2.1` | `v1.2.1` (kurz) | `v1.2.0` |
| Freigabe, `v1.2.1` nach prod | unverändert | `v1.2.1` | `v1.2.1` | `v1.2.1` |
| Hotfix per Pull Request zurück nach `main` | enthält den Fix | `v1.2.1` | – | `v1.2.1` |
| Fix in `v1.3.0` einbauen: Branch `release/1.3` ab `v1.3.0`, Fix übernommen (`cherry-pick`), Tag `v1.3.1`, Abnahme neu | enthält den Fix | – | `v1.3.1` | `v1.2.1` |

Git-Graph (Mermaid):

```mermaid
gitGraph
   commit id: "v1.2.0" tag: "v1.2.0"
   branch hotfix/1.2.1
   checkout main
   commit id: "Feature X"
   commit id: "v1.3.0" tag: "v1.3.0"
   branch release/1.3
   checkout main
   commit id: "WIP v1.4.0"
   checkout hotfix/1.2.1
   commit id: "Fix"
   commit id: "v1.2.1" tag: "v1.2.1"
   checkout main
   merge hotfix/1.2.1
   checkout release/1.3
   cherry-pick id: "Fix"
   commit id: "v1.3.1" tag: "v1.3.1"
```

Fragen:

1. **Von welchem Stand aus korrigiere ich den Fehler? Was passiert, wenn ich ihn einfach auf `main` committe und einen neuen Release erstelle?** Der Fix gehört auf den Stand, der auf prod läuft: den Tag `v1.2.0`. Committe ich ihn auf `main` und erstelle `v1.4.0`, würde der Fix zusammen mit allem anderen nach prod gelangen, was seit `v1.2.0` entstanden ist: die Änderungen von `v1.3.0` (noch nicht abgenommen) und die unfertigen von `v1.4.0`. Das Risiko für prod ist viel grösser als nötig, und es dauert, bis alles fertig ist.
2. **Welche Versionsnummer bekommt der Hotfix? Wo wird der Tag gesetzt?** `v1.2.1` (PATCH). Der Tag liegt auf dem Commit des Branches `hotfix/1.2.1`, nicht auf `main`. Die Nummer `v1.3.0` ist belegt, `v1.2.1` ist frei.
3. **Wo teste ich den Fix, bevor er nach prod geht?** Optionen:
   - *Auf staging* (kurz `v1.2.1` einspielen): realistisch, gleiche Umgebung wie prod. Nachteil: Die Abnahme von `v1.3.0` wird unterbrochen und muss danach neu starten.
   - *Auf einer dritten, kurzlebigen Umgebung* (zum Beispiel `hotfix`, mit `tofu apply` aufgebaut und danach abgebaut): stört staging nicht. Nachteil: Aufwand, Kosten und Zeit, und ein Aufbau dauert einige Minuten.
   - *Nur lokal und in der CI*: am schnellsten, aber ohne Prüfung des echten Deployments. Nachteil: Man sieht Fehler der Umgebung nicht.

   Ich wähle staging (der Hotfix hat Vorrang), weil prod und staging gleich aufgebaut sind. Nach dem Hotfix wird `v1.3.0` (oder `v1.3.1`) wieder auf staging gespielt und die Abnahme neu gestartet. Die unterbrochene Abnahme zählt danach nicht und beginnt von vorn.
4. **Wie kommt der Fix zurück nach `main`?** Per Pull Request vom Branch `hotfix/1.2.1` nach `main` (Merge, oder `cherry-pick` des Fix-Commits, wenn das Merge Konflikte bringt). Vergesse ich das, fehlt der Fix im nächsten Release: Bei der nächsten Promotion (`v1.4.0`) würde der Fehler auf prod zurückkehren (Regression), obwohl er schon einmal behoben war.
5. **Wie kommt der Fix nach `v1.3.0`, damit `v1.3.0` ohne den Fix nicht nach prod gelangt?** Ein Tag verändert man nicht. Der Fix kommt in eine neue Version: Branch `release/1.3` ab `v1.3.0`, Fix übernehmen, Tag `v1.3.1`, neu abnehmen. `v1.3.0` wird als nicht freigegeben markiert. So kann `v1.3.0` nicht nach prod gelangen, und `v1.3.1` enthält den Fix.
6. **Welche Teile des Release-Prozesses gehen davon aus, dass jeder Tag auf `main` liegt?**
   - Der Release-Workflow prüft `git merge-base --is-ancestor "$GITHUB_SHA" origin/main`. Ein Tag auf `hotfix/1.2.1` fällt durch.
   - Der Changelog steht auf `main`. Auf dem Hotfix-Branch muss der Eintrag für `1.2.1` ergänzt und in `main` zurückgebracht werden.
   - Die Änderungserkennung geht von `v1.2.1^` aus und findet `v1.2.0` als vorherigen Tag. Das stimmt hier, weil der Hotfix-Branch an `v1.2.0` hängt. Bei `v1.3.1` findet sie `v1.3.0`, was ebenfalls stimmt. Allgemein vergleicht die neue Regel mit der laufenden Version der Zielumgebung (Szenario B), dann spielt der Verlauf der Tags keine Rolle mehr.
   - GitHub markiert den zuletzt erstellten Release als "Latest". Ein Hotfix `v1.2.1`, der nach `v1.3.0` erstellt wird, würde sich als neuester ausgeben, obwohl er älter ist. Lösung: den Hotfix mit `gh release create --latest=false` erstellen, damit "Latest" bei der höchsten Version bleibt.

   Diese Annahmen prüft Auftrag 324-3.

Vergleich zweier Vorgehen (Stichworte *hotfix branch*, *release branch*, *cherry-pick*, *trunk-based development*, *fix forward*, *GitFlow*):

| | Hotfix-Branch ab dem laufenden Tag (`hotfix/1.2.1`) | Fix forward auf `main` (trunk-based) |
|---|---|---|
| Idee | Fix auf dem Stand, der auf prod läuft, Tag auf dem Branch, danach zurück nach `main` | Fix auf `main`, neuer Release mit allem, was auf `main` liegt |
| Dafür | prod bekommt nur den Fix, kleines Risiko, schnell | einfach, keine Sonderbranches, nichts geht vergessen |
| Dagegen | zusätzlicher Branch, Zurückführen muss man bewusst tun, Pipeline muss Tags ausserhalb von `main` erlauben | alles, was auf `main` liegt, geht mit nach prod (auch Unfertiges). Nur sicher, wenn `main` jederzeit auslieferbar ist (Feature-Flags). |
| Passt zu | Produktbetrieb mit mehreren Versionen unterwegs, wie hier (staging hat `v1.3.0`) | kleine Teams mit sehr kurzen Releases |

GitFlow ist eine Erweiterung des Hotfix-Branch-Ansatzes mit festen Branches `develop`, `release/*` und `hotfix/*`. Für TicTacTest ist das zu schwer, ich nehme den Hotfix-Branch und den `release/*`-Branch nur bei Bedarf (siehe Szenario C). Entscheidung: Hotfix-Branch, weil `main` zum Zeitpunkt des Fehlers nicht auslieferbar ist (`v1.4.0`-Arbeit).

### Szenario D: Rollback oder Hotfix?

Nach der Promotion von `v1.4.0` auf prod tritt ein Fehler auf.

- **Wann genügt ein Rollback auf `v1.3.x`?** Wenn die vorherige Version fehlerfrei lief, sich keine Daten geändert haben, die die alte Version nicht mehr lesen kann, und sich die Ursache nicht erst durch eine Anpassung der Umgebung ergeben hat. Dann bringt ein Rollback den Betrieb sofort zurück.
- **Wann braucht es einen Hotfix?** Wenn die alte Version den Fehler ebenfalls hat, wenn `v1.4.0` Daten in einem neuen Format geschrieben hat (die alte Version kann sie nicht lesen) oder wenn die Rückkehr zu `v1.3.x` etwas anderes kaputtmacht (zum Beispiel eine Funktion, die Nutzende inzwischen verwenden).
- **Was ist schneller, was riskanter?** Ein Rollback ist schneller (in den Tests: der Workflow lief etwa 40 Sekunden) und riskiert wenig, weil die Version bereits lief. Ein Hotfix braucht Entwicklung, Tests und Freigabe und bringt neuen, ungetesteten Code nach prod.
- **Wie läuft ein Rollback technisch ab?** Der Workflow `Deploy` wird von Hand mit der Zielversion gestartet. Er deployt Backend und Frontend dieser Version aus dem bestehenden Release, ohne neu zu bauen und ohne Änderungserkennung (Modus "manuell"). Danach folgen Versionsprüfung und Smoke-Test. Die Änderungserkennung muss nach einem Rollback weiter richtig arbeiten: Weil die Pipeline mit der laufenden Version der Zielumgebung vergleicht (Szenario B), sieht das nächste Release `v1.4.1` den Unterschied zwischen `v1.3.x` (läuft) und `v1.4.1` und deployt alles, was dazwischen geändert wurde. Würde sie weiter mit dem vorherigen Tag `v1.4.0` vergleichen, würde sie Änderungen, die seit `v1.4.0` nicht neu sind, überspringen, obwohl sie auf prod fehlen.
- **Und wenn TicTacTest Spielstände speichern würde und `v1.4.0` das Datenformat geändert hätte?** Dann ist ein Rollback gefährlich: `v1.3.x` kann die neuen Daten nicht lesen oder beschädigt sie. Man müsste die Daten aus dem Backup vor dem Deployment wiederherstellen (und verliert die Spiele seither), oder per Hotfix vorwärts korrigieren. Deshalb gilt für Änderungen am Datenformat: abwärtskompatibel in zwei Schritten (erst lesen und schreiben beide Formate, später das alte abschaffen) und ein Backup unmittelbar vor dem Deployment.

## 4. Mein Ablauf

### Promotion-Ablauf

```mermaid
flowchart LR
    A[Commit] -->|DP1: Pull Request, Build und Tests grün| B[main]
    B -->|DP2: Tag vX.Y.Z, Tests, Coverage, Mutation, Changelog| C[GitHub Release<br/>Jar + Frontend-Zip]
    C -->|DP3: automatisch, Versionsprüfung, Smoke-Test| D[staging]
    D -->|DP4: Umgebungsprüfung, Abnahme, Freigabe durch Reviewer| E[prod]
    D -.->|abgelehnt| F[Release als abgelehnt markieren<br/>Korrektur, neue Version]
```

- **Artefakt:** immer dasselbe aus dem GitHub-Release, von staging nach prod unverändert.
- **Auslöser:** Tag `v*` (staging, automatisch), Freigabe im GitHub Environment `prod` (prod).
- **Entscheidungspunkte:** DP1 bis DP4, die Kriterien stehen in `TESTKONZEPT.md`, Abschnitt "Quality Gates".

### Branching und Tagging

- **`main`** ist der Hauptbranch und soll jederzeit auslieferbar sein. Änderungen kommen über kurze Feature-Branches und Pull Requests (`feature/…`, `docs/…`, `release-X.Y.Z` für Changelog und Version).
- **Releases** werden auf `main` getaggt: `vMAJOR.MINOR.PATCH` (SemVer). Ein Tag wird nie verschoben oder gelöscht. Ein abgelehnter Release bekommt eine neue Nummer, die alte bleibt belegt.
- **Hotfix:** Branch `hotfix/X.Y.Z` ab dem Tag, der auf prod läuft. Der Tag `vX.Y.Z` liegt auf diesem Branch. Danach Pull Request zurück nach `main` (Pflicht). Der Release-Workflow erlaubt Tags auf `main` und auf `hotfix/*` (Anpassung in 324-3).
- **Release-Branch:** `release/X.Y` ab einem Tag, nur wenn ein Fix in eine Version einfliessen muss, die schon getaggt ist, während `main` weitergelaufen ist (Szenario C, `v1.3.1`).
- **Zurück nach `main`:** jeder Hotfix, per Pull Request. Der letzte Schritt im Hotfix-Weg (unten) prüft das.

### Hotfix-Weg

```mermaid
flowchart TD
    A[Fehlerbericht von prod] --> B{Rollback genügt?}
    B -->|ja| R[Rollback auf letzte freigegebene Version]
    B -->|nein| C[Branch hotfix/X.Y.Z ab dem Tag, der auf prod läuft]
    C --> D[Fix, Test, Changelog]
    D --> E[CI: Tests grün, Tag vX.Y.Z auf dem Hotfix-Branch]
    E --> F[Test auf staging, Smoke-Test, Umgebungsprüfung]
    F --> G{bestanden?}
    G -->|nein| D
    G -->|ja| H[Freigabe Required Reviewer]
    H --> I[prod: vX.Y.Z]
    I --> J[Pull Request hotfix → main]
    J --> K[Fix in laufende Version in Abnahme übernehmen<br/>release/X.Y, neuer Tag]
```

### Rollback

- **Wohin:** auf die letzte Version, die auf prod lief und freigegeben war (nicht auf einen abgelehnten Release).
- **Wie:** Workflow `Deploy` von Hand mit dieser Version, ohne neu zu bauen. Danach Versionsprüfung, Smoke-Test und Umgebungsprüfung gegen prod.
- **Wer:** eine berechtigte Person (Reviewer des Environments `prod`). Bei einem Notfall darf eine einzelne Person freigeben und löst aus, die Dokumentation folgt danach. Details und Bedingungen: `TESTKONZEPT.md`, Abschnitt "Rollback".

## 5. Verweis auf das Testkonzept

Die Bedingungen für jede Promotion (Quality Gates), die Fehlerklassifikation, die Rollen, die Freigabe und die Regeln für Rollback und abgelehnte Releases stehen in `TESTKONZEPT.md` (ab Version 0.3). Die Umgebungen und Abläufe sind hier beschrieben und werden dort nicht wiederholt.

## 6. Umsetzungsstand

| Thema | Auftrag | Stand |
|---|---|---|
| Umgebungskonzept, Matrix, Szenarien | 324-1 | dieses Dokument |
| Testkonzept mit Gates | 450-1 | `TESTKONZEPT.md` ab 0.3 |
| staging und prod mit OpenTofu, GitHub Environments | 324-2 | offen |
| Promotion, Schutz von prod, Hotfix-Weg in der Pipeline | 324-3 | offen |
| Umgebungsprüfung und Abnahmeprotokoll | 450-2 | offen |
