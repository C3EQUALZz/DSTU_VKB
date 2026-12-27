# Лабораторная работа № 1. Антивирусная защита с Kaspersky Security Center

В этой работе сервер KSC отправляет на вторую машину задачу установки антивируса. Результат виден в браузере и в журнале клиента. В методичке используется Windows с KSC 11. Здесь показан вариант для **macOS, Parallels Desktop и двух машин Ubuntu Server 24.04 amd64**.

[Задание](Lab__1_Kasperskiy.docx) · [Отчёт PDF](Отчет%20по%20лабораторной%20работе%20№%201.pdf) · [Отчёт Word](Отчет%20по%20лабораторной%20работе%20№%201.docx) · [Снимки экрана](screenshots/)

- **Посмотреть результат** — откройте PDF на с. 27–32. Полные исходники 18 скриптов с пояснениями приведены в приложении А на с. 35–48.
- **Повторить на своём Mac** — начните с раздела [Установка после клонирования](#установка-после-клонирования). В Git нет готовых виртуальных машин, установочных пакетов, паролей и ключей.
- **Показать готовый стенд** — следуйте шагам ниже. Выполняйте команды из папки этой лабораторной на Mac. Символы `./` указывают на файлы из текущей папки.

| Машина | Адрес в Shared | ОЗУ / диск | Что установлено |
| --- | --- | --- | --- |
| KSC-Server | 10.211.55.201 | 6 / 64 ГиБ | PostgreSQL 16, KSC Linux 16.3, Web Console и KES Linux 12.5 |
| KSC-Client | 10.211.55.202 | 3 / 32 ГиБ | Агент администрирования 16.3 и KES Linux 12.5 |

## Показ готового стенда

1. В Центре управления Parallels запустите или возобновите **KSC-Server**, затем **KSC-Client**. Дождитесь загрузки Ubuntu. Окна можно оставить на экране входа. На Apple Silicon обе машины работают в режиме эмуляции x86-64 с одним виртуальным процессором. Службам может потребоваться несколько минут.
2. В Терминале macOS или PyCharm из папки `Лабораторные/1` выполните команды по очереди.

```sh
./check.sh machines
./check.sh network
./check.sh server
./check.sh agent
./open-console.command --check
./open-console.command
```

Ожидайте `running` у обеих машин, ответы на ping, `accepting connections` у PostgreSQL, `active` у служб и успешное соединение агента. Перед запуском Chrome проверка должна прочитать три сертификата. Если службы ещё загружаются, повторите проверку позже.

3. Скрипт откроет отдельный профиль Chrome с адресом `https://ksc-server:8080`. Оставьте Терминал открытым. Скрипт поддерживает SSH-туннель и направляет запросы через локальные порты 18080, 14444 и 19050. В обычном профиле браузера этот адрес может быть недоступен.
4. Войдите как `labadmin`. Пароль — значение `KSC_PASSWORD` в файле `.env`. Для второго шага используйте приложение-аутентификатор. Если на этом Mac уже настроен `.local/otp`, в другой вкладке из той же папки выполните `python3 scripts/otp.py` и введите шесть цифр. Код меняется каждые 30 секунд.
5. Откройте **Tasks → Install application remotely → Results**. В строке `ksc-client` проверьте `Completed successfully`. Для просмотра предыдущего запуска не нажимайте **Start**.
6. В **Asset management → Assets (Devices) → ksc-client → General → Protection** проверьте `OK` и `Running`. В **Applications** видны версии двух приложений. На Mac выполните `./check.sh kes` для проверки ключей, баз и файловой защиты на обеих машинах.

![Успешное выполнение задачи на клиенте](screenshots/15e-result.png)

Для входа в Ubuntu с Mac используйте `./lab server` или `./lab client`, для выхода — `exit`. Скрипт использует локальный SSH-ключ. Если входите прямо в окне Parallels, логин на обеих машинах — `lab`. Пароли хранятся в `.local/vm/Server.pass` и `.local/vm/Client.pass` соответственно. Скрытые файлы в Finder показывает сочетание **⌘ + Shift + точка**.

## Установка после клонирования

### 1. Подготовьте Mac

Из корня репозитория перейдите в каталог работы.

```sh
cd methods_and_means_of_protecting_information_from_computer_viruses/Лабораторные/1
```

Нужны Parallels Desktop с поддержкой `prlctl`, `prl_disk_tool` и эмуляции x86 на Apple Silicon, Python 3.11 или новее, `qemu-img` из QEMU, OpenSSL с `passwd -6`, Google Chrome и доступ в интернет. В Parallels выберите стандартную папку машин `$HOME/Parallels`. Проверьте сеть Shared с подсетью `10.211.55.0/24` и шлюзом `10.211.55.1`. Оба адреса из таблицы должны быть свободны. Стенд рассчитан на отдельную учебную сеть. Пользователь `lab` имеет доступ к `sudo` без пароля.

### 2. Создайте машины один раз

```sh
bash scripts/create-vms.sh
```

Это дополнительный скрипт для новой копии репозитория. Он объединяет шаги со с. 8–10 отчёта. Создаёт локальные пароли и SSH-ключ, загружает облачный образ Ubuntu с сайта Canonical, проверяет SHA-256, создаёт и запускает две машины. Шаблоны из [scripts/vm](scripts/vm/) копируются в `.local/vm`. При наличии этой папки или одноимённых машин скрипт останавливается. Если установка прервалась, проверьте, на каком этапе это произошло, и сохраните уже созданные ключи и пароли.

Дождитесь первого входа в Ubuntu и проверьте настройку.

```sh
./check.sh machines
./lab server 'cloud-init status; dpkg --print-architecture'
./lab client 'cloud-init status; dpkg --print-architecture'
./check.sh network
```

Ожидаются `done`, `amd64` и `CONFIG_FANOTIFY_ACCESS_PERMISSIONS=y`. Если на сервере не разрешается имя `archive.ubuntu.com`, проверьте DNS. Для сети из отчёта использовались `./lab server copy .local/vm/dns.sh` и `./lab server 'sudo bash dns.sh'`. Этот сценарий меняет настройки DNS в Ubuntu.

### 3. Установите сервер и агент

```sh
python3 scripts/download.py
python3 scripts/download.py --check
```

Ссылки на дистрибутивы и контрольные суммы записаны в [packages.lock](packages.lock). Прочитайте четыре файла `packages/license*.txt`. **Выполняйте следующий блок только после принятия условий лицензий и политик конфиденциальности.** Каждую команду запускайте после успешного завершения предыдущей. Участие в KSN выключено.

```sh
export ACCEPT_KASPERSKY=yes
bash scripts/configure.sh db
bash scripts/configure.sh server
bash scripts/configure.sh admin
bash scripts/configure.sh web
bash scripts/configure.sh client
./check.sh server
./check.sh agent
./open-console.command
```

При первом входе под `labadmin` привяжите свой аутентификатор по подсказкам KSC. Файл `.local/otp` автоматически не создаётся. Для обычной работы достаточно приложения на телефоне. Пароль `DB_PASSWORD` нужен только PostgreSQL.

В консоли откройте **Asset management → Unassigned devices**, отметьте `ksc-client` и выберите **Move to group → Managed devices**. Перед созданием задачи убедитесь, что в группе только эта машина.

### 4. Подготовьте установку антивируса

В другой вкладке Терминала из папки лабораторной выполните следующий блок. На исходном стенде браузер прерывал загрузку полного архива. Поэтому DEB копируется по SSH, а в Web Console загружается небольшой ZIP.

```sh
python3 scripts/package.py
python3 scripts/cache-package.py
deb=kesl_12.5.0-1569_amd64.deb
for node in server client; do
  ./lab "$node" copy "packages/$deb" &&
    ./lab "$node" "sudo install -D -m 0644 '$deb' '/var/cache/ksc-lab/$deb' && sha256sum '/var/cache/ksc-lab/$deb'"
done
shasum -a 256 "packages/$deb"
```

Сверьте все три суммы. В **Software management → Installation packages → Add** создайте пакет из файла `packages/KESL-cache.zip` с именем `KESL 12.5 Ubuntu`. Дождитесь статуса `Ready to install`. На с. 17–22 отчёта показаны окна мастера и подготовка автономного установщика.

Для сервера проверьте путь к каталогу зарегистрированного пакета. В примере указан путь для версии 12.5.0.1569. После принятия условий для KES выполните на Mac следующие команды.

```sh
deb=kesl_12.5.0-1569_amd64.deb
dir=/var/opt/kaspersky/klnagent_srv/1093/.working/share_srv/Packages/kesl_12.5.0.1569
./lab server "sudo install -m 0640 -o ksuser -g kladmins /var/cache/ksc-lab/$deb $dir/$deb"
./lab server copy scripts/offline.sh
./lab server 'sudo env ACCEPT_KASPERSKY=yes bash offline.sh'
```

Для клиента создайте задачу **Tasks → Add → Kaspersky Security Center 16.3 → Install application remotely**. Выберите группу `Managed devices`, пакет `KESL 12.5 Ubuntu`, способ `Using Network Agent`, затем `Do not restart the device` и `No account required`. Завершите мастер кнопкой **Finish**, отметьте задачу и нажмите **Start**. Проверьте результат на вкладке **Results**.

### 5. Проверьте защиту

Убедитесь, что ключи действуют. Запустите обновление баз на обеих машинах и дождитесь завершения.

```sh
./lab server 'sudo /opt/kaspersky/kesl/bin/kesl-control --start-task Update'
./lab client 'sudo /opt/kaspersky/kesl/bin/kesl-control --start-task Update'
```

```sh
./check.sh kes
./lab server 'sudo /opt/kaspersky/kesl/bin/kesl-control --scan-file /etc/hostname'
./lab client 'sudo /opt/kaspersky/kesl/bin/kesl-control --scan-file /etc/hostname'
```

На исходном стенде 27 декабря 2026 года задача завершилась на 100 %. Обе машины проверили по одному файлу без ошибок. Срок ключей этого стенда истекает 28 января 2027 года. Для своей установки проверьте срок действия собственной лицензии.

Не публикуйте `.env`, `.local/` и `packages/`. В этих каталогах находятся в том числе пароли, закрытые ключи, данные второго фактора, дистрибутивы и профиль браузера.
