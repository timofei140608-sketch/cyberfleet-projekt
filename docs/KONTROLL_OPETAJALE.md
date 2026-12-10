# CyberFleet 2026 — kontrolljuhend õpetajale

See juhend aitab projekti oma arvutis samm-sammult üle kontrollida.
Iga kontrolli juures on käsk ja **oodatav tulemus**. Kontroll on jaotatud hindamismaatriksi
kriteeriumide järgi (KS 7.0, punkt 5). Kogu kontroll võtab umbes **20–30 minutit**.

## 0. Ettevalmistus (5–10 min)

**Vaja on:** Docker Desktop (Windows / macOS) või Docker Engine + Compose v2 (Linux), internetiühendus,
umbes 3 GB vaba kettaruumi. Töötab ka Apple Silicon (ARM) arvutitel.

1. Laadige projekt alla: GitHub → **Code → Download ZIP** ja pakkige lahti, või
   ```bash
   git clone https://github.com/timofei140608-sketch/cyberfleet-projekt.git
   cd cyberfleet-projekt
   ```
2. Käivitage kogu park nullist (esimesel korral 3–10 min):

   | Süsteem | Käsk |
   |---|---|
   | Linux / macOS / WSL / Git Bash | `bash setup.sh` |
   | Windows PowerShell (ilma bashita) | `powershell -ExecutionPolicy Bypass -File .\setup.ps1` |

   **Oodatav:** lõpus `Done. CMDB dashboard: http://localhost:8080`, kõigis `PLAY RECAP` ridades `failed=0`.

3. Avage brauseris **http://localhost:8080**.

> Kõik allolevad `docker ...` käsud töötavad samamoodi nii bashis kui ka PowerShellis.

---

## 1. Taristu ja võrgu arhitektuur (20 p)

| # | Käsk | Oodatav tulemus |
|---|---|---|
| 1.1 | `docker compose ps` | 8 konteinerit olekus `Up`: hq-controller, backup-vault, ws-dev-01, ws-fin-01, srv-app-01, kiosk-lobby, iot-sensor-1, iot-cam-1 |
| 1.2 | `docker exec srv-app-01 cat /etc/os-release` | Rocky Linux 9 (teised: Ubuntu 24.04, Debian 12, Alpine) |
| 1.3 | `docker exec iot-sensor-1 ping -c 2 ws-fin-01` | **ei tööta**: `bad address 'ws-fin-01'` (IoT ei näe raamatupidajat) |
| 1.4 | `docker exec iot-sensor-1 ping -c 2 backup-vault` | **ei tööta**: `bad address` |
| 1.5 | `docker exec hq-controller ping -c 2 ws-fin-01` | töötab, 0% packet loss |
| 1.6 | `docker exec hq-controller ansible all -m ping` | 7 × `SUCCESS` / `"ping": "pong"` (SSH Ed25519 võtmega, ilma paroolita) |

Failid: `docker-compose.yml`, `hosts.ini`, `ansible.cfg`, `scripts/distribute_keys.sh`.

## 2. IT-varahaldus (ITAM) ja CMDB portaal (20 p)

