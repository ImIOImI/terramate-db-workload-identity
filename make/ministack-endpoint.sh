#!/usr/bin/env bash
# MiniStack's address as pods in k3s see it: its Docker bridge IP.
set -euo pipefail
ip="$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' ministack)"
echo "http://${ip}:4566"
