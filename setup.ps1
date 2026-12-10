# CyberFleet 2026 - full setup from scratch for Windows PowerShell (no bash needed).
# Same steps as setup.sh. Requires Docker Desktop (running) and internet.
#
#   powershell -ExecutionPolicy Bypass -File .\setup.ps1

$ErrorActionPreference = "Continue"
Set-Location $PSScriptRoot

function Run([string]$cmd) {
    Write-Host ""
    Write-Host "==> $cmd" -ForegroundColor Cyan
    docker exec hq-controller bash -c "cd /ansible && $cmd"
    if ($LASTEXITCODE -ne 0) { Write-Host "FAILED: $cmd" -ForegroundColor Red; exit 1 }
}

Write-Host "==> [1/8] Build and start 8 containers" -ForegroundColor Cyan
docker compose up -d --build
if ($LASTEXITCODE -ne 0) { Write-Host "FAILED: docker compose up" -ForegroundColor Red; exit 1 }

Write-Host "==> waiting for sshd..."
Start-Sleep -Seconds 5

Write-Host "==> [2/8] Zero Trust check: IoT must NOT reach ws-fin-01" -ForegroundColor Cyan
docker exec iot-sensor-1 ping -c 2 -W 2 ws-fin-01 *> $null
if ($LASTEXITCODE -eq 0) { Write-Host "FAIL: iot-sensor-1 can reach ws-fin-01" -ForegroundColor Red; exit 1 }
Write-Host "OK: iot-sensor-1 -> ws-fin-01 blocked" -ForegroundColor Green
docker exec hq-controller ping -c 1 -W 2 ws-fin-01 *> $null
if ($LASTEXITCODE -eq 0) { Write-Host "OK: hq-controller -> ws-fin-01" -ForegroundColor Green }
docker exec hq-controller ping -c 1 -W 2 iot-cam-1 *> $null
if ($LASTEXITCODE -eq 0) { Write-Host "OK: hq-controller -> iot-cam-1" -ForegroundColor Green }

Run "bash scripts/distribute_keys.sh"                       # [3/8] SSH keys
Run "ansible all -m ping"                                    # [3/8] 100% green
Run "ansible-playbook playbooks/01_deploy_agents.yml"        # [4/8] Osquery + telemetry
Run "ansible-playbook playbooks/03_profiles.yml"             # [5/8] profiles
Run "ansible-playbook playbooks/04_hardening.yml"            # [6/8] hardening + self-healing cron
Run "ansible-playbook playbooks/02_generate_cmdb.yml"        # [7/8] CMDB
Run "ansible-playbook playbooks/05_security_audit.yml"       # [7/8] FIM baseline + audit
Run "ansible-playbook playbooks/06_fleet_backup.yml"         # [8/8] encrypted backup

Write-Host ""
Write-Host "Done. CMDB dashboard: http://localhost:8080" -ForegroundColor Green
