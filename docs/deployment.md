# Deployment von TicTacTest

Stand: Auftrag 2 (manuelles Deployment). Secrets-Konzept, Pipeline, Ablaufdiagramme und Promotion-Strategie folgen in Auftrag 3.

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

## Security Group

| Port | Quelle | Begründung |
|---|---|---|
| 22 (SSH) | nur die eigene IP (`/32`) | Administration. Offene SSH-Ports werden im Internet schnell gescannt. |
| 80 (HTTP) | öffentlich | Frontend, das alle im Browser öffnen sollen. |
| 8080 (HTTP) | öffentlich | Web-Konsole und Versionsabfrage. Das Frontend im Browser muss sie erreichen. |
| 7682 | geschlossen | ttyd lauscht nur auf `127.0.0.1`, erreichbar nur über nginx. |

Ausgehend ist alles erlaubt (für Paket- und Release-Downloads).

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
