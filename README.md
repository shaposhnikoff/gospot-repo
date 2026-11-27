# GoSpot apt repository

[Русская версия](README.ru.md)

Signed apt repository for the two GoSpot packages, published on GitHub Pages:

<https://shaposhnikoff.github.io/gospot-repo/>

| Package | What it is |
| --- | --- |
| `gospot` | the dashboard: status panel, operator page, `/kiosk`, HTTPS management |
| `gospot-radio` | the radio binaries (MMDVMHost, gateways, D-Star), their units and the host-file updater |

Raspberry Pi OS **Bookworm** and **Trixie**, `armhf`.

> **Status: being set up** (backlog item APT-01 in gospot-radio). Until the
> first publication, install the `.deb` files from the
> [gospot-radio releases](https://github.com/shaposhnikoff/gospot-radio/releases).

## How it works

A workflow in this repository builds the site from the public releases of
`gospot-radio`; it needs no write access there:

1. It runs on a schedule, on demand and on a `repository_dispatch` sent by the
   `gospot-radio` release.
2. It downloads the packages of every release, checks their `SHA256SUMS`, and
   builds `dists/bookworm` and `dists/trixie` with `reprepro`. Older versions
   stay available for a rollback.
3. It signs `Release` (`InRelease`, `Release.gpg`) with the GoSpot key, which
   exists only in this repository's Actions secrets.
4. It publishes the result to Pages as an artifact: no package is committed to
   git, so the history stays small.

## Use on a board

Once published:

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

Use `Suites: trixie` on Trixie. Later updates are a plain `sudo apt upgrade`.

## GoSpot repositories

- [gospot-radio](https://github.com/shaposhnikoff/gospot-radio) — the
  dashboard, the radio packages, the OS image and the documentation.
- [gospot-hostfiles](https://github.com/shaposhnikoff/gospot-hostfiles) —
  host files and ID databases from primary sources, and the
  `HostFilesUpdate.sh` client.
- gospot-repo (this one) — the apt repository for the packages.
