# XRAY VLESS USER LOGIN

A simple VLESS user login monitor for Xray VPS.

## Features
- Login history: 1, 6, 12, 24 hours and 7 days
- Unique IP address detection
- ISP information
- VLESS username display
- Login statistics

## Requirements
- Linux VPS
- Bash
- Python3
- Xray access log enabled
- curl

## Installation

Download:
wget -O /usr/local/bin/user-login-vless.sh https://raw.githubusercontent.com/mylo1998/Mylo/main/menu/user-login-vless.sh

Permission:
chmod +x /usr/local/bin/user-login-vless.sh

Run:
user-login-vless.sh

## Log Location
/var/log/xray/access.log
