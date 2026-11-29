#!/bin/bash

function user-login-vless(){
while true; do
clear
DOMAIN=$(cat /etc/xray/domain 2>/dev/null)
[ -z "$DOMAIN" ] && DOMAIN=$(hostname -f 2>/dev/null)
SERVER_IP=$(curl -4 -s --max-time 3 https://api.ipify.org)

echo -e "${COLOR1}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${COLOR1}║${NC}${COLBG1}             ${WH}XRAY VLESS USER LOGIN${NC}             ${COLOR1}║${NC}"
echo -e "${COLOR1}╚══════════════════════════════════════════════════╝${NC}"
echo -e " ${WH}DOMAIN    :${NC} ${DOMAIN:-Unknown}"
echo -e " ${WH}SERVER IP :${NC} ${SERVER_IP:-Unknown}"
echo -e "${COLOR1}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e " ${WH}[1]${NC} Last 1 Hour"
echo -e " ${WH}[2]${NC} Last 6 Hours"
echo -e " ${WH}[3]${NC} Last 12 Hours"
echo -e " ${WH}[4]${NC} Last 24 Hours"
echo -e " ${WH}[5]${NC} Last 7 Days"
echo -e " ${WH}[0]${NC} Back to Menu"
echo -e "${COLOR1}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
read -rp " Select Period : " period

case "$period" in
1) HOURS=1; LABEL="1 HOUR" ;;
2) HOURS=6; LABEL="6 HOURS" ;;
3) HOURS=12; LABEL="12 HOURS" ;;
4) HOURS=24; LABEL="24 HOURS" ;;
5) HOURS=168; LABEL="7 DAYS" ;;
0) break ;;
*) echo "Invalid selection"; sleep 1; continue ;;
esac

clear
echo -e "${COLOR1}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${COLOR1}║${NC}${COLBG1}             ${WH}XRAY VLESS USER LOGIN${NC}             ${COLOR1}║${NC}"
echo -e "${COLOR1}╚══════════════════════════════════════════════════╝${NC}"
echo -e " DOMAIN : ${DOMAIN:-Unknown}"
echo -e " IP     : ${SERVER_IP:-Unknown}"
echo -e " PERIOD : $LABEL"
echo -e "${COLOR1}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

python3 - "$HOURS" <<'PYLOGIN'
import re, json, urllib.request, ipaddress, sys
from datetime import datetime, timedelta
from collections import defaultdict

hours = int(sys.argv[1])
since = datetime.now() - timedelta(hours=hours)
log = "/var/log/xray/access.log"
records = []

try:
    with open(log, errors="ignore") as f:
        for line in f:
            m = re.match(
                r'^(\d{4}/\d\d/\d\d \d\d:\d\d:\d\d)\s+'
                r'(\d{1,3}(?:\.\d{1,3}){3}):\d+\s+accepted.*?'
                r'email:\s*(\S+)', line
            )
            if not m:
                continue
            try:
                dt = datetime.strptime(m.group(1), "%Y/%m/%d %H:%M:%S")
                ip = str(ipaddress.ip_address(m.group(2)))
                if dt >= since:
                    records.append((ip, m.group(3), dt))
            except ValueError:
                pass
except OSError:
    print("ERROR: Access log tidak boleh dibaca.")
    raise SystemExit(1)

users = defaultdict(set)
counts = defaultdict(int)
last_seen = {}

for ip, user, dt in records:
    users[ip].add(user)
    counts[ip] += 1
    last_seen[ip] = max(last_seen.get(ip, dt), dt)

unique = sorted(users, key=lambda x: tuple(map(int, x.split("."))))
isp = {}

for i in range(0, len(unique), 100):
    try:
        req = urllib.request.Request(
            "http://ip-api.com/batch?fields=query,status,isp,org",
            data=json.dumps([{"query": x} for x in unique[i:i+100]]).encode(),
            headers={"Content-Type": "application/json"},
            method="POST"
        )
        with urllib.request.urlopen(req, timeout=12) as r:
            for item in json.loads(r.read()):
                if item.get("status") == "success":
                    name = item.get("isp") or item.get("org") or "Unknown"
                    low = name.lower()
                    if "celcomdigi" in low:
                        name = "CelcomDigi"
                    elif "digi" in low:
                        name = "Digi"
                    elif "yes" in low or "ytl" in low:
                        name = "Yes 5G"
                    elif "maxis" in low:
                        name = "Maxis"
                    elif "umobile" in low or "u mobile" in low:
                        name = "U Mobile"
                    elif "unifi" in low or "tm technology" in low:
                        name = "Unifi"
                    elif "time" in low:
                        name = "TIME"
                    elif "telekom malaysia" in low:
                        name = "TM"
                    isp[item["query"]] = name
    except Exception:
        pass

print("┌──────────────────────────────────────────────────┐")
print("│                  LOGIN STATISTICS                │")
print("├──────────────────────────────────────────────────┤")
print("│ TOTAL CONNECTIONS : {:<28}│".format(len(records)))
print("│ UNIQUE IP         : {:<28}│".format(len(unique)))
print("│ DUPLICATE         : {:<28}│".format(max(0, len(records)-len(unique))))
print("│ UNIQUE USERS      : {:<28}│".format(len(set(u for _,u,_ in records))))
print("└──────────────────────────────────────────────────┘")
print()
print("{:<3} {:<17} {:<18} {}".format("NO", "IP ADDRESS", "ISP", "USER"))
print("─" * 78)

for n, ip in enumerate(unique, 1):
    provider = isp.get(ip, "Unknown")
    account = ",".join(sorted(users[ip]))
    if len(account) > 24:
        account = account[:21] + "..."
    print("{:<3} {:<17} {:<14} {}".format(
        n, ip, provider[:18], account
    ))

print("─" * 78)
print("ISP Unknown bermaksud maklumat ISP tidak diperoleh.")
print("Nota: Data berdasarkan rekod access.log yang masih tersedia.")
PYLOGIN

echo ""
read -n 1 -s -r -p "Press any key to continue"
done
}
user-login-vless
