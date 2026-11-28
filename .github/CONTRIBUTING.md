# Contributing to gospot-repo

**EN** | [RU](CONTRIBUTING.ru.md)

Thank you for helping. This repository only builds and publishes the signed
apt repository; the packages themselves are made in
[gospot-radio](https://github.com/shaposhnikoff/gospot-radio), so changes to
the dashboard, the radio software or the package contents belong there.

## Before you start

- **Problems with apt** (`apt update` fails, a package cannot be installed,
  the key does not match) go to [Issues](https://github.com/shaposhnikoff/gospot-repo/issues/new/choose).
- **Questions and ideas** go to the GoSpot
  [Discussions](https://github.com/shaposhnikoff/gospot-radio/discussions).
- **Security problems** — a doubt about the signing key, a package that does
  not match its release — are reported privately: see [SECURITY.md](SECURITY.md).
- For anything larger than a small fix, open an issue first.

## Project rules

- **Settings live in [`repo.conf`](../repo.conf)** and the suites in
  [`conf/distributions`](../conf/distributions); scripts read them, nothing
  else hard-codes a suite, a package name or a limit.
- **Nothing binary in git.** No `.deb`, no site build, and never a private
  key or a token. The site is built from the public gospot-radio releases on
  every run.
- **Only `gospot` and `gospot-radio`.** The repository must never carry a
  package that could shadow one from Raspberry Pi OS: boards trust its key
  for every package.
- **Documentation in English and Russian.** `README.md` and `README.ru.md`
  are changed together, with the same headings.

## Testing

```sh
scripts/test-suites.sh                 # per-suite split with fixtures (stub gh; docker for the build)
scripts/test-local.sh /tmp/incoming    # full check with throw-away keys (docker + qemu)
```

[README.md](../README.md#build-and-test-locally) explains what each test
checks. Run the ones your change touches and say in the pull request what you
ran.

## Commits and pull requests

- Work on a branch and open a pull request against `main`; fill in the
  template.
- Commit messages are in English: a short imperative subject, then a body
  that says why.
- One logical change per pull request.

## Licence

gospot-repo is licensed under the GNU General Public License, version 2 or
(at your option) any later version ([LICENSE](../LICENSE)). By contributing
you agree that your contribution is published under the same licence.

Everyone taking part is expected to follow the
[Code of Conduct](CODE_OF_CONDUCT.md).
