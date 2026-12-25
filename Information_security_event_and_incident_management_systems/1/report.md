# Лабораторная работа № 1. Анализ рисков информационной безопасности

## Наблюдения на учебных узлах

### server

```text
2026-12-24 20:44:28 UTC
Astra Linux 1.8_x86-64 / se / 6.1.177-1-generic
$ ip -br -4 addr show eth1
eth1             UP             10.10.0.1/24 192.168.56.10/24
$ systemctl is-active auditd rsyslog ssh
auditd     active
rsyslog    active
ssh        active
$ ss -H -lntu
tcp LISTEN 0      128    0.0.0.0:22 0.0.0.0:*
tcp LISTEN 0      128       [::]:22    [::]:*
$ sshd -T (параметры входа)
permitrootlogin no
pubkeyauthentication yes
passwordauthentication no
kbdinteractiveauthentication no
$ auditctl -s
enabled 1
failure 1
pid 296
rate_limit 0
backlog_limit 8192
lost 0
backlog 0
backlog_wait_time 60000
backlog_wait_time_actual 0
loginuid_immutable 0 unlocked
Неудачные попытки по паролю SSH в текущем /var/log/auth.log
Всего: 0
```

### ws1

```text
2026-12-24 20:44:32 UTC
Astra Linux 1.8_x86-64 / se / 6.1.177-1-generic
$ ip -br -4 addr show eth1
eth1             UP             10.10.0.2/24 192.168.56.11/24
$ systemctl is-active auditd rsyslog ssh
auditd     active
rsyslog    active
ssh        active
$ ss -H -lntu
tcp LISTEN 0      128    0.0.0.0:22 0.0.0.0:*
tcp LISTEN 0      128       [::]:22    [::]:*
$ sshd -T (параметры входа)
permitrootlogin no
pubkeyauthentication yes
passwordauthentication no
kbdinteractiveauthentication no
$ auditctl -s
enabled 1
failure 1
pid 295
rate_limit 0
backlog_limit 8192
lost 0
backlog 0
backlog_wait_time 60000
backlog_wait_time_actual 0
loginuid_immutable 0 unlocked
Неудачные попытки по паролю SSH в текущем /var/log/auth.log
Всего: 0
```

## Модель из методических указаний

Веб-сервер и сетевое оборудование входят в модель организации. На стенде воспроизведены сервер администрирования и рабочая станция.

ID|Актив|Значимость|Обоснование
---|---|---|---
1|Веб-сервер|5|Содержит данные пользователей. Входит в модель организации.
2|Рабочая станция|3|На ней обрабатываются документы пользователя.
3|Сервер Astra Linux|5|Управляет доступом и хранит журналы событий.
4|Сетевое оборудование|4|Обеспечивает связь между узлами.

R = P × I. Принятые границы в баллах — 1–5 низкий, 6–14 средний, 15–25 высокий.

ID|Угроза|Источник|P|I|R|Уровень|Мера|Критерий проверки
---|---|---|---|---|---|---|---|---
1|Подбор пароля SSH|Внешний нарушитель|4|5|20|высокий|Вход по ключам. Запрет прямого входа root|Парольный вход и вход root отключены в действующей конфигурации SSH
2|Утечка данных через Web|Внутренний пользователь|3|4|12|средний|Разграничение прав и журналирование выгрузок|Тестовый пользователь видит только разрешённые документы
3|Отказ в обслуживании|Сеть Интернет|2|4|8|средний|Мониторинг доступности и резервирование|Время восстановления укладывается в согласованный срок

## Матрица рисков

P / I|1|2|3|4|5
---|---|---|---|---|---
5|5|10|15|20|25
4|4|8|12|16|20 (№ 1)
3|3|6|9|12 (№ 2)|15
2|2|4|6|8 (№ 3)|10
1|1|2|3|4|5

Первый приоритет по условиям задачи — «Подбор пароля SSH» (20 баллов). Баллы относятся к исходной модели. Они не вычисляются из числа записей журнала.

Локальные проверки показывают состояние служб на момент запуска. Результаты активного сканирования Nmap и аудита Lynis на узле server сохранены в файлах ports_report.txt, lynis_report.txt, warnings.txt и разобраны в разделе 12 отчёта. Анализ неудачных попыток входа по SSH сохранён в brute_report.txt.
