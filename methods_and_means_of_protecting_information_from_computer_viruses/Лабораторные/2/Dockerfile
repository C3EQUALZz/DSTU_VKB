# syntax=docker/dockerfile:1

# --- Этап 1: сборка учебных архивов и словаря -------------------------------
# Пароли и содержимое архивов находятся только на этом этапе.
# В итоговый образ попадают лишь зашифрованные архивы и готовый словарь.
FROM kalilinux/kali-rolling AS builder

RUN apt-get update \
    && apt-get install -y --no-install-recommends zip python3 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build

COPY build/ /build/build/
COPY scripts/make-archives.sh scripts/make-wordlist.py /build/scripts/

RUN bash /build/scripts/make-archives.sh /build/build/passwords.tsv /out/archives \
    && python3 /build/scripts/make-wordlist.py /build/build/passwords.tsv /out/wordlist.txt

# --- Этап 2: рабочий образ для выполнения лабораторной ----------------------
FROM kalilinux/kali-rolling

LABEL org.opencontainers.image.title="DSTU Lab 2 - fcrackzip" \
      org.opencontainers.image.description="Kali Linux minimal image with fcrackzip, test ZIP archives and wordlist for lab 2" \
      org.opencontainers.image.version="1.0"

# fcrackzip и unzip нужны для подбора и проверки; zip полезен для создания
# собственных архивов при обмене с одногруппником.
RUN apt-get update \
    && apt-get install -y --no-install-recommends fcrackzip zip unzip \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /lab

COPY --from=builder /out/archives/ /lab/archives/
COPY --from=builder /out/wordlist.txt /lab/wordlists/lab2.txt
COPY scripts/attack-all.sh scripts/check-archive.sh /lab/scripts/

RUN chmod +x /lab/scripts/*.sh \
    && ls -l /lab/archives /lab/wordlists /lab/scripts

CMD ["/bin/bash"]
