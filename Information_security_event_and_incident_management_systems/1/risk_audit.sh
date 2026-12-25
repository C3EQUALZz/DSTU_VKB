#!/bin/sh
set -eu
cd "$(dirname "$0")"
echo '# Лабораторная работа № 1. Анализ рисков информационной безопасности'
echo
echo '## Наблюдения на учебных узлах'
echo
for machine in server ws1; do
    echo "### $machine"
    echo
    echo '```text'
    ./lab "$machine" 'sudo bash -c "$(cat)"' <<'GUEST'
set -eu
date -u '+%F %T UTC'
. /etc/os-release
echo "$NAME $VERSION_ID / $VARIANT_ID / $(uname -r)"
echo '$ ip -br -4 addr show eth1'
ip -br -4 addr show eth1 | sed "s/ *$//"
echo '$ systemctl is-active auditd rsyslog ssh'
for svc in auditd rsyslog ssh; do
    printf '%-10s ' "$svc"
    systemctl is-active "$svc"
done
echo '$ ss -H -lntu'
ss -H -lntu
echo '$ sshd -T (параметры входа)'
/usr/sbin/sshd -T | grep -E '^(permitrootlogin|passwordauthentication|pubkeyauthentication|kbdinteractiveauthentication) '
echo '$ auditctl -s'
auditctl -s
test -r /var/log/auth.log
echo 'Неудачные попытки по паролю SSH в текущем /var/log/auth.log'
awk '/sshd(\[[0-9]+\])?: Failed password for / {
  total++
  for (i=1;i<NF;i++) if ($i=="from") count[$(i+1)]++
}
END {
  print "Всего:", total+0
  for (ip in count) print ip, count[ip]
}' /var/log/auth.log
GUEST
    echo '```'
    echo
done
echo '## Модель из методических указаний'
echo
echo 'Веб-сервер и сетевое оборудование входят в модель организации. На стенде воспроизведены сервер администрирования и рабочая станция.'
echo
awk 'NR==1 {print; print "---|---|---|---"; next} {print}' assets.txt
echo
echo 'R = P × I. Принятые границы в баллах — 1–5 низкий, 6–14 средний, 15–25 высокий.'
echo
awk -F'|' '
function level(r) { return r>=15 ? "высокий" : (r>=6 ? "средний" : "низкий") }
BEGIN {OFS="|";print "ID|Угроза|Источник|P|I|R|Уровень|Мера|Критерий проверки"; print "---|---|---|---|---|---|---|---|---"}
NR>1 {
  r=$4*$5; print $1,$2,$3,$4,$5,r,level(r),$6,$7
  a[$4,$5]=" (№ " $1 ")"
  if (r>peak) {peak=r; priority=$2}
}
END {
  print "\n## Матрица рисков\n"
  print "P / I|1|2|3|4|5"; print "---|---|---|---|---|---"
  for (p=5;p>=1;p--) {printf "%d",p; for (i=1;i<=5;i++) printf "|%d%s",p*i,a[p,i]; print ""}
  print "\nПервый приоритет по условиям задачи — «" priority "» (" peak " баллов). Баллы относятся к исходной модели. Они не вычисляются из числа записей журнала."
}' risks.txt
echo
echo 'Локальные проверки показывают состояние служб на момент запуска. Результаты активного сканирования Nmap и аудита Lynis на узле server сохранены в файлах ports_report.txt, lynis_report.txt, warnings.txt и разобраны в разделе 12 отчёта. Анализ неудачных попыток входа по SSH сохранён в brute_report.txt.'
