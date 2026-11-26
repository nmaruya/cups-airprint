#!/bin/bash
# Re-register the printer in a running container without restarting it.
# Usage: ./setup.sh [PRINTER_NAME] [PORT]   e.g. ./setup.sh Canon_LBP3300 /dev/usb/lp0
set -euo pipefail

PRINTER_NAME=${1:-Canon_LBP3300}
PORT=${2:-net:192.168.1.252}
CONTAINER=${CONTAINER:-cups-airprint}

echo "Registering $PRINTER_NAME on $PORT..."
docker exec "$CONTAINER" lpadmin -p "$PRINTER_NAME" -m CNCUPSLBP3300CAPTK.ppd -v ccp://localhost:59687 -o printer-is-shared=true -E
docker exec "$CONTAINER" ccpdadmin -p "$PRINTER_NAME" -o "$PORT"
docker exec "$CONTAINER" /etc/init.d/ccpd restart
echo "Done. Manage at http://<host>:631"
