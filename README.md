<p align="center">
  <img src=".github/brand/icon.svg" alt="GoSpot logo" width="112" height="112">
</p>

<h1 align="center">GoSpot apt repository</h1>

<p align="center">
  <b>Signed apt repository for the <code>gospot</code> and <code>gospot-radio</code> packages,<br>
  built from the gospot-radio releases and served from GitHub Pages.</b>
</p>

<p align="center">
  <a href="https://github.com/shaposhnikoff/gospot-repo/actions/workflows/publish.yml"><img src="https://img.shields.io/github/actions/workflow/status/shaposhnikoff/gospot-repo/publish.yml?branch=main&amp;label=publish" alt="Publish status"></a>
  <a href="https://shaposhnikoff.github.io/gospot-repo/"><img src="https://img.shields.io/website?url=https%3A%2F%2Fshaposhnikoff.github.io%2Fgospot-repo%2F&amp;label=apt%20repo" alt="apt repository site"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--2.0--or--later-blue" alt="License: GPL-2.0-or-later"></a>
  <a href="#suites"><img src="https://img.shields.io/badge/suites-bookworm%20%7C%20trixie-a81d33" alt="Suites: bookworm, trixie"></a>
  <a href="https://github.com/shaposhnikoff/gospot-radio"><img src="https://img.shields.io/badge/arch-armhf-c51a4a" alt="Architecture: armhf"></a>
</p>

<p align="center">
  <b>EN</b> | <a href="README.ru.md">RU</a>
  &nbsp;·&nbsp; <a href="https://shaposhnikoff.github.io/gospot-repo/">Site</a>
  &nbsp;·&nbsp; <a href="https://github.com/shaposhnikoff/gospot-radio">gospot-radio</a>
  &nbsp;·&nbsp; <a href="https://github.com/shaposhnikoff/gospot-radio/wiki">Wiki</a>
  &nbsp;·&nbsp; <a href="https://github.com/shaposhnikoff/gospot-radio/discussions">Discussions</a>
</p>

Signed apt repository for the two GoSpot packages, published on GitHub Pages:

<https://shaposhnikoff.github.io/gospot-repo/>

| Package | What it is |
| --- | --- |
| `gospot` | the dashboard: status panel, operator page, `/kiosk`, HTTPS management |
| `gospot-radio` | the radio binaries (MMDVMHost, gateways, D-Star), their units and the host-file updater |

Raspberry Pi OS **Bookworm** and **Trixie**, `armhf`.

> **Status: published.** The site is updated hourly from the gospot-radio
> releases on `main`. Signing key fingerprint:
> `BAE2 BDB8 5D5A A85A CC6C 174F 94D8 D3BA 03C7 0201`.

## Why gospot-repo

- **Plain `apt`.** Install once, then `apt update && apt upgrade` like any
  other Debian package; the `gospot` package keeps the source for you.
- **Signed and checked.** Every suite and snapshot is signed, every package is
  checked against the `SHA256SUMS` of its release before it is published.
- **Rollback built in.** Each release stays available as a signed snapshot.
- **Nothing in git.** The whole site is rebuilt from public releases; no
  package is ever committed.
- **Right build for the OS.** Bookworm and Trixie get the `gospot-radio`
  build made for them.

## Contents

