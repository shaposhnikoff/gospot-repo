<p align="center">
  <img src=".github/brand/icon.svg" alt="Логотип GoSpot" width="112" height="112">
</p>

<h1 align="center">apt-репозиторий GoSpot</h1>

<p align="center">
  <b>Подписанный apt-репозиторий для пакетов <code>gospot</code> и <code>gospot-radio</code>:<br>
  собирается из релизов gospot-radio и раздаётся с GitHub Pages.</b>
</p>

<p align="center">
  <a href="https://github.com/shaposhnikoff/gospot-repo/actions/workflows/publish.yml"><img src="https://img.shields.io/github/actions/workflow/status/shaposhnikoff/gospot-repo/publish.yml?branch=main&amp;label=publish" alt="Состояние публикации"></a>
  <a href="https://shaposhnikoff.github.io/gospot-repo/"><img src="https://img.shields.io/website?url=https%3A%2F%2Fshaposhnikoff.github.io%2Fgospot-repo%2F&amp;label=apt%20repo" alt="Сайт apt-репозитория"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--2.0--or--later-blue" alt="Лицензия: GPL-2.0-or-later"></a>
  <a href="#выпуски"><img src="https://img.shields.io/badge/suites-bookworm%20%7C%20trixie-a81d33" alt="Выпуски: bookworm, trixie"></a>
  <a href="https://github.com/shaposhnikoff/gospot-radio"><img src="https://img.shields.io/badge/arch-armhf-c51a4a" alt="Архитектура: armhf"></a>
</p>

<p align="center">
  <a href="README.md">EN</a> | <b>RU</b>
  &nbsp;·&nbsp; <a href="https://shaposhnikoff.github.io/gospot-repo/">Сайт</a>
  &nbsp;·&nbsp; <a href="https://github.com/shaposhnikoff/gospot-radio">gospot-radio</a>
  &nbsp;·&nbsp; <a href="https://github.com/shaposhnikoff/gospot-radio/wiki">Wiki</a>
  &nbsp;·&nbsp; <a href="https://github.com/shaposhnikoff/gospot-radio/discussions">Обсуждения</a>
</p>

Подписанный apt-репозиторий для двух пакетов GoSpot, публикуется на GitHub
Pages:

<https://shaposhnikoff.github.io/gospot-repo/>

| Пакет | Что это |
| --- | --- |
| `gospot` | дашборд: панель состояния, страница оператора, `/kiosk`, HTTPS-управление |
| `gospot-radio` | радиобинарники (MMDVMHost, шлюзы, D-Star), их юниты и обновлятор справочников |

Raspberry Pi OS **Bookworm** и **Trixie**, `armhf`.

> **Статус: опубликован.** Сайт обновляется каждый час из релизов
> gospot-radio в `main`. Отпечаток ключа подписи:
> `BAE2 BDB8 5D5A A85A CC6C 174F 94D8 D3BA 03C7 0201`.

## Почему gospot-repo

- **Обычный `apt`.** Поставили один раз — дальше `apt update && apt upgrade`,
  как с любым пакетом Debian; источник за вас ведёт пакет `gospot`.
- **Подписано и проверено.** Каждый выпуск и снимок подписан, каждый пакет
  перед публикацией сверяется с `SHA256SUMS` своего релиза.
- **Откат из коробки.** Каждый релиз остаётся доступен подписанным снимком.
- **Ничего в git.** Весь сайт пересобирается из публичных релизов; пакеты не
  коммитятся никогда.
- **Своя сборка для каждой ОС.** Bookworm и Trixie получают собранный для них
  `gospot-radio`.

## Содержание

