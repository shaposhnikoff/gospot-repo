#!/usr/bin/env bash
# Check how releases with builds for several suites are fetched and
# published, with fixture packages and a stub gh (no network, no token):
#
#   1. scripts/fetch-releases.sh --list names each release once per suite of
#      its .deb files; the download splits every release by suite
#      (0.7.0-1+ci.11+trixie -> trixie, no suffix -> RELEASE_SUITE) with the
#      matching SHA256SUMS lines, skips an incomplete release and one whose
#      commit is not on SOURCE_BRANCH;
#   2. scripts/build-repo.sh (in ubuntu:24.04 with reprepro and a throw-away
#      key; skipped without docker) publishes the Bookworm build in bookworm
#      only and the Trixie build in trixie only, gospot in both, one snapshot
#      per suite and release, releases.txt equal to the --list output, and
#      refuses a Trixie build in the bookworm directory.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$here")
t=$(mktemp -d)
trap 'rm -rf -- "$t"' EXIT
fail() { echo "FAIL $*" >&2; exit 1; }

# Fixture releases: deb-10 (bookworm only), deb-11 (bookworm and trixie),
# deb-12 (SHA256SUMS without its trixie build: still uploading), deb-13
# (commit not on the branch).
pkg() { # pkg TAG NAME VERSION
	local p=$t/src/$2-$3
	mkdir -p "$p/DEBIAN" "$t/releases/$1"
	printf 'Package: %s\nVersion: %s\nArchitecture: armhf\nSection: hamradio\nPriority: optional\nMaintainer: test <t@invalid>\nDescription: fixture\n' "$2" "$3" >"$p/DEBIAN/control"
	dpkg-deb --root-owner-group --build "$p" "$t/releases/$1/${2}_${3}_armhf.deb" >/dev/null
}
for run in 10 11 12 13; do
	tag=deb-$run-$(printf '%012d' "$run")
	pkg "$tag" gospot "0.7.0-1+ci.$run"
	pkg "$tag" gospot-radio "0.7.0-1+ci.$run"
	[ "$run" = 10 ] || pkg "$tag" gospot-radio "0.7.0-1+ci.$run+trixie"
	(cd "$t/releases/$tag" && sha256sum -- *.deb >SHA256SUMS)
	[ "$run" != 12 ] || sed -i '/+trixie/d' "$t/releases/$tag/SHA256SUMS"
done
mkdir -p "$t/bin"
cat >"$t/bin/gh" <<'GH'
#!/bin/bash
# Stub gh: the release list, the branch comparison, the download.
set -eu
case "$1 $2" in
"api --paginate")
	for d in "$STUB_RELEASES"/*/; do d=${d%/}; echo "${d##*/} $(cd "$d" && ls -1 | tr '\n' ' ')"; done ;;
"api repos/"*)
	case $2 in *deb-13-*) echo diverged ;; *) echo behind ;; esac ;;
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
list=$("$here/fetch-releases.sh" --list 2>/dev/null)
want_list=$'bookworm deb-10-000000000010\nbookworm deb-11-000000000011\nbookworm deb-12-000000000012\ntrixie deb-11-000000000011\ntrixie deb-12-000000000012'
[ "$list" = "$want_list" ] || fail "--list printed: $list"
echo "PASS --list: one line per release and suite; deb-13 (not on the branch) left out"

"$here/fetch-releases.sh" "$t/incoming" 2>"$t/fetch.log" || { cat "$t/fetch.log"; fail "fetch"; }
grep -q 'skipping release deb-12-000000000012: SHA256SUMS does not list exactly' "$t/fetch.log" || fail "deb-12 not skipped"
got=$(cd "$t/incoming" && find . -type f | LC_ALL=C sort)
want=$(printf '%s\n' \
	./bookworm/deb-10-000000000010/SHA256SUMS ./bookworm/deb-10-000000000010/gospot-radio_0.7.0-1+ci.10_armhf.deb \
	./bookworm/deb-10-000000000010/gospot_0.7.0-1+ci.10_armhf.deb \
	./bookworm/deb-11-000000000011/SHA256SUMS ./bookworm/deb-11-000000000011/gospot-radio_0.7.0-1+ci.11_armhf.deb \
	./bookworm/deb-11-000000000011/gospot_0.7.0-1+ci.11_armhf.deb \
	./trixie/deb-11-000000000011/SHA256SUMS ./trixie/deb-11-000000000011/gospot-radio_0.7.0-1+ci.11+trixie_armhf.deb |
	LC_ALL=C sort)
