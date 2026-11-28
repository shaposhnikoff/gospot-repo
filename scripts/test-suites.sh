#!/usr/bin/env bash
# Check how releases with builds for several suites are fetched and
# published, with fixture packages and a stub gh (no network, no token):
#
#   1. scripts/fetch-releases.sh --list names each release once per suite of
#      its .deb files; the download splits every release by suite
#      (0.7.0-1+ci.11+trixie -> trixie, no suffix -> RELEASE_SUITE) with the
#      matching SHA256SUMS lines, skips an incomplete release, one whose
#      commit is not on SOURCE_BRANCH, the CI pre-releases and deb-* tags,
#      and keeps the newest KEEP_RELEASES by version (v0.10.0 after v0.9.0);
#   2. scripts/build-repo.sh (in ubuntu:24.04 with reprepro and a throw-away
#      key; skipped without docker) publishes the Bookworm build in bookworm
#      only and the Trixie build in trixie only, gospot in both, one snapshot
#      per suite and release in version order, releases.txt equal to the
#      --list output, and refuses a Trixie build in the bookworm directory.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$here")
t=$(mktemp -d)
trap 'rm -rf -- "$t"' EXIT
fail() { echo "FAIL $*" >&2; exit 1; }

# Fixture releases: v0.9.0 (bookworm only), v0.10.0 (bookworm and trixie),
# v0.10.1 (SHA256SUMS without its trixie build: still uploading), v0.11.0
# (commit not on the branch), the CI pre-release deb-12 (newer packages than
# v0.10.0) and deb-13, an old CI release not marked as a pre-release.
pkg() { # pkg TAG NAME VERSION
	local p=$t/src/$2-$3
	mkdir -p "$p/DEBIAN" "$t/releases/$1"
	printf 'Package: %s\nVersion: %s\nArchitecture: armhf\nSection: hamradio\nPriority: optional\nMaintainer: test <t@invalid>\nDescription: fixture\n' "$2" "$3" >"$p/DEBIAN/control"
	dpkg-deb --root-owner-group --build "$p" "$t/releases/$1/${2}_${3}_armhf.deb" >/dev/null
}
release() { # release TAG VERSION [trixie]
	pkg "$1" gospot "$2"
	pkg "$1" gospot-radio "$2"
	[ -z "${3:-}" ] || pkg "$1" gospot-radio "$2+trixie"
	(cd "$t/releases/$1" && sha256sum -- *.deb >SHA256SUMS)
}
release v0.9.0 0.9.0-1+ci.10
release v0.10.0 0.10.0-1+ci.11 trixie
release v0.10.1 0.10.1-1+ci.12 trixie
sed -i '/+trixie/d' "$t/releases/v0.10.1/SHA256SUMS"
release v0.11.0 0.11.0-1+ci.14 trixie
release deb-12-000000000012 0.10.0-1+ci.12 trixie
touch "$t/releases/deb-12-000000000012/.prerelease"
release deb-13-000000000013 0.10.0-1+ci.13
mkdir -p "$t/bin"
cat >"$t/bin/gh" <<'GH'
#!/bin/bash
# Stub gh: the release list, the branch comparison, the download.
set -eu
case "$1 $2" in
"api --paginate")
	for d in "$STUB_RELEASES"/*/; do
		d=${d%/}; pre=false; [ ! -e "$d/.prerelease" ] || pre=true
		echo "${d##*/} $pre $(cd "$d" && ls -1 | tr '\n' ' ')"
	done ;;
"api repos/"*)
	case $2 in *...v0.11.0) echo diverged ;; *) echo behind ;; esac ;;
