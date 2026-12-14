# Deployment von TicTacTest

Stand: Auftrag 3 (Release-basiertes Deployment). Aufbau: Infrastruktur und manuelles Deployment (Auftrag 2), danach Secrets-Konzept, Pipeline, Nachweise, Reflexion und Promotion-Strategie (Auftrag 3).

## Überblick

```
Browser ──► nginx :80    ──► statisches Frontend (/var/www/frontend)
Browser ──► nginx :8080  ──► ttyd (nur Loopback :7682) ──► java -jar current.jar
                         └─► /version.txt (aktuelle Backend-Version)
```

Die Web-Konsole, die Versionsabfrage und das Frontend sind in `docs/webkonsole.md` beschrieben, der Release-Prozess in `RELEASE.md` im Hauptverzeichnis.

Alles läuft auf einer EC2-Instanz im AWS Learner Lab. Die Infrastruktur wird mit OpenTofu (`infra/`) beschrieben. Die Applikation (Jar und Frontend-Archiv) kommt aus dem GitHub-Release.

## Infrastruktur und Applikation trennen

OpenTofu stellt bereit, wohin und wie deployt wird. Welche Version läuft, entscheidet das Deployment.

| OpenTofu (`infra/`) | Deployment (`tictactest-deploy`) |
|---|---|
| Instanz, Elastic IP, Security Group, Instance Profile | Jar eines Releases holen und starten |
| Java 25, nginx, ttyd (feste Version, Prüfsumme) | Frontend-Archiv eines Releases ausliefern |
| systemd-Dienst, nginx-Konfiguration | `version.txt` schreiben |
| `config.js` des Frontends | |

**`user_data` enthält keine Applikationsversion.** `user_data` läuft nur beim ersten Start der Instanz. Würde die Version darin stehen, würde jede neue Version `user_data` ändern, und wegen `user_data_replace_on_change = true` würde OpenTofu die Instanz bei jedem Release neu erstellen. Mit `false` würde AWS den Text zwar ersetzen, das Skript würde aber nie erneut laufen und die Änderung hätte keine Wirkung.

**`ignore_changes = [ami]`:** Die AMI wird mit einer `data`-Quelle als neueste Amazon-Linux-2023-Vorlage gesucht. Erscheint eine neuere Vorlage, würde OpenTofu die Instanz ersetzen, und die deployte Version wäre weg. Mit `lifecycle { ignore_changes = [ami] }` bleibt die bestehende Instanz unberührt, die neue AMI gilt nur bei einer Neuerstellung.

## Laufzeitumgebung reproduzierbar installieren

`user_data` richtet die Instanz beim ersten Start ein (`dnf install`, ttyd, Benutzer, Dienst, nginx).

- **ttyd:** feste Version (`ttyd_version = "1.7.7"`) und feste Prüfsumme (`ttyd_sha256`). Das Skript lädt die Binärdatei von GitHub und prüft sie mit `sha256sum -c`. Stimmt die Prüfsumme nicht, bricht die Installation ab. So kann niemand unbemerkt eine andere Datei unterschieben.
- **Java:** Das Paket `java-25-amazon-corretto-headless` ist auf Major-Version 25 festgelegt, die genaue Unterversion (25.x.y) nicht. `dnf` installiert den Stand, den das Repository bei der Erstellung anbietet. Das ist eine Grenze der Reproduzierbarkeit. Eine genaue Version liesse sich mit `dnf install java-25-amazon-corretto-headless-<version>` festlegen.
- **Basis-Image:** Die AMI wird als neueste Amazon-Linux-2023-Vorlage gesucht und ist durch `ignore_changes` bei der laufenden Instanz fixiert (siehe oben).

## Zugriff auf AWS ohne Access Keys (Instance Profile)

Die Instanz hat das Instance Profile `LabInstanceProfile` (im Learner Lab vorhanden, über `data "aws_iam_instance_profile"` eingebunden). Ein Instance Profile verbindet die Instanz mit einer IAM-Rolle. Ruft ein Programm auf der Instanz die AWS-API auf, bekommt es vom Metadaten-Dienst der Instanz (`169.254.169.254`) temporäre Zugangsdaten für diese Rolle. Sie werden automatisch erneuert und laufen ab.

Deshalb liegen auf der Instanz keine Access Keys: Es gibt nichts, das aus einem Backup, einem Image oder einem Repository versehentlich in fremde Hände gelangen könnte.

Eigene IAM-Rollen und Policies sind im Learner Lab nicht erlaubt (`aws_iam_role` schlägt fehl), deshalb wird die vorhandene Rolle benutzt.

In diesem Projekt braucht die Instanz das Profil im Moment nicht: Jar und Frontend kommen vom öffentlichen GitHub-Release und es gibt keinen S3-Bucket. Das Profil ist trotzdem gesetzt, weil es die Voraussetzung wäre, wenn die Instanz später auf S3 oder SSM zugreifen soll (zum Beispiel für das Deployment per `aws ssm send-command`).

## Entscheid: Wie kommt das Jar auf die Instanz?

Das Skript `/usr/local/bin/tictactest-deploy` lädt das Artefakt direkt vom GitHub-Release herunter (`curl`).

- **Warum:** Es ist einfach, braucht keinen zusätzlichen Speicher und stammt direkt aus dem Release, es wird nichts neu gebaut.
- **Privates Repository:** Der Download würde ohne Token scheitern. Dann wäre ein Token auf der Instanz nötig, oder das Artefakt müsste über einen privaten S3-Bucket (Instance Profile) oder per SSH kopiert werden. Das Repository ist öffentlich, deshalb ist das hier nicht nötig.
- **Welche Version nach einem Neustart?** Das Skript legt `/opt/tictactest/tictactest-<version>.jar` ab und setzt den Symlink `/opt/tictactest/current.jar`. Der systemd-Dienst startet immer `current.jar`, deshalb läuft nach einem Neustart dieselbe Version. Die Datei `/opt/tictactest/version` hält die Version fest.
- **Versionswechsel ohne neue Instanz:** `sudo tictactest-deploy backend <version>` ändert den Symlink und startet den Dienst neu.

## Frontend: Warum nicht S3?

Der Auftrag nennt einen S3-Bucket als Beispiel. Im Learner Lab-Konto scheiterte `aws_s3_bucket` beim Lesen der Bucket-Einstellungen:

```
s3:GetBucketObjectLockConfiguration ... with an explicit deny in a service control policy
```

Der Bucket wurde zwar angelegt, die Ressource aber als fehlgeschlagen markiert. Er wurde manuell gelöscht und aus dem State entfernt. Das Frontend wird stattdessen von nginx auf derselben Instanz ausgeliefert (Port 80). Die Anforderungen bleiben erfüllt:

- Das Frontend hat einen eigenen Ordner (`/var/www/frontend`) und ein eigenes Deployment (`tictactest-deploy frontend <version>`).
- `config.js` gehört der Infrastruktur. Sie wird von `user_data` geschrieben und baut die URL der Web-Konsole aus der Adresse, von der die Seite geladen wird, plus Port 8080. Im Code steht keine feste Adresse.
- Das Frontend-Deployment lässt `config.js` stehen (`find ... -not -name config.js -delete`), und das Archiv enthält sie nicht.

