#!/bin/bash

function user-login-vless(){
while true; do
clear
DOMAIN=$(cat /etc/xray/domain 2>/dev/null)
[ -z "$DOMAIN" ] && DOMAIN=$(hostname -f 2>/dev/null)
SERVER_IP=$(curl -4 -s --max-time 3 https://api.ipify.org)

printf '\n'
printf ' VLESS LOGIN MONITOR\n'
printf ' -------------------\n'
printf ' DOMAIN    : %s\n' "${DOMAIN:-Unknown}"
printf ' SERVER IP : %s\n' "${SERVER_IP:-Unknown}"
printf '\n'
printf ' [1]  Last 1 Hour\n'
printf ' [2]  Last 6 Hours\n'
printf ' [3]  Last 12 Hours\n'
printf ' [4]  Last 24 Hours\n'
printf ' [5]  Last 7 Days\n'
printf ' [0]  Back to Menu\n'
printf '\n'
read -rp " Period > " period

case "$period" in
1) HOURS=1; LABEL="1 HOUR" ;;
2) HOURS=6; LABEL="6 HOURS" ;;
3) HOURS=12; LABEL="12 HOURS" ;;
4) HOURS=24; LABEL="24 HOURS" ;;
5) HOURS=168; LABEL="7 DAYS" ;;
0) break ;;
*) echo "Invalid selection"; sleep 1; continue ;;
esac

printf '\n'
printf ' VLESS LOGIN  /  %s\n' "$LABEL"
printf ' DOMAIN : %s\n' "${DOMAIN:-Unknown}"
printf ' IP     : %s\n' "${SERVER_IP:-Unknown}"
printf '\n'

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

DIM = "\033[2m"
WHITE = "\033[97m"
BOLD = "\033[1m"
RESET = "\033[0m"

period_name = {
    1: "1 HOUR",
    6: "6 HOURS",
    12: "12 HOURS",
    24: "24 HOURS",
    168: "7 DAYS"
}.get(hours, str(hours) + " HOURS")

print()
print(WHITE + BOLD + "VLESS LOGIN STATISTICS" + RESET)
print(DIM + "Period : " + period_name + RESET)
print()
print("TOTAL CONNECTIONS : {}".format(len(records)))
print("UNIQUE IP         : {}".format(len(unique)))
print("DUPLICATE         : {}".format(max(0, len(records)-len(unique))))
print("UNIQUE USERS      : {}".format(len(set(u for _,u,_ in records))))

print()
print(WHITE + BOLD + "CONNECTED USERS" + RESET)
print(DIM + "-" * 58 + RESET)
print(WHITE + BOLD + "{:<2}  {:<15}  {:<13}  {}".format(
    "NO", "IP ADDRESS", "ISP", "USERNAME") + RESET)
print(DIM + "-" * 58 + RESET)

for n, ip in enumerate(unique, 1):
    provider = isp.get(ip, "Unknown")
    account = ",".join(sorted(users[ip]))
    if len(account) > 18:
        account = account[:15] + "..."

    print("{:02d}  {:<15}  {:<13}  {}".format(
        n, ip, provider[:13], account))

print(DIM + "-" * 58 + RESET)
print()
print("ISP Unknown = Maklumat ISP tidak diperoleh.")
print("Data berdasarkan rekod access.log yang tersedia.")
PYLOGIN

echo ""
read -n 1 -s -r -p "Press any key to continue"
done
}
user-login-vless
