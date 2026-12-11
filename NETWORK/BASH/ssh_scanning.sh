#!/bin/bash

if [ -z "$1" ]; then
  echo "Usage: ./ssh_scanning.sh <first_three_octets>"
  echo "Example: ./ssh_scanning.sh 192.168.1"
  exit 1
fi

if ! [[ "$1" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
  echo "Error: Invalid IP prefix. Format: xxx.xxx.xxx"
  exit 1
fi

for ip in $(seq 1 254); do
  target="${1}.${ip}"
  if nmap -sS -p 22 -T4 -Pn -n --min-rate=1000 "$target" 2>/dev/null | grep -qE "22/tcp.*open"; then
    echo "$target"
  fi
done