### Was nicht in den öffentlichen Ordner gehört

`/var/www/frontend` ist für alle lesbar. Dort darf nie etwas liegen, das ein Geheimnis enthält: AWS-Zugangsdaten, den SSH-Schlüssel, den OpenTofu-State (`*.tfstate`), `terraform.tfvars` (enthält die eigene IP), Tokens oder Konfiguration mit Passwörtern. `config.js` enthält nur die Adresse der Web-Konsole, die ohnehin öffentlich ist. Auch das Jar gehört nicht dorthin, das Frontend-Archiv enthält nur HTML, CSS und JavaScript.

## Security Group

| Port | Quelle | Begründung |
|---|---|---|
| 22 (SSH) | nur die eigene IP (`/32`) | Administration. Offene SSH-Ports werden im Internet schnell gescannt. |
| 80 (HTTP) | öffentlich | Frontend, das alle im Browser öffnen sollen. |
| 8080 (HTTP) | öffentlich | Web-Konsole und Versionsabfrage. Das Frontend im Browser muss sie erreichen. |
| 7682 | geschlossen | ttyd lauscht nur auf `127.0.0.1`, erreichbar nur über nginx. |

Ausgehend ist alles erlaubt (für Paket- und Release-Downloads).

## Kapazität

Die Instanz (`t2.micro`) hat 1 GB Arbeitsspeicher. Jeder Besucher bekommt eine eigene JVM mit rund 47 MB. Nach Betriebssystem und nginx bleiben für Spiele ungefähr 600 bis 700 MB, daher sind etwa 12 bis 14 gleichzeitige Spiele möglich (Schätzung, Details in `docs/webkonsole.md`). Darüber hinaus würde der Speicher knapp.

## Outputs

| Output | Inhalt | Vertraulich? |
|---|---|---|
| `public_ip` | feste öffentliche Adresse (Elastic IP) | nein |
| `console_url` | `http://<ip>:8080/` | nein |
| `version_url` | `http://<ip>:8080/version.txt` | nein |
| `frontend_url` | `http://<ip>/` | nein |
| `ssh_command` | SSH-Befehl (verweist nur auf den Pfad des Schlüssels) | nein, der private Schlüssel selbst schon |

Vertraulich sind der State (`*.tfstate`), `terraform.tfvars` (enthält die eigene IP), der private SSH-Schlüssel und die AWS-Zugangsdaten. Sie stehen nie in Git (siehe `.gitignore`) und nie in einem öffentlich erreichbaren Ort.

## Manuelles Deployment

Ausgangslage: Die Instanz wurde mit `tofu apply` erstellt und kennt noch keine Applikationsversion. Nach einem neuen `apply` mit geänderter `user_data` muss das Deployment wiederholt werden.

**Release A (v1.1.0):**

```
tofu -chdir=infra apply
ssh-keygen -R <public_ip>
ssh -i ~/.ssh/tictactest-aws ec2-user@<public_ip>
sudo cloud-init status --wait
sudo tictactest-deploy backend 1.1.0
sudo tictactest-deploy frontend 1.1.0
```

Prüfen: `http://<public_ip>/` zeigt "Backend: 1.1.0, Frontend: 1.1.0", und `http://<public_ip>:8080/version.txt` liefert `1.1.0`.

**Release B (v1.2.0, sichtbare Änderung im Frontend):**

```
sudo tictactest-deploy backend 1.2.0
sudo tictactest-deploy frontend 1.2.0
```

Danach zeigt der Footer "Backend: 1.2.0, Frontend: 1.2.0", und die Überschrift ist grün. Anschliessend prüfen:

```
tofu -chdir=infra plan
```

Ergebnis: `No changes. Your infrastructure matches the configuration.` Ein neuer Release braucht weder `tofu apply` noch eine neue Instanz.

## Befehl auf der Instanz: SSM oder SSH?

Für den späteren Einsatz aus GitHub Actions:

| | SSH | `aws ssm send-command` (`AWS-RunShellScript`) |
|---|---|---|
| Dafür | einfach, funktioniert überall | kein offener Port 22 nötig, Zugriff über AWS-Berechtigungen, Aufrufe werden protokolliert |
| Dagegen | Port 22 müsste für GitHub-Runner offen sein (wechselnde IP-Bereiche), ein privater Schlüssel wäre als Secret nötig | SSM-Agent und passende Berechtigungen der Rolle nötig, im Learner Lab noch zu prüfen |

## Robustheit (Experimente)

**Experiment 2: Änderung an der Einrichtung der Instanz.**
Ich habe im systemd-Abschnitt von `user_data` die Zeile `Environment=TICTACTEST_ENV=prod` ergänzt. `tofu plan` zeigte:
- `aws_instance.tictactest must be replaced` (Grund: `user_data` ... `# forces replacement`)
- `aws_eip.tictactest will be updated in-place`
- `Plan: 1 to add, 1 to change, 1 to destroy.`

Nach dem `apply`:
- Instanz-ID: neu.
- IP: unverändert (`100.48.127.139`), weil die Elastic IP auf die neue Instanz zeigt.
- Laufende Version: keine. `version.txt` lieferte `404`, das Frontend `403 Forbidden` (Ordner ohne `index.html`).
- SSH: neuer Host-Schlüssel, `ssh-keygen -R` nötig.
- Nach `tictactest-deploy backend 1.2.0` und `... frontend 1.2.0` läuft wieder dieselbe Version wie vorher. `systemctl cat tictactest` zeigt die neue Zeile `Environment=TICTACTEST_ENV=prod`.

**Experiment 1: Session beenden und neu starten.**
Vorher: Frontend `http://100.48.127.139/` zeigte "Backend: 1.2.0, Frontend: 1.2.0", `version.txt` lieferte `1.2.0`, die Instanz war `i-0e2da770e57689212`.
- **Nach "End Lab":** Die Seite war nicht mehr erreichbar (`ERR_CONNECTION_TIMED_OUT`).
- **Nach "Start Lab":** Die Instanz lief wieder (`Läuft`, 2/2 Statusprüfungen), ohne dass ich sie von Hand gestartet habe. Der Lab startet die Instanz also selbst.
- **IP:** unverändert (`100.48.127.139`), weil es eine Elastic IP ist.
- **Version:** unverändert. Footer und `version.txt` zeigten wieder 1.2.0, die Console nahm Eingaben an. Der Dienst startet selbst, und `current.jar` zeigt weiter auf 1.2.0, da das Dateisystem erhalten bleibt.
- **Credentials:** Nach dem Neustart zeigte die Lab-Seite zuerst noch die alten Zugangsdaten. `tofu plan` und `aws ec2 ...` scheiterten mit `explicit deny ... voc-cancel-cred`. Nach dem Neuladen der Lab-Seite und dem erneuten Kopieren der Zugangsdaten ging es. Die Zugangsdaten müssen in jeder Session neu geholt werden.
- **State:** `tofu plan` ergab `No changes. Your infrastructure matches the configuration.` Ein Neustart verändert die Infrastruktur nicht, ein erneutes Deployment ist nicht nötig.
- **Nicht beobachtet:** Ich habe den Instanz-Status zwischen "End Lab" und "Start Lab" nicht angeschaut, ich weiss daher nicht sicher, ob die Instanz `stopped` war oder nur nicht erreichbar.
- Die alte Instanz `i-0bb604a523d044d66` aus Experiment 2 steht als `Beendet` in der Liste.

