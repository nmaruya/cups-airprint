#!/bin/bash
# Starts dbus, Avahi, CUPS and the Canon CAPT daemon, then registers the printer.
# Configure with PRINTER_NAME, PRINTER_PORT (net:<ip> or /dev/usb/lp0) and PRINTER_PPD.
set -euo pipefail

PRINTER_NAME="${PRINTER_NAME:-Canon_LBP3300}"
PRINTER_PORT="${PRINTER_PORT:-net:192.168.1.252}"
PRINTER_PPD="${PRINTER_PPD:-CNCUPSLBP3300CAPTK.ppd}"

# Avahi needs a system bus (skipped if the host's dbus is bind-mounted and running).
mkdir -p /var/run/dbus /var/log/cups /var/spool/cups/tmp /var/ccpd /var/captmon
if [ ! -S /var/run/dbus/system_bus_socket ]; then
    rm -f /var/run/dbus/pid
    dbus-daemon --system --fork
fi
avahi-daemon --daemonize --no-chroot || echo "WARNING: avahi-daemon failed; AirPrint discovery disabled" >&2

# Permissions required by the CAPT filters (scoped to CUPS directories only).
chown -R lp:lp /var/spool/cups
chmod 775 /var/spool/cups /var/spool/cups/tmp

# Canon communication FIFO.
rm -f /var/ccpd/fifo0 && mkfifo /var/ccpd/fifo0
chown -R root:lp /var/ccpd

# Start CUPS and wait until it answers.
/usr/sbin/cupsd -f &
CUPSD_PID=$!
for _ in $(seq 1 30); do
    lpstat -r >/dev/null 2>&1 && break
    sleep 1
done

# Register printer (idempotent), shared so AirPrint clients can see it.
lpadmin -x "$PRINTER_NAME" >/dev/null 2>&1 || true
lpadmin -p "$PRINTER_NAME" -m "$PRINTER_PPD" -v ccp://localhost:59687 -o printer-is-shared=true -E
cupsctl --share-printers
ccpdadmin -p "$PRINTER_NAME" -o "$PRINTER_PORT"
/etc/init.d/ccpd restart

echo "Setup finished. Printer status:"
ccpdadmin

# Keep the container alive for as long as CUPS runs; forward stop signals.
trap 'kill "$CUPSD_PID" 2>/dev/null' TERM INT
wait "$CUPSD_PID"
