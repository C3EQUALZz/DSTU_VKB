# syntax=docker/dockerfile:1

FROM kalilinux/kali-rolling

LABEL org.opencontainers.image.title="DSTU Lab 3 - msfvenom Android" \
      org.opencontainers.image.description="Kali Linux image with Metasploit Framework, msfvenom and APK inspection tools for lab 3" \
      org.opencontainers.image.version="1.0"

# metasploit-framework содержит msfvenom и msfconsole.
# aapt, apksigner и zipalign нужны для разбора и проверки подписи APK,
# tmux - для автоматизированного управления интерактивной сессией msfconsole.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        metasploit-framework \
        aapt \
        apksigner \
        zipalign \
        unzip \
        file \
        binutils \
        tmux \
        net-tools \
        iproute2 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /lab

COPY scripts/ /lab/scripts/
RUN chmod +x /lab/scripts/*.sh \
    && mkdir -p /lab/out

CMD ["/bin/bash"]