[ "$got" = "$want" ] || fail "incoming holds: $got"
for d in "$t"/incoming/*/*/; do (cd "$d" && sha256sum --check --strict --quiet SHA256SUMS) || fail "$d SHA256SUMS"; done
[ ! -e "$t/incoming/.download" ] || fail "download directory left behind"
echo "PASS download: each release split by suite with its SHA256SUMS lines; the incomplete deb-12 skipped"

# 2. build-repo.sh
if ! command -v docker >/dev/null; then
	echo "SKIP build-repo.sh: docker is not installed"
	exit 0
fi
cp -a "$t/incoming" "$t/bad"
mv "$t/bad/trixie/deb-11-000000000011/"*.deb "$t/bad/bookworm/deb-10-000000000010/"
(cd "$t/bad/bookworm/deb-10-000000000010" && sha256sum -- *.deb >SHA256SUMS)
rm -rf "$t/bad/trixie"
docker run --rm -v "$root:/repo:ro" -v "$t:/t" -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" ubuntu:24.04 bash -euc '
	trap "chown -R \$HOST_UID:\$HOST_GID /t" EXIT
	apt-get update -qq >/dev/null
	DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends reprepro gnupg gpgv >/dev/null
	export GNUPGHOME=$(mktemp -d)
	gpg --batch --quiet --passphrase "" --quick-generate-key "GoSpot TEST key (throw-away) <test@invalid>" ed25519 sign 1d
	BUILD_COMMIT=test /repo/scripts/build-repo.sh /t/incoming /t/site 2>/t/build.log
	if /repo/scripts/build-repo.sh /t/bad /t/bad-site 2>/t/bad.log; then echo "bad build accepted" >&2; exit 1; fi' || { cat "$t/build.log" "$t/bad.log" 2>/dev/null; fail "build-repo.sh"; }
versions() { awk '/^Package: /{p=$2} /^Version: /{print p, $2}' "$t/site/dists/$1/main/binary-armhf/Packages" | LC_ALL=C sort; }
[ "$(versions bookworm)" = $'gospot 0.7.0-1+ci.11\ngospot-radio 0.7.0-1+ci.11' ] || fail "bookworm: $(versions bookworm)"
[ "$(versions trixie)" = $'gospot 0.7.0-1+ci.11\ngospot-radio 0.7.0-1+ci.11+trixie' ] || fail "trixie: $(versions trixie)"
echo "PASS build: bookworm has the Bookworm build, trixie the +trixie build, gospot in both"
[ "$(versions trixie/snapshots/deb-10-000000000010)" = 'gospot 0.7.0-1+ci.10' ] || fail "trixie snapshot deb-10"
[ "$(versions trixie/snapshots/deb-11-000000000011)" = "$(versions trixie)" ] || fail "trixie snapshot deb-11"
[ "$(versions bookworm/snapshots/deb-10-000000000010)" = $'gospot 0.7.0-1+ci.10\ngospot-radio 0.7.0-1+ci.10' ] || fail "bookworm snapshot deb-10"
echo "PASS snapshots: one per suite and release, with that release's versions"
[ "$(tail -n +2 "$t/site/releases.txt")" = "$(grep -v deb-12 <<<"$list")" ] || fail "releases.txt: $(cat "$t/site/releases.txt")"
echo "PASS releases.txt matches the --list lines of the published releases"
grep -q 'is not a bookworm build' "$t/bad.log" || fail "bad build: $(cat "$t/bad.log")"
echo "PASS a +trixie build in the bookworm directory fails the build: $(grep -o 'version .* build' "$t/bad.log" | head -1)"
