# apt-репозиторий GoSpot

[English version](README.md)

Подписанный apt-репозиторий для двух пакетов GoSpot, публикуется на GitHub
Pages:

<https://shaposhnikoff.github.io/gospot-repo/>

| Пакет | Что это |
| --- | --- |
| `gospot` | дашборд: панель состояния, страница оператора, `/kiosk`, HTTPS-управление |
| `gospot-radio` | радиобинарники (MMDVMHost, шлюзы, D-Star), их юниты и обновлятор справочников |

Raspberry Pi OS **Bookworm** и **Trixie**, `armhf`.

> **Статус: настраивается** (пункт бэклога APT-01 в gospot-radio). До первой
> публикации ставьте `.deb` из
> [релизов gospot-radio](https://github.com/shaposhnikoff/gospot-radio/releases).

## Как это работает

Workflow в этом репозитории собирает сайт из публичных релизов
`gospot-radio`; права на запись туда ему не нужны:

1. Он запускается по расписанию, вручную и по `repository_dispatch`, который
   отправляет релиз `gospot-radio`.
2. Он скачивает пакеты всех релизов, сверяет их `SHA256SUMS` и собирает
   `dists/bookworm` и `dists/trixie` через `reprepro`. Старые версии остаются
   доступными для отката.
3. Он подписывает `Release` (`InRelease`, `Release.gpg`) ключом GoSpot,
   который есть только в секретах Actions этого репозитория.
4. Он публикует результат в Pages как артефакт: пакеты в git не коммитятся,
   поэтому история остаётся маленькой.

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

На Trixie укажите `Suites: trixie`. Дальше обновление — обычный
`sudo apt upgrade`.

## Репозитории GoSpot

- [gospot-radio](https://github.com/shaposhnikoff/gospot-radio) — дашборд,
  радиопакеты, образ ОС и документация.
- [gospot-hostfiles](https://github.com/shaposhnikoff/gospot-hostfiles) —
  справочники и базы ID из первоисточников и клиент `HostFilesUpdate.sh`.
- gospot-repo (этот) — apt-репозиторий для пакетов.