**Experiment 3: `tofu destroy`, dann `tofu apply`.**
Vorher: Instanz `i-0e2da770e57689212`, IP `100.48.127.139`, Version 1.2.0.
- **`tofu destroy`:** `Destroy complete! Resources: 4 destroyed.` (Instanz, Elastic IP, Security Group, Key-Pair). Die Seite war danach nicht mehr erreichbar.
- **`tofu apply`:** `Apply complete! Resources: 4 added, 0 changed, 0 destroyed.`
- **IP:** geändert auf `34.234.245.203`. Die Elastic IP wurde mit `destroy` freigegeben, `apply` hat eine neue zugewiesen. Die Elastic IP bleibt nur so lange gleich, wie die Ressource existiert. Alles, was eine feste Adresse nennt (zum Beispiel ein Link im README), muss danach angepasst werden.
- **Instanz-ID und Host-Schlüssel:** neu, SSH brauchte `ssh-keygen -R <ip>`.
- **Vor dem Deployment:** `http://34.234.245.203/` lieferte `403 Forbidden`, `version.txt` `404 Not Found`. `cloud-init status` war `done`. Die Infrastruktur steht, aber ohne Applikation.
- **Deployment:** `sudo tictactest-deploy backend 1.2.0` und `sudo tictactest-deploy frontend 1.2.0`. Danach zeigten Footer und `version.txt` wieder 1.2.0.
- **Lehre:** `tofu apply` stellt die Infrastruktur wieder her, aber nicht die Applikation. Das Deployment muss nach einer Neuerstellung wiederholt werden. In Auftrag 3 übernimmt das die Pipeline.

## Secrets-Konzept