- [Использование на плате](#использование-на-плате) · [Откат](#откат)
- [Как это работает](#как-это-работает) · [Раскладка сайта](#раскладка-сайта) · [Выпуски](#выпуски)
- [Настройка владельцем](#настройка-владельцем) · [Сборка и проверка локально](#сборка-и-проверка-локально)
- [Поддержка и участие](#поддержка-и-участие) · [Лицензия](#лицензия)
  · [Семейство GoSpot](#семейство-gospot)

## Использование на плате

После публикации:

```sh
sudo curl -fsSL https://shaposhnikoff.github.io/gospot-repo/gospot.gpg \
  -o /usr/share/keyrings/gospot.gpg
cat <<'SRC' | sudo tee /etc/apt/sources.list.d/gospot.sources
Types: deb
URIs: https://shaposhnikoff.github.io/gospot-repo
Suites: bookworm
Components: main
Signed-By: /usr/share/keyrings/gospot.gpg
SRC
sudo apt update
sudo apt install gospot gospot-radio
```

Дальше обновление — обычный `sudo apt update && sudo apt upgrade`. Сверьте
отпечаток ключа с указанным на [сайте](https://shaposhnikoff.github.io/gospot-repo/).

**Trixie:** укажите `Suites: trixie`. В нём есть `gospot`, а `gospot-radio` —
из релизов со сборкой для Trixie; см. [Выпуски](#выпуски).

Пакет `gospot` сам ставит ключ и пишет этот источник на Bookworm и Trixie
(`docs/INSTALL.ru.md` в gospot-radio), поэтому после первой установки файл
ведёт пакет, а команды выше нужны только один раз.

### Откат

Каждый релиз сохраняется подписанным снимком выпуска с именем его тега.
Чтобы вернуться, укажите в `Suites:` файла
`/etc/apt/sources.list.d/gospot.sources` снимок нужного релиза и поставьте
его версии:

```sh
sudo sed -i 's|^Suites: .*|Suites: bookworm/snapshots/v0.12.1|' \
  /etc/apt/sources.list.d/gospot.sources
sudo apt update
sudo apt install --allow-downgrades gospot=0.12.1-1+ci.24 gospot-radio=0.12.1-1+ci.24
```

До 2026-11-28 репозиторий публиковал релизы CI `deb-<run>-<sha12>`; их
снимков (`bookworm/snapshots/deb-9-…`) больше нет, так как публикуются только
релизы версий.

На сайте перечислены все снимки с версиями. Чтобы снова получать новые
релизы, верните `Suites: bookworm`. Любой `.deb` можно скачать и напрямую из
`pool/main/g/`.

## Как это работает

Workflow [`publish.yml`](.github/workflows/publish.yml) при каждом прогоне
собирает весь сайт из публичных релизов `gospot-radio`; кроме чтения, доступ
к `gospot-radio` ему не нужен, и пакеты в git не коммитятся никогда.

1. **Запуск:** раз в час, вручную (*Run workflow*) и по `repository_dispatch`
   типа `gospot-release`, который отправляет релизная задача gospot-radio,
   если у неё есть для этого токен. Плановый прогон, который видит те же
   релизы и тот же коммит этого репозитория, что и опубликованный
   `releases.txt`, на этом заканчивается.
2. **Отбор** ([`scripts/fetch-releases.sh`](scripts/fetch-releases.sh),
   правила в [`repo.conf`](repo.conf)): релизы версий с тегом
   `v<major>.<minor>.<patch>` (`v0.12.1`; CI gospot-radio создаёт по одному
   на версию пакетов в `main`), не черновики и не пре-релизы, чей коммит есть
   в `main` gospot-radio, самые новые по версии `KEEP_RELEASES` (40).
   Пре-релизы `deb-<run>-<sha12>`, которые CI публикует на каждый push любой
   ветки, на платы не попадают, так что репозиторий меняется только с выходом
   версии. Релиз без `SHA256SUMS` или с `SHA256SUMS`, который
   перечисляет не ровно его `.deb`, пропускается с предупреждением — скорее
   всего, он ещё загружается. Каждый релиз разбивается по выпускам: `.deb`, чья версия
   заканчивается на `+<выпуск>` для выпуска, отличного от `RELEASE_SUITE`
   (`0.7.0-1+ci.42+trixie`), идёт в этот выпуск, все остальные — в
   `RELEASE_SUITE`, каждый со своими строками `SHA256SUMS` (`version_suite` в
   [`scripts/lib.sh`](scripts/lib.sh)).
3. **Сборка** ([`scripts/build-repo.sh`](scripts/build-repo.sh), reprepro с
   [`conf/distributions`](conf/distributions)): каждый релиз сверяется со
   своим `SHA256SUMS` и должен содержать только `gospot` / `gospot-radio`
   для `armhf`, каждый в выпуске, который называет его версия, иначе прогон
   падает, а опубликованный сайт остаётся прежним. Релизы добавляются от
   старых версий к новым (`v0.9.0` раньше `v0.10.0`), все выпуски одного
   релиза вместе; после каждого каждый
   изменённый им выпуск сохраняется снимком `<выпуск>/snapshots/<тег>`.
4. **Подпись:** каждый `Release` (выпусков и снимков) получает `InRelease`
   и `Release.gpg` ключом из секрета `GPG_PRIVATE_KEY`; перед публикацией
   скрипт проверяет каждую подпись через `gpgv`. Открытый ключ публикуется
   как `gospot.gpg` (двоичный, для `Signed-By`) и `gospot.asc`.
5. **Публикация:** `actions/upload-pages-artifact` и `actions/deploy-pages`.

### Раскладка сайта

```
dists/<выпуск>/InRelease, Release, Release.gpg     новейшая версия каждого пакета
dists/<выпуск>/main/binary-armhf/Packages{,.gz}
dists/<выпуск>/snapshots/<тег>/...                 выпуск сразу после релиза <тег>
pool/main/g/gospot{,-radio}/*.deb                  все опубликованные версии, по одной копии
gospot.gpg, gospot.asc                             открытый ключ подписи
index.html                                         версии, снимки, инструкция
releases.txt                                       из чего собран сайт
```

reprepro хранит одну версию пакета на выпуск. Снимки продолжают ссылаться на
старые версии, поэтому их файлы остаются в `pool/` и ставятся через apt.
Около 5,5 МБ на релиз; 40 релизов — около 220 МБ из лимита Pages в 1 ГБ.

### Выпуски

Релизы CI собираются на **Bookworm** (`RELEASE_SUITE`). Настройка
`CI_RADIO_SUITES` в gospot-radio может назвать и `trixie`; тогда в релизе
есть второй `gospot-radio`, собранный на Trixie, с версией `<версия>+trixie`.

- В `bookworm` попадают `gospot` и сборка `gospot-radio` для Bookworm.
- В `trixie` — `gospot` и только сборки `gospot-radio` с суффиксом
  `+trixie`. `gospot` от выпуска не зависит (статический Go-бинарник и
  Python-помощники; зависимости `python3 (>= 3.11)`, `systemd`, `sudo`,
  `openssl`, `adduser`, `ca-certificates`) и собирается один раз, поэтому его
  сборка Bookworm публикуется в обоих (`PORTABLE_PACKAGES` в `repo.conf`).
  `gospot-radio` — нет: его D-Star-демоны связаны с wxWidgets и ALSA, у
  которых на armhf ABI сменился при переходе Trixie на 64-битный `time_t`
  (`libwxbase3.2-1t64`, `libasound2t64`). Сборка Bookworm встала бы на
  Trixie и потом работала бы неправильно, поэтому там её не предлагают
  никогда, а `build-repo.sh` отвергает сборку `+trixie` в `bookworm`. Релизы
  без сборки Trixie добавляют в `trixie` только `gospot`; платы на Trixie
  остаются со своим `gospot-radio` до первого релиза с ней.
- Суффикс `+trixie` сортируется после обычной версии, поэтому плата,
  переведённая с Bookworm на Trixie, обновляется до сборки Trixie того же
  релиза.

[`scripts/test-suites.sh`](scripts/test-suites.sh) проверяет это на
фикстурных релизах с заглушкой `gh`: строки `--list`, разбиение при
скачивании и (с docker) опубликованные `Packages` и снимки обоих выпусков.

## Настройка владельцем

Разовые шаги для владельца репозитория. До них ничего не публикуется; пока
секрета нет, каждый прогон workflow падает с сообщением
«GPG_PRIVATE_KEY is not set».

### 1. Создать ключ подписи

Во временной связке, чтобы ключ не попал в повседневную:

```sh
export GNUPGHOME=$(mktemp -d)

# ed25519, без пароля, без срока действия (просроченный ключ останавливает apt на всех платах):
gpg --batch --passphrase '' \
  --quick-generate-key 'GoSpot apt repository' ed25519 sign never
# или RSA 4096:
#   gpg --batch --passphrase '' --quick-generate-key 'GoSpot apt repository' rsa4096 sign never
# или с паролем (спросит интерактивно; сохраните его ниже как GPG_PASSPHRASE):
#   gpg --quick-generate-key 'GoSpot apt repository' ed25519 sign never

fpr=$(gpg --with-colons --list-secret-keys | awk -F: '$1 == "fpr" { print $10; exit }')
echo "$fpr"
gpg --armor --export-secret-keys "$fpr" > gospot-signing-key.asc
cp "$GNUPGHOME/openpgp-revocs.d/$fpr.rev" gospot-signing-key.rev
```

Храните `gospot-signing-key.asc` (и пароль) и сертификат отзыва
`gospot-signing-key.rev` вне сети, например в менеджере паролей.

### 2. Положить его в секреты этого репозитория

```sh
gh secret set GPG_PRIVATE_KEY --repo shaposhnikoff/gospot-repo < gospot-signing-key.asc
gh secret set GPG_PASSPHRASE  --repo shaposhnikoff/gospot-repo   # только если есть пароль; спросит
gh variable set GPG_KEY_ID    --repo shaposhnikoff/gospot-repo --body "$fpr"   # необязательно
```

`GPG_KEY_ID` нужен, только если в секрете больше одного секретного ключа.
Затем удалите локальные копии: `shred -u gospot-signing-key.asc` (после
резервной копии) и `rm -rf "$GNUPGHOME"`.

### 3. Включить Pages из GitHub Actions

Settings → Pages → Build and deployment → Source: **GitHub Actions**, или:

```sh
gh api -X POST repos/shaposhnikoff/gospot-repo/pages -f build_type=workflow
```

### 4. Первая публикация

Actions → *Publish the apt repository* → *Run workflow*, или
`gh workflow run publish.yml --repo shaposhnikoff/gospot-repo`. Затем
проверьте сайт, отпечаток на нём и `apt update` на плате.

### 5. Необязательно: публикация сразу после релиза

Без этого новый релиз появляется в течение часа. Чтобы сразу, создайте
fine-grained personal access token с доступом только к
`shaposhnikoff/gospot-repo` и правом **Contents: Read and write** (оно нужно
для `repository_dispatch`) и сохраните его в gospot-radio:

```sh
gh secret set GOSPOT_REPO_DISPATCH_TOKEN --repo shaposhnikoff/gospot-radio
```

Без этого секрета релизная задача gospot-radio пропускает отправку.

### Смена ключа

Публикация с новым ключом ломает `apt update` на всех платах, пока у них нет
нового `gospot.gpg`. Сначала доставьте новый открытый ключ на платы
(например, релизом `gospot`, который ставит его рядом со старым), потом
меняйте секрет.

## Сборка и проверка локально

```sh
scripts/fetch-releases.sh --list                 # что будет опубликовано
scripts/fetch-releases.sh /tmp/incoming          # скачать (gh, любой токен)
scripts/build-repo.sh /tmp/incoming /tmp/site    # нужны reprepro и секретный ключ в GNUPGHOME
scripts/test-local.sh /tmp/incoming              # полная проверка с одноразовыми ключами (docker + qemu)
scripts/test-suites.sh                           # разбиение по выпускам на фикстурах (заглушка gh; docker для сборки)
```

`test-local.sh` собирает сайт в `ubuntu:24.04` одноразовым ключом, отдаёт
его на `127.0.0.1` и запускает apt в контейнерах armv7 `debian:bookworm` и
`debian:trixie`: `apt-get update` должен принять настоящий сайт,
`apt-cache policy` — показать новейшие версии, `apt-get install -s` —
разрешить оба пакета вместе с архивом Debian, снимок — работать, а
изменённый `Packages`, копия без подписи, исправленный `InRelease`,
подменённый `.deb` и чужой ключ — отвергаться.

## Поддержка и участие

- **Вопросы и идеи:** [Discussions](https://github.com/shaposhnikoff/gospot-radio/discussions)
  GoSpot; руководства — в [Wiki](https://github.com/shaposhnikoff/gospot-radio/wiki).
  Подробнее — [SUPPORT.ru.md](.github/SUPPORT.ru.md).
- **Проблемы с apt:** [Issues](https://github.com/shaposhnikoff/gospot-repo/issues/new/choose);
  ошибки дашборда и радиочасти — в
  [gospot-radio](https://github.com/shaposhnikoff/gospot-radio/issues/new/choose).
- **Уязвимости:** приватно, как описано в [SECURITY.ru.md](.github/SECURITY.ru.md).
- **Изменения:** см. [CONTRIBUTING.ru.md](.github/CONTRIBUTING.ru.md); все
  участники следуют [Кодексу поведения](.github/CODE_OF_CONDUCT.ru.md).

## Лицензия

gospot-repo — свободное программное обеспечение: его можно распространять и
изменять на условиях GNU General Public License, как она опубликована Free
Software Foundation, версии 2 или (по вашему выбору) любой более поздней
версии (SPDX: `GPL-2.0-or-later`). Он распространяется в надежде, что будет
полезен, но БЕЗ КАКИХ-ЛИБО ГАРАНТИЙ; полный текст — в [LICENSE](LICENSE).
У публикуемых пакетов свои лицензии.

## Семейство GoSpot

| Репозиторий | Что это |
| --- | --- |
| [gospot-radio](https://github.com/shaposhnikoff/gospot-radio) | Дашборд, радиопакеты, образ ОС и документация |
| **gospot-repo** (этот) | Подписанный apt-репозиторий для `gospot` и `gospot-radio`: <https://shaposhnikoff.github.io/gospot-repo/> |
| [gospot-hostfiles](https://github.com/shaposhnikoff/gospot-hostfiles) | Справочники и базы ID из первоисточников: <https://shaposhnikoff.github.io/gospot-hostfiles/>, и клиент `HostFilesUpdate.sh` |

Руководства — [Wiki](https://github.com/shaposhnikoff/gospot-radio/wiki),
вопросы и идеи — [Discussions](https://github.com/shaposhnikoff/gospot-radio/discussions).
