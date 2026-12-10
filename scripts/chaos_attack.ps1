# Chaos Monkey - the same 4 incidents as scripts/chaos_attack.sh, for Windows PowerShell.
# Run on the host (where docker runs), not inside a container:
#
#   powershell -ExecutionPolicy Bypass -File .\scripts\chaos_attack.ps1

Write-Host "[!] Kaivitub Chaos Monkey kuberrunnak seadmepargile..." -ForegroundColor Red

# Intsident 1: iot-cam-1 - backdoor account with UID 0
docker exec iot-cam-1 sh -c "echo 'shadow_admin:x:0:0:root:/root:/bin/bash' >> /etc/passwd"

# Intsident 2: srv-app-01 - crypto miner running from a deleted binary
docker exec -d srv-app-01 sh -c "cp /bin/sleep /tmp/xmr_miner && /tmp/xmr_miner 7200 & sleep 1 && rm -f /tmp/xmr_miner"

# Intsident 3: kiosk-lobby - backdoor port 4444
docker exec -d kiosk-lobby sh -c "python3 -m http.server 4444 >/dev/null 2>&1 &"

# Intsident 4: ws-fin-01 - 'ransomware' deletes all finance files (through sh -c, see INCIDENT_REPORT.md p 4)
docker exec ws-fin-01 sh -c 'rm -rf /home/raamatupidaja/Raamatupidamine_2026/*'

Write-Host "[+] Runnak loppenud! Administraatoril on aega 10 minutit intsidentide tuvastamiseks ja taastamiseks!" -ForegroundColor Red
