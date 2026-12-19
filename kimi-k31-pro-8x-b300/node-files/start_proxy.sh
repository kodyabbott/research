#!/bin/bash
mkdir -p ~/logs
if ! ss -ltn | grep -q ":8001 "; then setsid nohup python3 ~/kimi_proxy.py > ~/logs/proxy.log 2>&1 < /dev/null & fi
sleep 2
ss -ltn | grep ":8001 " | head -1
