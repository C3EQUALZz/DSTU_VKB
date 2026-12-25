ARG ASTRA_PLATFORM=linux/amd64
FROM --platform=$ASTRA_PLATFORM registry.astralinux.ru/library/astra/ubi18@sha256:786169c9a41bfd3de0f5096f7c9e392abc0514284f780f15f6d2192658fa917a AS packages
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      auditd rsyslog bsdutils && rm -rf /var/lib/apt/lists/*

FROM packages AS guest
RUN set -eu; apt-get update; \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends busybox-static cpio; \
    cd /tmp; apt-get download linux-image-6.1.177-1-generic; \
    dpkg-deb -x linux-image-*.deb /tmp/kernel; \
    mkdir /out; cp /tmp/kernel/boot/vmlinuz-* /out/vmlinuz
ENV DEBIAN_FRONTEND=noninteractive
RUN set -eux; \
    ls /tmp/kernel/boot; grep -E '^CONFIG_(VIRTIO_(PCI|BLK|NET)|EXT4_FS|E1000|DEVTMPFS|AUDIT|SCSI_VIRTIO|VIRTIO|ATA_PIIX|SERIAL_8250_CONSOLE)=' /tmp/kernel/boot/config-*; \
    apt-cache policy systemd-sysv audispd-plugins inotify-tools cockpit cockpit-ws suricata clamav osquery filebeat python3-pandas python3-matplotlib astra-safepolicy; \
    cat /etc/apt/sources.list; ls -l /etc/systemd/system || true
RUN set -e; printf '#!/bin/sh\nexit 101\n' >/usr/sbin/policy-rc.d; chmod +x /usr/sbin/policy-rc.d; \
    apt-get -o Acquire::https::Timeout=12 -o Acquire::Retries=4 install -y --no-install-recommends \
    systemd-sysv udev kmod openssh-server sudo iproute2 iputils-ping net-tools procps \
    audispd-plugins inotify-tools lsof git tmux python3 python3-venv python3-pip \
    e2fsprogs less nano curl ca-certificates; \
    rm -f /usr/sbin/policy-rc.d /etc/ssh/ssh_host_*; \
    ls /tmp/kernel/lib/modules; cat /etc/ssh/sshd_config | grep -v '^#'
RUN set -e; grep -E '^CONFIG_(BLK_DEV_SD|DEVTMPFS_MOUNT|SCSI|PCI)=' /tmp/kernel/boot/config-*; \
    find /tmp/kernel/lib -name 'virtio_blk*'; \
    printf '#!/bin/sh\nexit 101\n' >/usr/sbin/policy-rc.d; chmod +x /usr/sbin/policy-rc.d; \
    apt-get -o Acquire::https::Timeout=15 -o Acquire::Retries=4 install -y --no-install-recommends \
    cockpit-ws cockpit-system python3-pandas python3-matplotlib suricata tcpdump filebeat; \
    rm -f /usr/sbin/policy-rc.d; \
    cp -a /tmp/kernel/lib/modules /lib/; depmod -a 6.1.177-1-generic

FROM guest AS education
RUN set -eu; apt-get update -o APT::Update::Error-Mode=any; \
    apt-cache policy nmap netcat-openbsd clamav jq; \
    apt-get install -y --no-install-recommends nmap netcat-openbsd jq

FROM education AS disk
COPY guest/lab-node guest/lab-node.service guest/prepare /tmp/guest/
RUN bash /tmp/guest/prepare

FROM guest AS ram
RUN set -e; apt-get -o Acquire::https::Timeout=15 -o Acquire::Retries=3 install -y --no-install-recommends \
    initramfs-tools linux-astra-modules-6.1.177-1-generic gzip; \
    echo "MODULES=list" > /etc/initramfs-tools/conf.d/guest; \
    printf 'virtio_blk\nvirtio_net\nparsec\n' >>/etc/initramfs-tools/modules; \
    mkinitramfs -o /out/initrd 6.1.177-1-generic; \
    lsinitramfs /out/initrd | grep -E "parsec|virtio_blk"

# Package the official offline scanner separately from the guest system libraries.
FROM --platform=$ASTRA_PLATFORM clamav/clamav:stable@sha256:46eb6eaa5c37f92e472b9347090a5bb09f6d2ed57a0fce36af0843ddea98eddd AS scanner
RUN set -eu; mkdir -p /av; cp /usr/bin/clamscan /av/; \
    ldd /usr/bin/clamscan | awk '/=>/ {print $3}' | sort -u | xargs -I{} cp -L {} /av/; \
    test -s /av/ld-musl-x86_64.so.1; test -s /var/lib/clamav/main.cvd

FROM debian:bookworm
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      qemu-system-x86 e2fsprogs openssh-client && rm -rf /var/lib/apt/lists/*
COPY --from=disk /fs/ /vm/root/
COPY --from=ram /out/ /vm/
COPY --from=scanner /av/ /vm/root/opt/clamav/
COPY --from=scanner /var/lib/clamav/ /vm/root/var/lib/clamav/
COPY --chmod=755 guest/clamscan /vm/root/usr/local/bin/clamscan
COPY --from=scanner /etc/clamav/certs/ /vm/root/etc/clamav/certs/
COPY --chmod=755 host/ /usr/local/bin/
ENTRYPOINT ["/usr/local/bin/start-node"]