"release download")
	tag=$3; shift 3; dir=
	while [ $# -gt 0 ]; do [ "$1" = --dir ] && dir=$2; shift; done
	cp "$STUB_RELEASES/$tag"/* "$dir/" ;;
*) echo "stub gh: $*" >&2; exit 1 ;;
esac
GH
chmod 755 "$t/bin/gh"
export PATH=$t/bin:$PATH STUB_RELEASES=$t/releases

# 1. fetch-releases.sh
list=$("$here/fetch-releases.sh" --list 2>"$t/list.log")
want_list=$'bookworm v0.10.0\nbookworm v0.10.1\nbookworm v0.9.0\ntrixie v0.10.0\ntrixie v0.10.1'
[ "$list" = "$want_list" ] || fail "--list printed: $list"
grep -q 'skipping 1 pre-releases' "$t/list.log" || fail "pre-release not reported: $(cat "$t/list.log")"
grep -q 'skipping release deb-13-000000000013: not a v<major>.<minor>.<patch> tag' "$t/list.log" || fail "deb-13 not skipped"
grep -q 'skipping release v0.11.0: its commit is not on main' "$t/list.log" || fail "v0.11.0 not skipped"
echo "PASS --list: one line per v* release and suite; v0.11.0 (not on the branch), the pre-release deb-12 and the deb-13 tag left out"
list2=$(KEEP_RELEASES=2 "$here/fetch-releases.sh" --list 2>/dev/null)
[ "$list2" = $'bookworm v0.10.0\nbookworm v0.10.1\ntrixie v0.10.0\ntrixie v0.10.1' ] || fail "KEEP_RELEASES=2 --list printed: $list2"
echo "PASS KEEP_RELEASES=2 keeps the two newest versions on the branch (v0.10.1, v0.10.0), not v0.9.0"

"$here/fetch-releases.sh" "$t/incoming" 2>"$t/fetch.log" || { cat "$t/fetch.log"; fail "fetch"; }
grep -q 'skipping release v0.10.1: SHA256SUMS does not list exactly' "$t/fetch.log" || fail "v0.10.1 not skipped"
got=$(cd "$t/incoming" && find . -type f | LC_ALL=C sort)
want=$(printf '%s\n' \
	./bookworm/v0.9.0/SHA256SUMS ./bookworm/v0.9.0/gospot-radio_0.9.0-1+ci.10_armhf.deb \
	./bookworm/v0.9.0/gospot_0.9.0-1+ci.10_armhf.deb \
	./bookworm/v0.10.0/SHA256SUMS ./bookworm/v0.10.0/gospot-radio_0.10.0-1+ci.11_armhf.deb \
	./bookworm/v0.10.0/gospot_0.10.0-1+ci.11_armhf.deb \
	./trixie/v0.10.0/SHA256SUMS ./trixie/v0.10.0/gospot-radio_0.10.0-1+ci.11+trixie_armhf.deb |
	LC_ALL=C sort)
[ "$got" = "$want" ] || fail "incoming holds: $got"
for d in "$t"/incoming/*/*/; do (cd "$d" && sha256sum --check --strict --quiet SHA256SUMS) || fail "$d SHA256SUMS"; done
[ ! -e "$t/incoming/.download" ] || fail "download directory left behind"
echo "PASS download: each release split by suite with its SHA256SUMS lines; the incomplete v0.10.1 skipped"

# 2. build-repo.sh
if ! command -v docker >/dev/null; then
	echo "SKIP build-repo.sh: docker is not installed"
	exit 0
fi
cp -a "$t/incoming" "$t/bad"
mv "$t/bad/trixie/v0.10.0/"*.deb "$t/bad/bookworm/v0.9.0/"
(cd "$t/bad/bookworm/v0.9.0" && sha256sum -- *.deb >SHA256SUMS)
rm -rf "$t/bad/trixie"
cp -a "$t/incoming" "$t/deb"
mv "$t/deb/bookworm/v0.9.0" "$t/deb/bookworm/deb-10-000000000010"
docker run --rm -v "$root:/repo:ro" -v "$t:/t" -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" ubuntu:24.04 bash -euc '
	trap "chown -R \$HOST_UID:\$HOST_GID /t" EXIT
	apt-get update -qq >/dev/null
	DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends reprepro gnupg gpgv >/dev/null
	export GNUPGHOME=$(mktemp -d)
	gpg --batch --quiet --passphrase "" --quick-generate-key "GoSpot TEST key (throw-away) <test@invalid>" ed25519 sign 1d
	BUILD_COMMIT=test /repo/scripts/build-repo.sh /t/incoming /t/site 2>/t/build.log
	if /repo/scripts/build-repo.sh /t/bad /t/bad-site 2>/t/bad.log; then echo "bad build accepted" >&2; exit 1; fi
	if /repo/scripts/build-repo.sh /t/deb /t/deb-site 2>/t/deb.log; then echo "deb-* directory accepted" >&2; exit 1; fi' || { cat "$t/build.log" "$t/bad.log" "$t/deb.log" 2>/dev/null; fail "build-repo.sh"; }
versions() { awk '/^Package: /{p=$2} /^Version: /{print p, $2}' "$t/site/dists/$1/main/binary-armhf/Packages" | LC_ALL=C sort; }
[ "$(versions bookworm)" = $'gospot 0.10.0-1+ci.11\ngospot-radio 0.10.0-1+ci.11' ] || fail "bookworm: $(versions bookworm)"
[ "$(versions trixie)" = $'gospot 0.10.0-1+ci.11\ngospot-radio 0.10.0-1+ci.11+trixie' ] || fail "trixie: $(versions trixie)"
echo "PASS build: bookworm has the Bookworm build, trixie the +trixie build, gospot in both"
[ "$(versions trixie/snapshots/v0.9.0)" = 'gospot 0.9.0-1+ci.10' ] || fail "trixie snapshot v0.9.0: $(versions trixie/snapshots/v0.9.0)"
[ "$(versions trixie/snapshots/v0.10.0)" = "$(versions trixie)" ] || fail "trixie snapshot v0.10.0"
[ "$(versions bookworm/snapshots/v0.9.0)" = $'gospot 0.9.0-1+ci.10\ngospot-radio 0.9.0-1+ci.10' ] || fail "bookworm snapshot v0.9.0: $(versions bookworm/snapshots/v0.9.0)"
echo "PASS snapshots: one per suite and release, in version order (v0.9.0 before v0.10.0), with that release's versions"
grep -q 'bookworm/snapshots/v0.10.0</code>.*bookworm/snapshots/v0.9.0</code>' <(tr -d '\n' <"$t/site/index.html") || fail "index.html does not list v0.10.0 before v0.9.0"
echo "PASS index.html lists the newest snapshot first"
[ "$(tail -n +2 "$t/site/releases.txt")" = "$(grep -v v0.10.1 <<<"$list")" ] || fail "releases.txt: $(cat "$t/site/releases.txt")"
echo "PASS releases.txt matches the --list lines of the published releases"
grep -q 'is not a bookworm build' "$t/bad.log" || fail "bad build: $(cat "$t/bad.log")"
echo "PASS a +trixie build in the bookworm directory fails the build: $(grep -o 'version .* build' "$t/bad.log" | head -1)"
grep -q 'deb-10-000000000010 is not a v<major>.<minor>.<patch> tag' "$t/deb.log" || fail "deb build: $(cat "$t/deb.log")"
echo "PASS a deb-* release directory fails the build"