| # | Kontroll | Oodatav tulemus |
|---|---|---|
| 2.1 | Avage http://localhost:8080 | Tabel 8 seadmega: tsoon, IP, OS, tuum, CPU, RAM, pakettide arv (dpkg / rpm / apk), login-kasutajad, avatud pordid |
| 2.2 | `docker exec ws-dev-01 osqueryi --json "SELECT version FROM osquery_info;"` | Osquery versioon (5.x) |
| 2.3 | `docker exec iot-sensor-1 /usr/local/bin/cf-telemetry inventory` | JSON samade väljadega (Alpine'il Osquery puudub, asendus on `cf-telemetry`) |

Failid: `playbooks/01_deploy_agents.yml`, `playbooks/02_generate_cmdb.yml`, `playbooks/templates/cmdb.html.j2`.
Armatuurlaud uueneb automaatselt (cron iga 5 min; leht ise värskendub iga 60 s).

## 3. Kasutajaprofiilid (15 p)

| # | Käsk | Oodatav tulemus |
|---|---|---|
| 3.1 | `docker exec ws-dev-01 sudo -l -U arendaja` | `(ALL : ALL) ALL` — arendajal on sudo |
| 3.2 | `docker exec ws-dev-01 su - arendaja -c "git --version; htop --version"` | git ja htop on olemas |
| 3.3 | `docker exec ws-fin-01 su - raamatupidaja -c umask` | `0077` |
| 3.4 | `docker exec ws-fin-01 sudo -l -U raamatupidaja` | `not allowed to run sudo` |
| 3.5 | `docker exec ws-fin-01 ls -la /home/raamatupidaja/Raamatupidamine_2026` | kaust `drwx------`, failid `-rw-------` |
| 3.6 | `docker exec kiosk-lobby su - kiosk -c "cd /etc"` | `rbash: cd: restricted` |
| 3.7 | `docker exec kiosk-lobby su - kiosk -c "PATH=/usr/bin"` | `PATH: readonly variable` |

Failid: `playbooks/03_profiles.yml`, `profiles/dev`, `profiles/fin`, `profiles/kiosk`.

## 4. Küberkaitse, FIM ja krüpteeritud varundus (25 p)

**Karastamine:**

| # | Käsk | Oodatav tulemus |
|---|---|---|
| 4.1 | `docker exec hq-controller sshpass -p Passw0rd ssh -o StrictHostKeyChecking=no -o PubkeyAuthentication=no ansible@172.30.30.13 true` | `Permission denied (publickey)` — parooliga sisse ei saa |
| 4.2 | `docker exec iot-cam-1 sh -c "command -v telnet nc gcc \|\| echo puudub"` | `puudub` — ohtlikud tööriistad eemaldatud |
| 4.3 | `docker exec ws-fin-01 cat /etc/issue.net` | hoiatusbänner |

**Enesetervendamine (self-healing):**

```bash
docker exec iot-cam-1 sed -i 's/^PasswordAuthentication no/PasswordAuthentication yes/' /etc/ssh/sshd_config.d/00-cyberfleet.conf
docker exec iot-cam-1 grep PasswordAuthentication /etc/ssh/sshd_config.d/00-cyberfleet.conf
docker exec hq-controller ansible-playbook playbooks/04_hardening.yml
docker exec iot-cam-1 grep PasswordAuthentication /etc/ssh/sshd_config.d/00-cyberfleet.conf
```
**Oodatav:** `yes` → playbook (`changed` ainult iot-cam-1 juures) → `no`.
Sama playbooki käivitab cron iga 10 minuti järel: `docker exec hq-controller cat /etc/cron.d/cyberfleet`.

**Krüpteeritud varundus:**

| # | Käsk | Oodatav tulemus |
|---|---|---|
| 4.4 | `docker exec backup-vault ls -R /srv/backups` | 4 kausta (ws-fin-01, ws-dev-01, srv-app-01, iot-sensor-1), failid `.tar.gz.enc` + `.sha256` |
| 4.5 | `docker exec backup-vault sh -c "head -c 8 /srv/backups/ws-fin-01/*.enc"` | `Salted__` — OpenSSL AES-256 šifritekst |
| 4.6 | `docker exec backup-vault find / -name backup.key` | tühi — krüptovõti ei ole varundusserveris (ainult hq-controlleris) |

Failid: `playbooks/04_hardening.yml`, `playbooks/05_security_audit.yml`, `playbooks/06_fleet_backup.yml`.

## 5. „Chaos Monkey“ ja dokumentatsioon (20 p)

1. Käivitage rünnak (meie koopia ülesande skriptist või teie enda skript):

   | Süsteem | Käsk |
   |---|---|
   | bash | `bash scripts/chaos_attack.sh` |
   | PowerShell | `powershell -ExecutionPolicy Bypass -File .\scripts\chaos_attack.ps1` |

2. Avastamine:
   ```bash
   docker exec hq-controller ansible-playbook playbooks/05_security_audit.yml
   ```
   Värskendage http://localhost:8080 — **punased häired**:
   - `iot-cam-1`: BACKDOOR `shadow_admin` (UID 0) ja FIM `/etc/passwd` räsi muutus
   - `srv-app-01`: MALWARE `xmr_miner` kustutatud binaariga
   - `kiosk-lobby`: PORT 4444

3. Taaste:
   ```bash
   docker exec hq-controller ansible-playbook playbooks/07_incident_response.yml
   docker exec ws-fin-01 ls -l /home/raamatupidaja/Raamatupidamine_2026
   ```
   **Oodatav:** armatuurlaud on roheline, all on tabel tehtud tegevustega; raamatupidaja kaustas on taas 3 faili
   (taastatud AES-256 krüpteeritud varukoopiast backup-vault'ist).

> **Märkus ülesande ründeskripti kohta:** käsk `docker exec ws-fin-01 rm -rf …/*` (ilma `sh -c`)
> ei kustuta tegelikult midagi, sest `*` ei laiene ilma shellita. Meie koopias on see parandatud.
> 07 töötab mõlemal juhul. Täpsemalt: `INCIDENT_REPORT.md`, punkt 4.

**Dokumentatsioon:** `ARCHITECTURE.md` (võrguskeem, IP-plaan, rollid, turvameetmed),
`INCIDENT_REPORT.md` (rünnaku analüüs ja ajajoon), `docs/E-ITS.md` (E-ITS 2026 vastendus),
`docs/evidence/` (meeskonna testide ekraanipildid ja kontroll-nimekiri).

---

## Probleemid

| Sümptom | Lahendus |
|---|---|
| `setup` peatub `FAILED` | käivitage uuesti; kui ei aita: `docker compose down -v`, siis uuesti `setup` |
| `bad interpreter` / `\r` vead | ZIP-i asemel kasutage `git clone` (reavahetused LF) |
| PowerShell: skriptide käivitamine keelatud | kasutage käsku koos `-ExecutionPolicy Bypass`, nagu ülal |
| Port 8080 on hõivatud | `docker-compose.yml` → muutke `"8080:80"` näiteks `"8081:80"` |
| Armatuurlaud on tühi | käivitage 02 ja 05 või oodake 5 min (cron) |

## Puhastus

```bash
docker compose down -v
```
Kustutab kõik konteinerid, võrgud ja köited (võtmed, varukoopiad).
