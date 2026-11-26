FROM debian:buster-slim

# Buster is EOL, so packages come from archive.debian.org.
RUN echo 'Acquire::Check-Valid-Until "false";' > /etc/apt/apt.conf.d/99no-check-valid-until && \
    sed -i 's/deb.debian.org/archive.debian.org/g; s/security.debian.org/archive.debian.org/g; /buster-updates/d' /etc/apt/sources.list

# CUPS, Avahi (AirPrint discovery) and the 32-bit libraries the CAPT daemon needs.
RUN dpkg --add-architecture i386 && \
    apt-get update && \
    apt-get install -y --no-install-recommends \
        cups cups-filters libcups2-dev \
        avahi-daemon dbus \
        libxml2:i386 libstdc++6:i386 libgcc1:i386 libc6:i386 \
        libatk1.0-0:i386 libglade2-0:i386 libgtk2.0-0:i386 libpopt0:i386 \
        psmisc iputils-ping && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

# Canon CAPT driver: place the two .deb files in ./drivers before building.
COPY drivers/cndrvcups-common_*_amd64.deb drivers/cndrvcups-capt_*_amd64.deb /tmp/drivers/
RUN for f in /tmp/drivers/*.deb; do dpkg-deb -x "$f" /; done && \
    chmod 755 /usr/lib/cups/backend/ccp && \
    rm -rf /tmp/drivers

# Listen on all interfaces and allow remote access.
# NOTE: "Allow All" exposes CUPS (incl. /admin) to your whole LAN; do not expose to the internet.
RUN sed -i 's/Listen localhost:631/Port 631/' /etc/cups/cupsd.conf && \
    echo "ServerAlias *" >> /etc/cups/cupsd.conf && \
    echo "DefaultEncryption Never" >> /etc/cups/cupsd.conf && \
    sed -i 's#<Location />#<Location />\n  Allow All#; s#<Location /admin>#<Location /admin>\n  Allow All#' /etc/cups/cupsd.conf

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENV PRINTER_NAME=Canon_LBP3300 \
    PRINTER_PORT=net:192.168.1.252 \
    PRINTER_PPD=CNCUPSLBP3300CAPTK.ppd

EXPOSE 631
ENTRYPOINT ["/entrypoint.sh"]