**Welche Zugangsdaten braucht die Pipeline?** Der Workflow `Deploy` ruft `aws ssm send-command` auf. Dafür braucht er AWS-Zugangsdaten (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`). Sie stammen aus dem Learner Lab ("AWS Details" → "Show"), sind temporär und laufen mit der Session ab. Für den Download der Release-Artefakte braucht es kein Secret: Das Repository ist öffentlich, und der Download läuft auf der Instanz über das öffentliche GitHub-Release.

**Wo liegen sie?** Die drei Werte liegen als **GitHub Secrets** (Settings → Secrets and variables → Actions). Nicht geheime Werte liegen als **Variables**:

| Typ | Name | Inhalt |
|---|---|---|
| Secret | `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` | Zugangsdaten aus dem Lab |
| Variable (Repository) | `AWS_REGION` | `us-east-1` (gleich für beide Umgebungen) |
| Variable (Environment) | `INSTANCE_ID` | ID der Instanz, pro Umgebung verschieden (ändert sich nach `tofu destroy`/`apply`) |
| Variable (Environment) | `VERSION_URL` | `http://<ip>:8080/version.txt` der Umgebung |
| Variable (Environment) | `FRONTEND_URL` | `http://<ip>` der Umgebung |

**Seit Auftrag 324-2: GitHub Environments `staging` und `prod`.** Werte, die sich pro Umgebung unterscheiden, liegen im Environment, mit denselben Namen in beiden: `INSTANCE_ID`, `VERSION_URL`, `FRONTEND_URL`. Der Deploy-Job gibt `environment: staging` an und sieht nur die Werte von staging. Gibt es dieselbe Variable im Repository und im Environment, gilt der Wert des Environments. Die Aufteilung:

| Wert | Wo | Warum |
|---|---|---|
| `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` | Repository-Secrets | geheim. Beide Umgebungen liegen im selben Lab-Konto, die Zugangsdaten sind für beide gleich. Eine Trennung wäre nur mit getrennten Konten möglich. |
| `AWS_REGION` | Repository-Variable | gleich für beide, nicht geheim |
| `INSTANCE_ID`, `VERSION_URL`, `FRONTEND_URL` | Environment-Variablen | nicht geheim, pro Umgebung verschieden |
| SSH-Schlüssel | gar nicht in GitHub | das Deployment läuft über SSM, nicht über SSH. Der private Schlüssel liegt nur in `~/.ssh` und nie im Repository. |
| OpenTofu-State und `terraform.tfvars` | gar nicht in GitHub | lokale Dateien, sie können sensible Werte enthalten und stehen in `.gitignore`. |

Die Repository-Variablen `INSTANCE_ID`, `VERSION_URL` und `FRONTEND_URL` aus der Zeit vor den Environments sind gelöscht, damit ein Job ohne `environment:` nicht still auf eine Umgebung zeigt.

Der Unterschied: Ein Secret wird nach dem Speichern nicht mehr angezeigt und in den Logs durch `***` ersetzt. Eine Variable ist lesbar und gehört zu Werten, die nicht geheim sind und sich ändern können (IDs, URLs, Region).

**Abgelaufene Credentials.** Die Zugangsdaten gelten nur für eine Lab-Session. Ablauf:
1. Lab starten, Lab-Seite neu laden (sonst zeigt sie noch die alten Werte), neue Zugangsdaten kopieren.
2. Die drei Secrets in GitHub ersetzen. Bei neuer Instanz zusätzlich `INSTANCE_ID`, bei neuer IP `VERSION_URL` und `FRONTEND_URL`, jeweils im Environment der betroffenen Umgebung.
3. Den Workflow `Deploy` von Hand mit der gewünschten Version starten (`workflow_dispatch`).

Löst man ein Release mit abgelaufenen Zugangsdaten aus, schlägt der Schritt `Check AWS credentials` fehl, bevor irgendetwas deployt wird. Die Fehlermeldung nennt die Ursache und das Vorgehen. Man erkennt das im Actions-Tab am roten `deploy`-Job. Das Release selbst ist trotzdem vorhanden, nur das Deployment fehlt. Nach den neuen Secrets wird mit `workflow_dispatch` nachdeployt.

**Wer sieht die Secrets?** Nur Personen mit Schreibzugriff auf das Repository können Workflows ändern und damit Secrets verwenden. Secrets werden nicht an Workflows aus Forks weitergegeben und sind in Pull Requests von Forks nicht verfügbar. In Logs maskiert GitHub die Werte, trotzdem gilt: Keine Zugangsdaten mit `echo`, `env` oder `set -x` ausgeben. Die Workflow-Logs werden nach jedem Lauf geprüft.

**Schaden bei Veröffentlichung.** Die Lab-Zugangsdaten gelten nur in dieser Session und nur im Learner Lab, der Schaden ist begrenzt. Reaktion: Lab beenden ("End Lab"), damit werden die Zugangsdaten ungültig. Danach Secrets ersetzen. Erscheint der Wert in einem Commit, reicht das Löschen des Commits nicht, er gilt als verbrannt und wird ersetzt.

**In einem echten Unternehmen.** Dort würde man keine langlebigen Schlüssel als Secret ablegen, sondern **OIDC** verwenden: GitHub Actions stellt dem Job ein kurzlebiges Token aus, AWS vertraut diesem Identitätsanbieter (`token.actions.githubusercontent.com`) und gibt einer IAM-Rolle für genau dieses Repository (und optional Branch oder Environment) temporäre Rechte (`aws-actions/configure-aws-credentials` mit `role-to-assume`). Es gibt dann kein Secret, das ablaufen oder gestohlen werden könnte. Im Learner Lab ist das nicht möglich, weil eigene IAM-Rollen und Identitätsanbieter nicht erlaubt sind.

## Pipeline: Von Tag bis Instanz

> Stand vor Auftrag 324-3 (nur staging). Der heutige Ablauf mit Promotion nach prod steht im Abschnitt "Pipeline ab 324-3" weiter unten.

```
git tag vX.Y.Z  ──►  Workflow "Release"                      (Tests, e2eTest, Jar, Frontend-Zip, GitHub Release)
                          │
                          ▼
                    Workflow "Deploy"  (wird von Release aufgerufen)
                          │
          Job "changes": Vergleich vX.Y.Z gegen vorherigen Release-Tag
                          │      → Ausgabe: backend=true/false, frontend=true/false
                          ▼
          Job "deploy" (concurrency: deploy-tictactest)
            1. Check AWS credentials
            2. Backend deployen        (nur wenn backend=true)  ──► SSM ──► tictactest-deploy backend X.Y.Z
            3. Backend-Version prüfen  (version.txt, 24 × 5 s)
            4. Frontend deployen       (nur wenn frontend=true) ──► SSM ──► tictactest-deploy frontend X.Y.Z
            5. Frontend-Version prüfen (frontend-version.txt, 12 × 5 s)
```

- **Auslöser:** Nur ein Tag `v*` startet den Release. Ein Push auf `main` startet keinen der beiden Workflows `Release` und `Deploy` (der Test-Workflow läuft weiterhin), deshalb wird nichts deployt.
- **Artefakte:** Deployt werden die Artefakte des Releases. Der Deploy-Workflow baut nichts neu.
- **Eigener Workflow `deploy.yml`:** Er wird von `release.yml` mit `uses: ./.github/workflows/deploy.yml` aufgerufen und lässt sich über `workflow_dispatch` auch von Hand starten (Rollback, Nachdeployen). Ein Release, das mit dem `GITHUB_TOKEN` erstellt wird, löst keine anderen Workflows aus. Deshalb ruft `release.yml` das Deployment als Job selbst auf, statt auf ein `release`-Ereignis zu warten.
- **Infrastruktur:** Die Pipeline führt kein `tofu apply` aus. Sie hat dafür keine Berechtigung und keinen Schritt. `tofu apply` läuft weiterhin nur lokal, wenn sich die Infrastruktur ändert.
- **Befehl auf der Instanz:** `aws ssm send-command` mit `AWS-RunShellScript` (Skript `.github/scripts/ssm-run.sh`). Port 22 und ein privater Schlüssel als Secret sind nicht nötig. Der SSM-Agent läuft auf der Instanz (Status `Online`), die Berechtigung kommt vom `LabInstanceProfile`.

## Pipeline ab 324-3: Release, Promotion und prod

```
Tag vX.Y.Z ─► release.yml    Tests, Jar, Frontend-Zip, GitHub Release
                  │
                  └─► deploy.yml (environment: staging)
                         Credentials ─ Änderungserkennung ─ Deploy ─ Smoke (Jar, HTTP) ─ environmentTest

Abnahme auf staging (Mensch) ─► docs/abnahme/X.Y.Z.md auf main  (Freigabeentscheid)

promote.yml (von Hand, Version X.Y.Z)
  Job gates (environment: staging)
     Protokoll prüfen ─ staging läuft genau diese Version ─ Smoke ─ environmentTest
  Job prod  (deploy.yml, environment: prod)    ← wartet auf Required Reviewer
     Protokoll prüfen ─ Credentials ─ Änderungserkennung ─ Deploy ─ Smoke ─ environmentTest
```

- **Dasselbe Artefakt.** Prod bekommt das Jar und das Frontend-Zip des GitHub-Releases, nichts wird neu gebaut. Beleg: Die SHA-256-Prüfsumme von `/opt/tictactest/current.jar` ist auf staging und prod identisch (`docs/nachweise/checksum-1.7.0.txt`).
- **Ein Workflow für beide Umgebungen.** `deploy.yml` hat den Eingabewert `environment` (staging oder prod). Der Job setzt `environment: ${{ inputs.environment }}` und liest daher `INSTANCE_ID`, `VERSION_URL` und `FRONTEND_URL` aus der gewählten Umgebung. Pro Umgebung gilt `concurrency: deploy-<umgebung>`: Zwei Deployments auf dieselbe Umgebung laufen nie gleichzeitig.
- **Änderungserkennung gegen die laufende Version.** `scripts/detect-changes.sh` fragt die Version ab, die in der **Zielumgebung** läuft, und vergleicht dagegen (nicht gegen den vorherigen Tag). Läuft schon dieselbe Version, wird nichts deployt. Ist die laufende Version unbekannt (leere Instanz), wird alles deployt. Damit bekommt prod beim ersten Release nach längerer Zeit alle Änderungen, auch wenn staging dazwischen mehrere Versionen gesehen hat.
- **Schutz von prod, zwei Ebenen.** (1) Das Skript `scripts/check-approval.sh` verlangt in `docs/abnahme/<Version>.md` auf `origin/main` die Zeile `Freigabeentscheid: freigegeben`. Bei `abgelehnt` oder fehlendem Protokoll bricht der Workflow ab, auch bei einem manuellen `Deploy` nach prod. Bei einer Promotion darf das Datum des Protokolls höchstens 5 Tage alt sein. (2) Das GitHub Environment `prod` verlangt einen Required Reviewer (hier die einzige Person im Projekt, "Prevent self-review" ist ausgeschaltet, weil es nur eine Person gibt, und "Allow administrators to bypass" ist ebenfalls ausgeschaltet) und erlaubt Deployments nur vom Branch `main` und von Tags `v*`.
- **Staging läuft mit genau dem Release, das promotet wird.** Der Job `gates` bringt staging auf die Version, bevor prod an die Reihe kommt. Eine abgenommene Version ist dadurch auch die, die in den Gates getestet wurde.
- **Zugangsdaten.** Die AWS-Secrets bleiben Repository-Secrets (gleiches Lab-Konto). Weder Skripte noch Workflows enthalten Zugangsdaten, nichts wird ausgegeben.

### Abgelaufene Zugangsdaten zwischen Deployment auf staging und Freigabe

*Frage: Staging ist deployt, die Abnahme dauert, und die Lab-Session läuft ab. Was passiert bei der Promotion?*

Die Zugangsdaten gelten nur für eine Lab-Session. Je nach Zeitpunkt zeigt sich das an zwei Stellen:
- **Beim Start der Promotion** schlägt im Job `gates` der Schritt `Check AWS credentials` fehl. Der Job `prod` startet nicht (`needs: gates`).
- **Nach der Freigabe**, wenn die Zugangsdaten zwischen `gates` und der Freigabe abgelaufen sind: Der Job `prod / deploy` startet, scheitert aber als Erstes im Schritt `Check AWS credentials` mit `ExpiredToken`. Es wurde nichts deployt, prod bleibt unverändert.

Vorgehen: Lab starten, Lab-Seite neu laden (F5, sonst sind noch die alten Werte sichtbar), die drei Repository-Secrets ersetzen und den fehlgeschlagenen Lauf mit "Re-run failed jobs" wiederholen. Eine Instanz wurde nicht verändert, deshalb braucht es keinen Rollback. Bei prod verlangt GitHub nach dem Wiederholen eine neue Freigabe [Likely]. Dasselbe ist beim Release 1.7.0 auf staging passiert: `Check AWS credentials` meldete `ExpiredToken`, nach dem Ersetzen der Secrets lief "Re-run failed jobs" grün (Belege: [Fehler](img/21-release-1.7.0-credentials-abgelaufen.png), [grün](img/22-release-1.7.0-deploy-staging.png)). Das Alter des Abnahmeprotokolls (höchstens 5 Tage) läuft währenddessen weiter.

### Hotfix: Notfall-Anleitung

Ziel: Ein Fehler auf prod wird behoben, ohne die Version mitzuziehen, die gerade auf staging in der Abnahme ist. Der Hotfix geht von der Version aus, die auf prod läuft, nicht von `main`.

1. **Branch von der prod-Version abzweigen**, nicht von `main`: `git switch -c hotfix/X.Y.Z+1 vX.Y.Z` (Tag der Version, die auf prod läuft).
2. **Zuerst ein Test, der den Fehler zeigt** (rot, eigener Commit), danach die Korrektur (grün). `./gradlew test` lokal.
3. **`CHANGELOG.md`**: Eintrag für die Hotfix-Version, nur die Korrektur.
4. **Branch pushen und Tag auf dem Hotfix-Branch setzen** (`vX.Y.Z+1`). `release.yml` erlaubt Tags auf `hotfix/*` und markiert das Release nicht als "Latest" (`--latest=false`). Danach läuft das Deployment auf staging mit Smoke-Tests und `environmentTest`.
5. **Kurze Prüfung auf staging.** Dabei wird die Version überschrieben, die gerade in der Abnahme war. Sie muss danach wieder eingespielt werden (Schritt 8).
6. **Hotfix-Protokoll** `docs/abnahme/X.Y.Z+1.md` mit `Freigabeentscheid: freigegeben` per Pull Request nach `main` bringen. Das Skript liest das Protokoll von `origin/main`. Die volle Abnahme entfällt (Gate G5.1) und wird innerhalb eines Arbeitstags nachgeholt.
7. **Promote** mit der Hotfix-Version starten und in der Umgebung `prod` freigeben.
8. **Aufräumen:** Das Release, das auf staging war, mit `Deploy` (staging) wieder einspielen. Den Hotfix-Branch per Pull Request nach `main` mergen, damit der Fix im nächsten Release enthalten ist.

Stand: Der Ablauf wurde am 14.12.2026 mit dem Hotfix 1.7.1 durchgespielt (Nachweis im Abschnitt "Nachweise Promotion (324-3)", Fall 4). Konkret war es so: Auf prod lief 1.7.0, auf staging lag 1.8.1 in der Abnahme. Der Hotfix ging vom Tag `v1.7.0` aus (Branch `hotfix/1.7.1`), die Korrektur betraf den Tippfehler im Prompt (F-05). Der Hotfix überschrieb staging, danach wurde staging mit `Deploy` (Environment `staging`, Version 1.8.1) wieder auf den Stand der Abnahme gebracht. Der Hotfix-Branch wurde zuletzt per Pull Request nach `main` gemergt. Dabei gab es einen Konflikt in `CHANGELOG.md` (beide Seiten hängen am Ende einen Eintrag an), der von Hand aufgelöst wurde: Die Einträge stehen jetzt in der Reihenfolge der Versionen.

### Hotfix-Release: Beobachtungen zu den Annahmen

- **Tag nicht auf `main`:** `release.yml` akzeptiert Tags auf `main` und auf `origin/hotfix/*`. Der Tag `v1.7.1` lag auf `hotfix/1.7.1`, der Lauf `Release` #13 war grün. Ein Tag auf einem anderen Branch bricht ab (Gate G2.3).
- **Änderungserkennung mit Hotfix-Tag:** Sie vergleicht gegen die Version, die in der Zielumgebung läuft, nicht gegen die höchste oder zuletzt erstellte Version. Auf prod (läuft 1.7.0): `v1.7.0..v1.7.1`, nur das Backend ist geändert. Auf staging (lief 1.8.1) wurde `v1.8.1..v1.7.1` verglichen, dabei wurde nur das Backend neu deployt und das Frontend blieb auf 1.8.1, weil der Text von `index.html` in beiden Versionen gleich ist. Ein Vergleich nur nach Versionsnummern hätte hier falsche Annahmen getroffen: Die Hotfix-Version ist kleiner als die Version auf staging.
- **"Latest":** Ein Hotfix auf einer älteren Version darf nicht als neuestes Release erscheinen. `release.yml` markiert Hotfix-Releases mit `--latest=false`, "Latest" blieb bei `v1.8.1` (Beleg: [Releases](img/42-releases-latest-bleibt-1.8.1.png)).
- **Changelog:** Der Branch geht von `v1.7.0` aus und kennt 1.8.0 und 1.8.1 nicht. Sein Eintrag 1.7.1 enthält darum nur die Korrektur. Beim Merge nach `main` entsteht ein Konflikt, weil beide Seiten am Ende der Datei einen Eintrag anhängen. Er wird von Hand aufgelöst, die Einträge stehen in der Reihenfolge der Versionen (1.7.0, 1.7.1, 1.8.0, 1.8.1).
- **Protokoll und Alter:** Das Skript `check-approval.sh` liest das Protokoll von `origin/main`. Das Hotfix-Protokoll muss deshalb zuerst per Pull Request auf `main`, bevor `Promote` läuft.
- **Beobachtung zu GitHub:** Der erste Lauf `Promote` #5 blieb beim Job `prod / deploy` über vier Minuten in der Warteschlange, ohne dass ein anderer Lauf blockierte. Nach dem Abbrechen und Neustart (`Promote` #6) lief alles normal. Eine genaue Ursache habe ich nicht gefunden, ich vermute ein Problem bei der Zuteilung durch GitHub.

## Änderungen zwischen Releases erkennen

**Pfade.** Zum Backend (Jar) gehören `src/`, `build.gradle`, `settings.gradle`, `gradle.properties`, `gradlew*` und `gradle/`. Zum Frontend gehört `frontend/`. Dateien, die beides betreffen (zum Beispiel `build.gradle`, Start-Skripte), lösen das Backend aus, weil sie das Jar verändern. Reine Doku (`docs/`, `*.md`) und Workflow-Dateien lösen kein Deployment aus. Eine Änderung an einer Workflow-Datei verändert die Applikation nicht, sie wird beim nächsten Release wirksam, weil dort die neue Datei läuft.

**Vergleich mit dem vorherigen Release-Tag, nicht mit dem letzten Commit.** Der Befehl ist `git describe --tags --abbrev=0 --match 'v*' "$TAG^"` (der letzte `v*`-Tag vor dem aktuellen) und `git diff --name-only <vorheriger-tag> <aktueller-tag>`. Begründung: Zwischen zwei Releases liegen meist mehrere Commits. Der letzte Commit würde nur die letzte Änderung zeigen, eine Änderung im Backend vor drei Commits ginge verloren und würde nie deployt. Der Tag-Vergleich liefert alles, was seit dem letzten Release dazugekommen ist. Wurde ein Release abgelehnt oder nie deployt, deployt das nächste Release alles, weil der Vergleich über den vorherigen Tag läuft und nicht über den zuletzt erfolgreich deployten.

**Erster Release.** Gibt es keinen vorherigen Tag, deployt die Pipeline Backend und Frontend.

**Warum kein `paths`-Filter.** Der `paths`-Filter von GitHub Actions bezieht sich auf die Dateien eines einzelnen Push-Ereignisses. Ein Tag-Push ist nur ein Verweis auf einen Commit, der Filter sieht daher nicht, was seit dem letzten Release dazugekommen ist. Zudem hilft er nur beim Auslösen eines Workflows, nicht bei der Entscheidung zwischen Backend und Frontend innerhalb des Workflows.

**Technik.** `actions/checkout` mit `fetch-depth: 0` holt die ganze Historie samt Tags, sonst fehlt der vorherige Tag. Der Job `changes` gibt `backend` und `frontend` als Job-Outputs aus, der Job `deploy` wertet sie mit `if:` aus.

## Backend deployen

- Das Jar wird mit `tictactest-deploy backend <version>` auf die Instanz gebracht (Download vom Release, Symlink `current.jar`, Dienst-Neustart). Die Instanz wird nicht neu erstellt.
- **Versionsprüfung:** Der Workflow fragt `VERSION_URL` bis zu 24 mal im Abstand von 5 Sekunden (zwei Minuten) ab und vergleicht mit der erwarteten Version. Meldet die Instanz sie nicht, schlägt der Workflow fehl.
- **Keine parallelen Deployments:** `concurrency: group: deploy-tictactest, cancel-in-progress: false`. Ein zweites Deployment wartet, bis das erste fertig ist, und wird nicht abgebrochen.
- **Spielerinnen und Spieler beim Neustart:** Jeder Besucher hat eine eigene JVM, die ttyd beim Verbindungsaufbau startet. Der Neustart des Dienstes beendet ttyd samt den laufenden Spielen, die Partie bricht ab. Verhindern liesse sich das mit einem geordneten Auslaufen (neue Verbindungen auf die neue Version, laufende Partien dürfen enden, erst dann alte Prozesse beenden) oder mit zwei Instanzen hinter einem Load Balancer (Blue/Green). Hier ist es nur beschrieben, nicht umgesetzt.
- **Version nach einem Neustart:** Das Skript setzt den Symlink `/opt/tictactest/current.jar` und der systemd-Dienst startet immer `current.jar`. Nach dem Neustart der Instanz im Learner Lab läuft deshalb dieselbe Version (siehe Experiment 1).
- **Kaputtes Jar erkennen:** `version.txt` wird vor dem Neustart geschrieben, und ttyd startet das Jar erst bei der ersten Verbindung. Die Versionsprüfung allein würde ein Jar, das sich nicht starten lässt, nicht erkennen. Deshalb läuft nach dem Backend-Deployment der Schritt `Smoke test jar on instance` (Skript `scripts/smoke-jar.sh`, per SSM auf der Instanz). Er startet `java -jar /opt/tictactest/current.jar` mit leerer Eingabe (Zeitlimit 20 s) und lässt den Workflow fehlschlagen, wenn Java das Jar oder die Hauptklasse nicht laden kann (`Invalid or corrupt jarfile`, `Could not find or load main class`, `no main manifest attribute`, `UnsupportedClassVersionError`, `NoClassDefFoundError`). Der Test ist bewusst klein: Er prüft, dass das Programm startet, nicht dass es fehlerfrei spielt (das leisten die Tests im Release). Das defekte Release bleibt auf der Instanz, bis man mit `Deploy` die letzte funktionierende Version einspielt (Rollback). Das ist bewusst kein automatischer Rollback: Ein automatisches Zurückrollen würde einen Fehler verdecken.

## Frontend deployen

- `tictactest-deploy frontend <version>` ersetzt den Inhalt von `/var/www/frontend` durch das Archiv des Releases. Dateien, die es nicht mehr gibt, werden gelöscht.
- **Konfiguration der Infrastruktur:** `config.js` gehört `user_data`, steht nicht im Archiv und wird beim Löschen ausgenommen (`-not -name config.js`). Sie überlebt daher jedes Frontend-Deployment. Würde das Deployment sie löschen, kennte das Frontend die Adresse der Web-Konsole nicht mehr und das Spiel liesse sich nicht starten. Zusätzlich ist es nicht möglich, dass das Archiv sie überschreibt, weil sie nicht darin liegt.
- **Prüfung:** Der Workflow fragt `FRONTEND_URL/frontend-version.txt` ab (mit Zeitstempel gegen Caching) und vergleicht mit der Version.

## Gezielt eine Version deployen (Rollback)

Der Workflow `Deploy` lässt sich im Actions-Tab mit "Run workflow" und einer Version (z. B. `1.2.0`) starten. Es werden Backend und Frontend dieser Version deployt, ohne Änderungserkennung. Das funktioniert für jede veröffentlichte Version, weil die Artefakte im Release liegen und nicht neu gebaut werden.

- **Kaputtes Release:** Die Pipeline erkennt es über den Smoke-Test (oben) oder weil die Version nicht gemeldet wird. Danach deployt man die letzte funktionierende Version. Dauer: etwa eine Minute für den Workflow.
- **Nach `tofu destroy` und `tofu apply`:** Die Instanz ist neu und leer. Die Variablen `INSTANCE_ID` (neue Instanz) und, falls die Elastic IP wechselt, `VERSION_URL` und `FRONTEND_URL` müssen angepasst werden. Dann startet man `Deploy` von Hand mit der aktuellen Version. Die Secrets müssen gültig sein.

## Nachweise (Teil 6)

Die Läufe stehen im Actions-Tab des Repositories (https://github.com/kjn09/450-tictactest-mvk/actions). Zu jedem Fall gehört ein Lauf und der Beleg der Version (am 13.12.2026 durchgeführt).

| Fall | Release / Lauf | Beobachtung |
|---|---|---|
| Nur Frontend | v1.3.0 | Frontend 1.3.0, Backend blieb 1.2.0. Der Job `changes` meldete `Backend deployen: false`. |
| Nur Backend | v1.4.0 (`Release` #6) | Log: `Vergleiche v1.3.0..v1.4.0`, `Backend deployen: true`, `Frontend deployen: false`. Die Schritte `Deploy frontend` und `Verify frontend version` wurden übersprungen. `version.txt` zeigte `1.4.0`.. Belege: [Änderungserkennung](img/1-backend-only-changes-v1.4.0.png), [Versionsprüfung](img/2-backend-only-verify-smoke-v1.4.0.png), [Frontend übersprungen](img/3-backend-only-deploy-frontend-uebersprungen-v1.4.0.png) |
| Beides | v1.5.0 (`Release` #7) | Log: `Vergleiche v1.4.0..v1.5.0`, beide `true`. Alle Schritte grün, `version.txt` `1.5.0`, Footer "Backend: 1.5.0 · Frontend: 1.5.0", Überschrift orange.. Belege: [Änderungserkennung](img/4-beides-changes-v1.5.0.png), [Deploy-Schritte](img/5-beides-deploy-gruen-v1.5.0.png), [version.txt](img/6-beides-version-txt-v1.5.0.png), [Hauptseite](img/7-beides-hauptseite-v1.5.0.png) |
| Push auf `main` ohne Tag | Merge von PR #12 | Es liefen nur `Run Tests` (#66) und `Coverage History` (#29), kein `Release` und kein `Deploy`.. Beleg: [Actions-Liste](img/8-push-main-ohne-tag.png) |
| Rollback | `Deploy` #1 (von Hand, Version 1.3.0) | Log: `Manuelles Deployment: Backend und Frontend werden deployt.` `Verify backend version` meldete `1.3.0`. Alle Schritte grün, 43 s.. Belege: [Änderungserkennung](img/9-rollback-changes.png), [Versionsprüfung](img/10-rollback-deploy-verify.png) |
| Kaputtes Release | v1.6.0 (`Release` #8) | Tests und Build waren grün (das Jar wird erst im Schritt `Build executable JAR` gebaut, die Tests rufen `main()` direkt auf). `Verify backend version` war ebenfalls grün, weil `version.txt` vor dem Start geschrieben wird. Der Schritt `Smoke test jar on instance` schlug fehl mit `Could not find or load main class ...TicTacToeMainDefekt` und `JAR_DEFEKT`. `Deploy frontend` wurde übersprungen. Rollback mit `Deploy` #2 (von Hand), Dauer 40 s. Behoben mit v1.6.1 (`Main-Class` wiederhergestellt).. Belege: [Smoke-Test rot](img/11-kaputtes-release-smoketest-rot-v1.6.0.png), [Rollback-Läufe](img/12-rollback-nach-kaputtem-release.png), [Fix v1.6.1 Hauptseite](img/13-fix-v1.6.1-hauptseite.png), [Fix v1.6.1 version.txt](img/14-fix-v1.6.1-version-txt.png) |
| Abgelaufene Credentials | `Deploy` #3 | `AWS_SESSION_TOKEN` absichtlich ungültig gesetzt. Der Schritt `Check AWS credentials` schlug fehl (`The security token included in the request is invalid`) mit der Meldung zum Vorgehen, alle weiteren Schritte wurden übersprungen. Nach dem Ersetzen der Secrets und "Re-run" lief derselbe Lauf grün (40 s).. Belege: [Lauf rot](img/15-credentials-abgelaufen-rot.png), [Re-run grün](img/16-credentials-erneuert-gruen.png) |

**Erkenntnis aus dem kaputten Release:** Eine Versionsprüfung allein reicht nicht. Sie war grün, obwohl sich das Jar nicht starten liess. Erst der Smoke-Test auf der Instanz hat den Fehler erkannt. Die Zeit bis wieder eine funktionierende Version läuft, betrug mit manuellem Rollback unter einer Minute (Workflow-Laufzeit), zuzüglich der Zeit, bis der Fehler bemerkt und der Rollback gestartet wird.

## Nachweise Promotion (324-3)

Die Läufe stehen im Actions-Tab (https://github.com/kjn09/450-tictactest-mvk/actions), am 14.12.2026 durchgeführt.

| Fall | Lauf | Beobachtung |
|---|---|---|
| 1 Normale Promotion 1.7.0 | `Release` #10, `Promote` #1 | Release 1.7.0 wurde auf staging deployt (Smoke und `environmentTest` grün), Abnahme in 2 min 26 s, Protokoll `docs/abnahme/1.7.0.md` auf `main`. `Promote` #1: Job `gates` grün (26 s), `prod / deploy` wartete auf die Freigabe, nach der Freigabe grün (42 s), `environmentTest` auf prod: TZ-U01, U02, U04, U05, U06, U07 bestanden, TZ-U03 übersprungen (gilt nur für staging). Belege: [Warten auf Freigabe](img/23-promote-1.7.0-wartet-auf-freigabe.png), [prod-Deployment mit Tests](img/24-promote-1.7.0-prod-deploy-environmenttest.png), [prod im Browser](img/25-prod-1.7.0.png), Prüfsumme in `docs/nachweise/checksum-1.7.0.txt` (identisch auf staging und prod). |
| 2 Abgelehnter Release | Release 1.8.0 (`Release` #11), `Promote` #2, `Deploy` #7, Release 1.8.1 (`Release` #12), `Promote` #3 | **1.8.0:** Die Änderungserkennung auf staging deployte nur das Frontend (Backend `1.7.0` unverändert, Frontend geändert). Die Abnahme fand den Fehler F-06 (Text nennt die Felder 1 bis 9, das Spiel 0 bis 8), den kein automatischer Test erkannte. Protokoll `docs/abnahme/1.8.0.md`: `Freigabeentscheid: abgelehnt`. `Promote` #2 mit 1.8.0 scheiterte im Schritt "Gate Abnahmeprotokoll" (`Version 1.8.0 wurde bei der Abnahme abgelehnt … Sie darf nicht nach prod, auch nicht manuell.`), der Job `prod` startete nicht. Auch das manuelle `Deploy` #7 (Environment `prod`, Version 1.8.0) wurde gestoppt: Die Freigabe im Environment wurde erteilt, trotzdem scheiterte der Schritt "Gate Freigabe (nur prod)" mit derselben Meldung, alle Deploy-Schritte wurden übersprungen. Prod blieb auf 1.7.0. **Korrektur (test-first):** Zuerst der Regressionstest `FrontendTextTest`, er war rot (lokal: `docs/nachweise/regressionstest-f06-rot.txt`, CI: `Run Tests` #104), danach die Korrektur und Release 1.8.1 (`Release` #12). Abnahme 1.8.1 in 2 min 2 s, `freigegeben`. `Promote` #3: Auf prod erkannte die Änderungserkennung (prod lief auf 1.7.0, Vergleich `v1.7.0..v1.8.1`) Backend geändert (wird deployt) und Frontend unverändert (übersprungen), denn die Änderungen seit 1.7.0 betreffen nur `src/` (Test). `version.txt` auf prod meldete danach `1.8.1`. Belege: [Änderungserkennung 1.8.0](img/26-release-1.8.0-aenderungserkennung.png), [Abnahme 1.8.0](img/27-abnahme-1.8.0-staging.png), [Promote #2 rot](img/28-promote-1.8.0-abgelehnt-gates-rot.png), [Deploy #7 wartet](img/29-deploy-prod-1.8.0-wartet-auf-review.png), [Deploy #7 rot](img/31-deploy-prod-1.8.0-gate-rot.png), [Run Tests rot](img/30-run-tests-rot-f06.png), [Release 1.8.1](img/32-release-1.8.1-gruen.png), [Abnahme 1.8.1](img/33-abnahme-1.8.1-staging.png), [Promote #3 wartet](img/34-promote-1.8.1-wartet-auf-freigabe.png), [Änderungserkennung prod](img/35-promote-1.8.1-prod-aenderungserkennung.png) |
| 3 Gate schlägt fehl | `Promote` #4 | Auf staging wurde nginx per SSM gestoppt (`systemctl stop nginx`), danach `Promote` mit 1.8.1 gestartet. Der Job `gates` scheiterte im Schritt "Gate staging läuft mit genau diesem Release": Ohne nginx waren die laufenden Versionen nicht lesbar (`Backend '', Frontend ''`), die Meldung lautete `staging läuft nicht mit dem Stand von Version 1.8.1. Erst auf staging deployen und abnehmen.` Smoke-Test, Umgebungsprüfung und der Job `prod` wurden übersprungen. Es gab keine Möglichkeit zur Freigabe. Die Pipeline stoppt also schon, wenn der Zustand von staging nicht lesbar ist, und rät nicht. Danach wurde nginx wieder gestartet, staging war wieder erreichbar. Beleg: [Promote #4 rot](img/36-promote-gate-rot-staging-nginx-gestoppt.png) |
| 4 Hotfix | Hotfix 1.7.1: `Run Tests` #115, `Release` #13, `Promote` #5 (hing in der Warteschlange, abgebrochen) und #6, `Deploy` #9 | Ausgangslage: Prod lief auf 1.7.0 (nach dem Rollback), staging auf 1.8.1 in der Abnahme. Branch `hotfix/1.7.1` vom Tag `v1.7.0`. **Test zuerst:** Der bestehende Test `HumanPlayerTest.asksForTheNextMoveOfTheGivenColor` hielt den Tippfehler fest und wurde auf den richtigen Satz geändert, er war rot (`docs/nachweise/hotfix-1.7.1-test-rot.txt`, CI `Run Tests` auf dem Branch), danach folgte die Korrektur in `HumanPlayer.java`. Tag `v1.7.1` auf dem Hotfix-Branch: `Release` #13 lief grün (Tag nicht auf `main`, aber auf `hotfix/*`), deployte auf staging, das Release wurde nicht als "Latest" markiert (Latest blieb `v1.8.1`). Auf staging stand danach "Backend: 1.7.1 · Frontend: 1.8.1". Das Hotfix-Protokoll `docs/abnahme/1.7.1.md` (verkürzt, `freigegeben`) kam per Pull Request auf `main`, die volle Abnahme wurde am selben Tag nachgeholt (2 min 3 s, alles bestanden). `Promote` #6: `gates` grün, Freigabe im Environment `prod`. Auf prod erkannte die Änderungserkennung (Backend `1.7.0`, Frontend `1.7.0`, neu `1.7.1`) Backend geändert und Frontend unverändert. `version.txt` meldete `1.7.1`, im Browser stand "Backend: 1.7.1 · Frontend: 1.7.0 · Umgebung: prod" und der Prompt war korrekt. Danach wurde staging mit `Deploy` #9 wieder auf 1.8.1 gebracht und der Hotfix-Branch nach `main` gemergt. Belege: [Test rot](img/39-hotfix-test-rot.png), [Release 1.7.1](img/40-hotfix-release-1.7.1-gruen.png), [Staging 1.7.1](img/41-hotfix-staging-1.7.1.png), [Latest bleibt 1.8.1](img/42-releases-latest-bleibt-1.8.1.png), [Promote gates grün](img/43-promote-hotfix-1.7.1-gates-gruen.png), [prod-Deployment](img/44-hotfix-1.7.1-prod-deploy.png), [prod im Browser](img/45-hotfix-prod-browser.png), [staging zurück auf 1.8.1](img/46-staging-zurueck-deploy-1.8.1.png), [staging im Browser](img/47-staging-zurueck-1.8.1.png) |
| 5 Rollback auf prod | `Deploy` #8 (von Hand) | Prod lief auf 1.8.1, Ziel war die früher freigegebene Version 1.7.0 (`Deploy`, Environment `prod`, Version 1.7.0). Der Lauf wartete auf die Freigabe im Environment `prod`, danach lief er grün (52 s). Das Gate prüft im Modus `manual` das Protokoll (1.7.0 ist `freigegeben`, keine Altersgrenze) und lehnt abgelehnte Versionen ab (siehe Fall 2). `version.txt` auf prod meldete danach `1.7.0`. Belege: [wartet auf Freigabe](img/37-rollback-prod-1.7.0-wartet-auf-freigabe.png), [erfolgreich](img/38-rollback-prod-1.7.0-erfolgreich.png) |

## Reflexion und Promotion-Strategie

**Weg einer Änderung.**
- Frontend-Änderung: Commit → Pull Request → `main` → Tag `vX.Y.Z` → Release-Workflow (Tests, Zip) → `changes` meldet `frontend=true` → Frontend wird per SSM deployt → `frontend-version.txt` prüft.
- Backend-Änderung: derselbe Weg, aber `backend=true`: Jar wird deployt, der Dienst startet neu, `version.txt` prüft.

**Automatisiert und manuell.** Automatisiert sind Tests, Build, Release, Änderungserkennung, Deployment und Versionsprüfung. Manuell sind `tofu apply` (nur bei Infrastrukturänderung), das Erneuern der Secrets in jeder Lab-Session und das Anpassen der Variablen nach einer Neuerstellung.

**Umgebungen.** Für dev, staging und prod bräuchte man dieselbe OpenTofu-Konfiguration dreimal mit eigenem State. Gleich bleiben: Aufbau (Instanz, Elastic IP, Security Group, `user_data`). Unterschiedlich sind Namen und Tags, die Instanz-Grösse, die erlaubten Quell-IPs, die Adresse (eigene Elastic IP je Umgebung) und die Variablen in GitHub (je Umgebung eigene Werte unter gleichen Namen über GitHub Environments). Technisch geht das mit einem Modul und je einem Ordner pro Umgebung oder mit Workspaces. Details stehen in `docs/environments.md`.

**Promotion von dev über staging nach prod.**
- Es wird **dasselbe Artefakt** weitergereicht und nicht pro Umgebung neu gebaut. Nur dann wurde in staging genau das getestet, was in prod läuft. Ein neuer Build könnte (andere Abhängigkeit, anderer Compiler-Stand) etwas anderes ergeben.
- Ausgelöst wird die Promotion nach staging durch den Tag (automatisch). Nach prod erst nach bestandenen Prüfungen, durch einen manuellen Schritt.
- Vor prod muss in staging ein Smoke-Test bestehen (Frontend erreichbar, Version stimmt, Web-Konsole startet ein Spiel). Zusätzlich laufen Unit-Tests und e2eTest im Release.
- Nach prod darf nur, wer als **Required Reviewer** im GitHub Environment `prod` eingetragen ist. Ausserdem können Deployments dort auf Tags `v*` beschränkt werden.
- **Änderungserkennung bei mehreren Umgebungen:** Die Umgebungen können unterschiedlich weit hinterherhinken (staging hat v1.4.0, prod noch v1.2.0). Der Vergleich gegen den vorherigen Release-Tag würde dann Änderungen von v1.3.0 für prod übersehen. Für prod muss der Vergleich gegen die **in dieser Umgebung laufende Version** erfolgen (z. B. aus `version.txt` der Zielumgebung) statt gegen den vorherigen Tag. Das ist in `docs/environments.md` ausgeführt.
