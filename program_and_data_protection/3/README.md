# ЛР № 3. Подготовка Windows 10 в UTM

Откройте на рабочем столе Windows папку **Lab3**. Первые три ярлыка сразу передают программе файл `C:\Lab3\winmine.exe`. Все инструменты находятся в `C:\Lab3\Tools` и работают без установщика.

| Ярлык | Что делать после запуска |
|---|---|
| **01 - Resource Hacker** | Раскройте **Dialog** и выберите ресурс **700** с языком **1049** (русский). Должно появиться окно «Чемпионы по категориям». Для просмотра сохранять изменения не нужно. |
| **02 - PEiD 0.95** | Проверьте путь в поле **File** и посмотрите, какой компилятор распознала программа. |
| **03 - OllyDbg 2.01** | Дождитесь загрузки игры. Если mapimp предложит импортировать `winmine.map`, подтвердите. Для запуска из отладчика нажмите **F9**. |
| **04 - Minesweeper** | Запуск игры отдельно. В меню **Игра → Чемпионы…** можно сравнить окно с шаблоном из Resource Hacker. |
| **05 - Lab3** | Открывает папку с игрой, `winmine.map`, `winmine.pdb` и архивами преподавателя. |

**Используйте ярлык 03 внутри папки Lab3.** У старого ярлыка OllyDbg на рабочем столе другой каталог плагинов. Если имена функций не появились автоматически, выберите **Plugins → mapimp → Import map** и откройте `C:\Lab3\winmine.map`. В карте есть имена `BestDlgProc`, `SetDText` и `ReadInt`.

## Выбор программ

В [методичке](./ЛР%203%20студ.pdf) в начале приведён общий список ПО. В практической части для анализа «Сапёра» разрешён OllyDbg 2.01. Для просмотра ресурсов вместо редактора Visual Studio в этой ВМ используется Resource Hacker. На скриншотах интерфейс будет отличаться. Visual Studio, Spy++ и IDA не устанавливались. Карта имён функций уже есть в [материалах ЛР № 3](./Дополнительные%20материалы%20к%20лабораторной%20работе%20№%203-20230206/).

В материалах преподавателя также есть Process Explorer и Process Monitor 2.02. Их ZIP-файлы оставлены в исходном виде. Для описанных в практической части действий достаточно отладчика, PEiD и просмотра ресурсов.

## Источники и повторная установка

В этой ВМ из интернета скачан только **Resource Hacker**. OllyDbg, PEiD и плагин mapimp взяты из предыдущих работ. Чтобы повторить установку на чистой Windows 10 x64, сначала создайте `C:\Lab3` и скопируйте туда содержимое папки с материалами ЛР № 3. Файлы `winmine.exe`, `winmine.map` и `winmine.pdb` должны лежать рядом.

### 1. Resource Hacker 5.2.8

На [сайте автора](https://www.angusj.com/resourcehacker/) выберите [ZIP install](https://www.angusj.com/resourcehacker/resource_hacker.zip). В ВМ архив загружен через Windows PowerShell. Контрольная сумма SHA-256 совпала с указанной в [манифесте Scoop](https://github.com/ScoopInstaller/Extras/blob/master/bucket/resource-hacker.json). Устанавливать Scoop не требуется.

Команды для первой установки в Windows PowerShell используют контрольную сумму версии 5.2.8. Если автор обновит архив, перед распаковкой сверьте новую версию и её сумму с манифестом.

```powershell
Set-Location C:\Lab3
New-Item -ItemType Directory -Force .\Downloads | Out-Null
$zip = 'C:\Lab3\Downloads\resource_hacker.zip'
$url = 'https://www.angusj.com/resourcehacker/resource_hacker.zip'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip
$expected = '52f81ee4778070d6aa72d8719a1a68fea2f288005deb02667542754f747776f8'
if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $expected) {
    throw 'SHA-256 не совпадает. Проверьте версию архива.'
}
Expand-Archive -LiteralPath $zip -DestinationPath C:\Lab3\Tools\ResourceHacker
```

### 2. PEiD 0.95

В ВМ скопирована вся папка `C:\Lab1\PEiD` в `C:\Lab3\Tools\PEiD`. Для новой ВМ возьмите [папку PEiD из материалов ЛР № 1](../1/Дополнительные_материалы_к_лабораторной_работе_№_1_20230206/PEiD-0.95-20081103/) и скопируйте её вместе с базой сигнатур и подпапками. Итоговый путь — `C:\Lab3\Tools\PEiD\PEiD.exe`.

### 3. OllyDbg 2.01 и mapimp

1. Создайте `C:\Lab3\Tools\OllyDbg`. В этой ВМ из `C:\Users\Public\Documents\Lab1\odbg201` скопированы только `ollydbg.exe` и `help.pdf`. Для чистой установки возьмите эти же два файла из [ZIP-архива OllyDbg 2.01](https://www.ollydbg.de/odbg201.zip) со [страницы автора](https://www.ollydbg.de/version2.html). В этой Windows используется системная `dbghelp.dll`.
2. Создайте внутри папку `Plugins` и поместите в неё [mapimp.dll из ЛР № 2](../2/mapimp_olly2/). В ВМ исходный файл находился в `C:\Lab2\mapimp.dll`.
3. До первого запуска создайте в папке `OllyDbg` текстовый файл `ollydbg.ini` в кодировке ASCII со следующим содержимым. Если файл уже есть, проверьте пути в разделе `[History]`, сохранив остальные настройки.

```ini
[History]
Plugin directory=C:\Lab3\Tools\OllyDbg\Plugins
Data directory=C:\Lab3\Tools\OllyDbg
```

### 4. Ярлыки и проверка

Ярлыки созданы в `C:\Users\Public\Desktop\Lab3`. Чтобы воссоздать их вручную, в Проводнике выберите **Создать → Ярлык**. Для каждого ярлыка укажите соответствующую строку в поле расположения объекта. В свойствах ярлыков программ задайте рабочую папку, где лежит соответствующий EXE.

```text
C:\Lab3\Tools\ResourceHacker\ResourceHacker.exe C:\Lab3\winmine.exe
C:\Lab3\Tools\PEiD\PEiD.exe C:\Lab3\winmine.exe
C:\Lab3\Tools\OllyDbg\ollydbg.exe C:\Lab3\winmine.exe
C:\Lab3\winmine.exe
C:\Lab3
```

На Windows 10 x64 (сборка 19045) все три программы открылись в сеансе пользователя. OllyDbg загрузил `C:\Lab3\Tools\OllyDbg\Plugins\mapimp.dll` и запустил дочерний процесс `winmine.exe`. Resource Hacker извлёк шаблоны диалогов в `C:\Lab3\Tools\dialogs.rc`. В этом файле есть строка `700 DIALOG` и заголовок «Чемпионы по категориям».

Для повторной проверки ресурсов выполните в командной строке Windows (`cmd.exe`).

```bat
C:\Lab3\Tools\ResourceHacker\ResourceHacker.exe -open C:\Lab3\winmine.exe -save C:\Lab3\Tools\dialogs.rc -action extract -mask DIALOG,, -log C:\Lab3\Tools\extract.log
```

SHA-256 исходного `winmine.exe` после проверки совпадает с файлом преподавателя — `3cc9c7ede7b942ac1c130170bd2f7afa864a96d2046686877bdae19b3655e740`.
