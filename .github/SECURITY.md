# Security policy

**EN** | [RU](SECURITY.ru.md)

Every GoSpot board trusts this repository's signing key, so problems with the
key, the signatures or the published packages matter for all of them.

## Reporting a vulnerability

Please **do not** open a public issue for a security problem. Report it
privately through GitHub:

1. Open [**Report a vulnerability**](https://github.com/shaposhnikoff/gospot-repo/security/advisories/new)
   (the *Security* tab of this repository → *Report a vulnerability*).
2. Describe what you found and how to reproduce it: the URL on the site, the
   `apt` output, the file and the checksum you expected.

Only the maintainers see the report. You will get an answer in the advisory;
this is a spare-time project, so please allow a few days.

## What to report

- The site serves a package whose SHA-256 does not match the
  [gospot-radio release](https://github.com/shaposhnikoff/gospot-radio/releases)
  it came from, or a package other than `gospot` and `gospot-radio`.
- A `Release`, `InRelease` or `Release.gpg` that does not verify against the
  published key, or a key whose fingerprint differs from
  `BAE2 BDB8 5D5A A85A CC6C 174F 94D8 D3BA 03C7 0201`.
- Anything in the scripts or the workflow that could leak the signing key or
  publish something that was not in a release.

Problems in the packages themselves (the dashboard, the radio software) are
handled in [gospot-radio](https://github.com/shaposhnikoff/gospot-radio/security/policy).

## Supported versions

Only the currently published site is supported. Snapshots of older releases
stay signed for rollback, but fixes land in new releases only.