- [Use on a board](#use-on-a-board) · [Rollback](#rollback)
- [How it works](#how-it-works) · [Site layout](#site-layout) · [Suites](#suites)
- [Maintainer setup](#maintainer-setup) · [Build and test locally](#build-and-test-locally)
- [Support and contributing](#support-and-contributing) · [Licence](#licence)
  · [GoSpot family](#gospot-family)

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

Later updates are a plain `sudo apt update && sudo apt upgrade`. Compare the
key fingerprint with the one shown on the [site](https://shaposhnikoff.github.io/gospot-repo/).

**Trixie:** use `Suites: trixie`. It carries `gospot`, and `gospot-radio`
from the releases that include a Trixie build; see [Suites](#suites).

The `gospot` package itself ships the key and writes this source on Bookworm
and Trixie (gospot-radio `docs/INSTALL.md`), so after the first install the
file is kept by the package and the commands above are only needed once.

### Rollback

Every release is kept as a signed snapshot of the suite, named after its
tag. To go back, point `Suites:` in `/etc/apt/sources.list.d/gospot.sources`
at the snapshot of the release you want, then install its versions:

```sh
sudo sed -i 's|^Suites: .*|Suites: bookworm/snapshots/v0.12.1|' \
  /etc/apt/sources.list.d/gospot.sources
sudo apt update
sudo apt install --allow-downgrades gospot=0.12.1-1+ci.24 gospot-radio=0.12.1-1+ci.24
```

Until 2026-11-28 the repository published the CI releases
`deb-<run>-<sha12>`; their snapshots (`bookworm/snapshots/deb-9-…`) are gone
since it publishes version releases only.

The site lists every snapshot with its versions. Set `Suites: bookworm` again
to follow new releases. Each `.deb` can also be downloaded directly from
`pool/main/g/`.

## How it works

The workflow [`publish.yml`](.github/workflows/publish.yml) builds the whole
site from the public releases of `gospot-radio` on every run; it needs no
access to `gospot-radio` beyond reading it, and no package is ever committed
to git.

1. **Triggers:** hourly, on demand (*Run workflow*), and on a
   `repository_dispatch` of type `gospot-release`, which the gospot-radio
   release job sends when it has a token for it. A scheduled run that finds
   the same releases and the same commit of this repository as the published
   `releases.txt` stops there.
2. **Selection** ([`scripts/fetch-releases.sh`](scripts/fetch-releases.sh),
   rules in [`repo.conf`](repo.conf)): the version releases tagged
   `v<major>.<minor>.<patch>` (`v0.12.1`; gospot-radio CI creates one per
   package version on `main`), not drafts or pre-releases, whose commit is on
   `main` of gospot-radio, the newest `KEEP_RELEASES` (40) by version. The
   pre-releases `deb-<run>-<sha12>` that CI publishes for every push of every
   branch never reach boards, so the repository moves only when a version is
   released. A release whose `SHA256SUMS` is missing or does not
   list exactly its `.deb` files is skipped with a warning; it is probably
   still uploading. Each
   release is split by suite: a `.deb` whose version ends in `+<suite>` for a
   suite other than `RELEASE_SUITE` (`0.7.0-1+ci.42+trixie`) goes to that
   suite, every other one to `RELEASE_SUITE`, each with its `SHA256SUMS`
   lines (`version_suite` in [`scripts/lib.sh`](scripts/lib.sh)).
3. **Build** ([`scripts/build-repo.sh`](scripts/build-repo.sh), reprepro with
   [`conf/distributions`](conf/distributions)): every release is checked
   against its `SHA256SUMS` and must contain only `gospot` / `gospot-radio`
   for `armhf`, each in the suite its version names, or the run fails and
   the published site stays as it was. The releases are added oldest version
   first (`v0.9.0` before `v0.10.0`), all suites of a release together; after each one every suite it changed
   is saved as the snapshot `<suite>/snapshots/<tag>`.
4. **Signing:** every `Release` (suites and snapshots) gets `InRelease` and
   `Release.gpg` from the key in the secret `GPG_PRIVATE_KEY`; the script
   checks each signature with `gpgv` before publishing. The public key is
   published as `gospot.gpg` (binary, for `Signed-By`) and `gospot.asc`.
5. **Deploy:** `actions/upload-pages-artifact` and `actions/deploy-pages`.

### Site layout

```
dists/<suite>/InRelease, Release, Release.gpg       newest version of each package
dists/<suite>/main/binary-armhf/Packages{,.gz}
dists/<suite>/snapshots/<tag>/...                   the suite right after release <tag>
pool/main/g/gospot{,-radio}/*.deb                   every published version, stored once
gospot.gpg, gospot.asc                              public signing key
index.html                                          versions, snapshots, instructions
releases.txt                                        what the site was built from
```

reprepro keeps one version of a package per suite. The snapshots keep the
older versions referenced, so their files stay in `pool/` and stay
installable with apt. About 5.5 MB per release; 40 releases are about 220 MB
of the 1 GB Pages limit.

### Suites

The CI releases are built on **Bookworm** (`RELEASE_SUITE`). Since
gospot-radio's `CI_RADIO_SUITES` setting can also name `trixie`, a release may
carry a second `gospot-radio` built on Trixie, versioned `<version>+trixie`.

- `bookworm` gets `gospot` and the Bookworm build of `gospot-radio`.
- `trixie` gets `gospot` and only the `+trixie` builds of `gospot-radio`.
  `gospot` is suite-independent (a static Go binary and Python helpers; it
  depends on `python3 (>= 3.11)`, `systemd`, `sudo`, `openssl`, `adduser` and
  `ca-certificates`) and is built once, so its Bookworm build is published in
  both (`PORTABLE_PACKAGES` in `repo.conf`). `gospot-radio` is not portable:
  its D-Star daemons link wxWidgets and ALSA, whose armhf ABI changed with
  Trixie's 64-bit `time_t` transition (`libwxbase3.2-1t64`,
  `libasound2t64`). A Bookworm build would install on Trixie and then
  misbehave, so it is never offered there, and `build-repo.sh` refuses a
  `+trixie` build in `bookworm`. Releases without a Trixie build add nothing
  to `trixie` but `gospot`; Trixie boards keep their `gospot-radio` until the
  first release with one.
- The `+trixie` suffix sorts after the plain version, so a board moved from
  Bookworm to Trixie upgrades to the Trixie build of the same release.

[`scripts/test-suites.sh`](scripts/test-suites.sh) checks this with fixture
releases and a stub `gh`: the `--list` lines, the split download, and (with
docker) the published `Packages` and snapshots of both suites.

## Maintainer setup

One-time steps for the repository owner. Nothing is published before them;
until the secret exists, every workflow run fails with
"GPG_PRIVATE_KEY is not set".

### 1. Create the signing key

Use a temporary keyring so the key does not end up in your everyday one:

```sh
export GNUPGHOME=$(mktemp -d)

# ed25519, no passphrase, no expiry (an expired key stops apt on every board):
gpg --batch --passphrase '' \
  --quick-generate-key 'GoSpot apt repository' ed25519 sign never
# or RSA 4096:
#   gpg --batch --passphrase '' --quick-generate-key 'GoSpot apt repository' rsa4096 sign never
# or with a passphrase (asked interactively; store it as GPG_PASSPHRASE below):
#   gpg --quick-generate-key 'GoSpot apt repository' ed25519 sign never

fpr=$(gpg --with-colons --list-secret-keys | awk -F: '$1 == "fpr" { print $10; exit }')
echo "$fpr"
gpg --armor --export-secret-keys "$fpr" > gospot-signing-key.asc
cp "$GNUPGHOME/openpgp-revocs.d/$fpr.rev" gospot-signing-key.rev
```

Keep `gospot-signing-key.asc` (and the passphrase) and the revocation
certificate `gospot-signing-key.rev` offline, e.g. in a password manager.

### 2. Store it in this repository's secrets

```sh
gh secret set GPG_PRIVATE_KEY --repo shaposhnikoff/gospot-repo < gospot-signing-key.asc
gh secret set GPG_PASSPHRASE  --repo shaposhnikoff/gospot-repo   # only with a passphrase; prompts
gh variable set GPG_KEY_ID    --repo shaposhnikoff/gospot-repo --body "$fpr"   # optional
```

`GPG_KEY_ID` is needed only if the secret holds more than one secret key.
Then remove the local copies: `shred -u gospot-signing-key.asc` (after the
offline backup) and `rm -rf "$GNUPGHOME"`.

### 3. Enable Pages from GitHub Actions

Settings → Pages → Build and deployment → Source: **GitHub Actions**, or:

```sh
gh api -X POST repos/shaposhnikoff/gospot-repo/pages -f build_type=workflow
```

### 4. First publication

Actions → *Publish the apt repository* → *Run workflow*, or
`gh workflow run publish.yml --repo shaposhnikoff/gospot-repo`. Then check
the site, the fingerprint on it, and `apt update` on a board.

### 5. Optional: publish right after each release

Without this, a new release appears within an hour. To publish at once,
create a fine-grained personal access token with access to
`shaposhnikoff/gospot-repo` only and the permission **Contents: Read and
write** (needed for `repository_dispatch`), and store it in gospot-radio:

```sh
gh secret set GOSPOT_REPO_DISPATCH_TOKEN --repo shaposhnikoff/gospot-radio
```

The gospot-radio release job skips the dispatch when the secret is absent.

### Changing the key

Publishing with a new key breaks `apt update` on every board until it has
the new `gospot.gpg`. Ship the new public key to boards first (for example
in a `gospot` release that installs it next to the old one), then swap the
secret.

## Build and test locally

```sh
scripts/fetch-releases.sh --list                 # what would be published
scripts/fetch-releases.sh /tmp/incoming          # download (gh, any token)
scripts/build-repo.sh /tmp/incoming /tmp/site    # needs reprepro and a secret key in GNUPGHOME
scripts/test-local.sh /tmp/incoming              # full check with throw-away keys (docker + qemu)
scripts/test-suites.sh                           # per-suite split with fixtures (stub gh; docker for the build)
```

`test-local.sh` builds the site in `ubuntu:24.04` with a throw-away key,
serves it on `127.0.0.1`, and runs apt in armv7 `debian:bookworm` and
`debian:trixie` containers: `apt-get update` must accept the real site,
`apt-cache policy` must show the newest versions, `apt-get install -s`
must resolve both packages against the Debian archive, a snapshot must
work, and a changed `Packages`, an unsigned copy, an edited `InRelease`, a
replaced `.deb` and a foreign key must all be rejected.

## Support and contributing

- **Questions and ideas:** GoSpot [Discussions](https://github.com/shaposhnikoff/gospot-radio/discussions);
  guides in the [Wiki](https://github.com/shaposhnikoff/gospot-radio/wiki).
  More in [SUPPORT.md](.github/SUPPORT.md).
- **apt problems:** [Issues](https://github.com/shaposhnikoff/gospot-repo/issues/new/choose);
  dashboard and radio bugs go to
  [gospot-radio](https://github.com/shaposhnikoff/gospot-radio/issues/new/choose).
- **Security problems:** privately, as described in [SECURITY.md](.github/SECURITY.md).
- **Changes:** see [CONTRIBUTING.md](.github/CONTRIBUTING.md); everyone
  follows the [Code of Conduct](.github/CODE_OF_CONDUCT.md).

## Licence

gospot-repo is free software: you can redistribute it and/or modify it under
the terms of the GNU General Public License as published by the Free Software
Foundation, either version 2 of the License, or (at your option) any later
version (SPDX: `GPL-2.0-or-later`). It is distributed in the hope that it will
be useful, but WITHOUT ANY WARRANTY; see [LICENSE](LICENSE) for the full
text. The packages it publishes carry their own licences.

## GoSpot family

| Repository | What it is |
| --- | --- |
| [gospot-radio](https://github.com/shaposhnikoff/gospot-radio) | The dashboard, the radio packages, the OS image and the documentation |
| **gospot-repo** (this one) | The signed apt repository for `gospot` and `gospot-radio`, at <https://shaposhnikoff.github.io/gospot-repo/> |
| [gospot-hostfiles](https://github.com/shaposhnikoff/gospot-hostfiles) | Host files and ID databases from primary sources, at <https://shaposhnikoff.github.io/gospot-hostfiles/>, and the `HostFilesUpdate.sh` client |

Guides: [Wiki](https://github.com/shaposhnikoff/gospot-radio/wiki) ·
questions and ideas: [Discussions](https://github.com/shaposhnikoff/gospot-radio/discussions).
