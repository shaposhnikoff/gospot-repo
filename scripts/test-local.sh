#!/usr/bin/env bash
# End-to-end check of the repository build, run on a development machine.
#
#   scripts/test-local.sh INCOMING
#
# INCOMING is a download made by scripts/fetch-releases.sh. The script
#
#   1. creates two throw-away signing keys in a temporary GNUPGHOME (the first
#      with a passphrase, to exercise GPG_PASSPHRASE), deleted at exit;
#   2. builds the site with scripts/build-repo.sh in ubuntu:24.04, the
#      runner image of the publish workflow;
#   3. makes broken copies of it: a Packages file changed after signing, a
#      repository with no signature, an InRelease edited after signing, a
#      .deb replaced in the pool;
#   4. serves everything with python3 -m http.server on 127.0.0.1;
#   5. runs apt in debian:bookworm and debian:trixie armv7 containers (qemu)
#      and checks that apt accepts the real site, shows the versions, can
#      download and resolve both packages, accepts a snapshot, and rejects
#      every broken copy and a key that did not sign the repository. Trixie
#      must offer the newest +trixie gospot-radio build if INCOMING has one,
#      and no gospot-radio at all otherwise.
#
# Needs docker with an ARM binfmt handler (qemu-user-static), python3, gpg.
# It pulls ubuntu:24.04 and the linux/arm/v7 debian:bookworm and
# debian:trixie images; with Docker's classic image store that pull retags
# debian:bookworm and debian:trixie to their armv7 variants.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$here")
. "$here/lib.sh"

[ $# -eq 1 ] || die "usage: $0 INCOMING"
incoming=$(cd "$1" && pwd) || die "no such directory: $1"
for tool in docker python3 gpg; do command -v "$tool" >/dev/null || die "$tool is not installed"; done

tmp=$(mktemp -d)
server=
cleanup() {
	[ -z "$server" ] || kill "$server" 2>/dev/null || true
	gpgconf --homedir "$tmp/gnupg" --kill all 2>/dev/null || true
	rm -rf -- "$tmp"
}
trap cleanup EXIT

# 1. Throw-away keys. Never use them for anything else.
mkdir -m 700 "$tmp/gnupg" "$tmp/other"
head -c 24 /dev/urandom | base64 >"$tmp/pass"
gpg --homedir "$tmp/gnupg" --batch --quiet --pinentry-mode loopback --passphrase-file "$tmp/pass" \
	--quick-generate-key 'GoSpot TEST key (throw-away) <test@invalid>' ed25519 sign 1d
gpg --homedir "$tmp/gnupg" --batch --pinentry-mode loopback --passphrase-file "$tmp/pass" \
	--armor --export-secret-keys >"$tmp/secret.asc"
gpg --homedir "$tmp/other" --batch --quiet --passphrase '' \
	--quick-generate-key 'Unrelated TEST key <other@invalid>' ed25519 sign 1d
gpg --homedir "$tmp/other" --batch --export >"$tmp/other.gpg"
gpgconf --homedir "$tmp/other" --kill all 2>/dev/null || true

# 2. Build as the workflow does: import the secret, then build-repo.sh.
echo "== build (ubuntu:24.04)" >&2
docker run --rm -v "$root:/repo:ro" -v "$incoming:/incoming:ro" -v "$tmp:/t" \
	-e BUILD_COMMIT=local-test -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" ubuntu:24.04 bash -euc '
	apt-get update -qq >/dev/null
	DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends reprepro gnupg gpgv >/dev/null
	export GNUPGHOME=$(mktemp -d)
	gpg --batch --quiet --import </t/secret.asc
	export GPG_PASSPHRASE=$(cat /t/pass)
	/repo/scripts/build-repo.sh /incoming /t/site
	chown -R "$HOST_UID:$HOST_GID" /t/site'

# 3. Broken copies.
copy() { mkdir "$tmp/$1" && tar -C "$tmp/site" "${@:2}" -cf - . | tar -C "$tmp/$1" -xf -; }
copy tampered-packages
copy unsigned --exclude=InRelease --exclude=Release.gpg
copy tampered-inrelease
for suite in bookworm trixie; do
	packages=$tmp/tampered-packages/dists/$suite/main/binary-armhf/Packages
	sed -i '0,/^Description: /s//Description: TAMPERED /' "$packages"
	gzip -9cn "$packages" >"$packages.gz"
	sed -i '0,/main\/binary-armhf\/Packages$/s/^ [0-9a-f]\{8\}/ 00000000/' "$tmp/tampered-inrelease/dists/$suite/InRelease"
done
copy tampered-deb
deb=$(find "$tmp/tampered-deb/pool" -name 'gospot_*.deb' | LC_ALL=C sort -V | tail -1)
printf 'x' | dd of="$deb" bs=1 seek=100 conv=notrunc status=none

# 4. Serve.
port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
python3 -m http.server --bind 127.0.0.1 --directory "$tmp" "$port" >/dev/null 2>&1 &
server=$!
sleep 1

# 5. apt on armv7 Debian. check NAME URL SUITE KEYRING EXPECT [PATTERN]
#    EXPECT ok: apt-get update must succeed with no warning about the source;
#    EXPECT fail: it must fail or refuse the source, and print PATTERN.
cat >"$tmp/check.sh" <<'CHECK'
set -u
base=http://127.0.0.1:$PORT
fails=0
apt_case() { # apt_case NAME URL SUITE KEYRING: run apt-get update against one source only
	d=/work/$1
	mkdir -p "$d/parts" "$d/lists/partial" "$d/cache/archives/partial"
	printf 'Types: deb\nURIs: %s\nSuites: %s\nComponents: main\nSigned-By: %s\n' "$2" "$3" "$4" >"$d/parts/gospot.sources"
	APT=(-o Dir::Etc::SourceList=/dev/null -o Dir::Etc::SourceParts="$d/parts"
		-o Dir::State::Lists="$d/lists" -o Dir::Cache="$d/cache" -o APT::Get::List-Cleanup=0)
	apt-get "${APT[@]}" update >"$d/update.log" 2>&1
}
expect() { # expect NAME ok|fail URL SUITE KEYRING [PATTERN]
	apt_case "$1" "$3" "$4" "$5"; rc=$?
	log=/work/$1/update.log
	if [ "$2" = ok ]; then
		if [ $rc -eq 0 ] && ! grep -qE '^(W|E):' "$log"; then echo "PASS $1: apt-get update accepted the repository"
		else echo "FAIL $1: apt-get update rc=$rc"; sed 's/^/    /' "$log"; fails=$((fails + 1)); fi
	else
		if grep -qE "$6" "$log" && { [ $rc -ne 0 ] || grep -qE '^(W|E):' "$log"; }; then
			echo "PASS $1: rejected (rc=$rc): $(grep -E "^(W|E):" "$log" | head -1 | cut -c1-200)"
		else echo "FAIL $1: not rejected as expected (rc=$rc)"; sed 's/^/    /' "$log"; fails=$((fails + 1)); fi
	fi
}
key=/keys/gospot.gpg
candidate() { apt-cache "${APT[@]}" policy "$1" | grep -qxF "  Candidate: $2"; }
case $SUITE in
bookworm)
	expect real ok "$base/site" bookworm "$key"
	echo "-- apt-cache policy gospot gospot-radio (real site)"
	apt-cache "${APT[@]}" policy gospot gospot-radio
	candidate gospot "$WANT_GOSPOT" && candidate gospot-radio "$WANT_RADIO" &&
		echo "PASS real: candidates are gospot $WANT_GOSPOT, gospot-radio $WANT_RADIO" || { echo "FAIL real: unexpected candidates"; fails=$((fails + 1)); }
	# with the Debian archive as well, so dependencies resolve
	mkdir -p /work/both && cp /etc/apt/sources.list.d/debian.sources /work/real/parts/gospot.sources /work/both/
	BOTH=(-o Dir::Etc::SourceList=/dev/null -o Dir::Etc::SourceParts=/work/both
		-o Dir::State::Lists=/work/both-lists -o Dir::Cache=/work/both-cache)
	mkdir -p /work/both-lists/partial /work/both-cache/archives/partial
	apt-get "${BOTH[@]}" update -qq >/work/both-update.log 2>&1 || { echo "FAIL both: update"; cat /work/both-update.log; fails=$((fails + 1)); }
	if apt-get "${BOTH[@]}" install -s gospot gospot-radio >/work/sim.log 2>&1; then
		echo "PASS resolve: apt-get install -s gospot gospot-radio resolves with the Debian archive: $(grep -c '^Inst ' /work/sim.log) packages, incl. $(grep -E '^Inst gospot' /work/sim.log | cut -d' ' -f2,3 | tr '\n' ' ')"
	else echo "FAIL resolve"; cat /work/sim.log; fails=$((fails + 1)); fi
	if apt-get "${BOTH[@]}" install -y -qq --download-only gospot gospot-radio >/work/dl.log 2>&1 &&
		ls "/work/both-cache/archives/gospot_${WANT_GOSPOT}_armhf.deb" "/work/both-cache/archives/gospot-radio_${WANT_RADIO}_armhf.deb" >/dev/null; then
		echo "PASS download: both .deb files downloaded and checked against the signed index"
	else echo "FAIL download"; cat /work/dl.log; fails=$((fails + 1)); fi
	expect snapshot ok "$base/site" "bookworm/snapshots/$SNAP_TAG" "$key"
	apt-cache "${APT[@]}" policy gospot gospot-radio | grep -E '^[a-z]|Candidate'
	candidate gospot "$SNAP_GOSPOT" &&
		echo "PASS snapshot: $SNAP_TAG offers gospot $SNAP_GOSPOT" || { echo "FAIL snapshot: unexpected candidate"; fails=$((fails + 1)); }
	expect tampered-packages fail "$base/tampered-packages" bookworm "$key" 'Hash Sum mismatch|unexpected size|Mirror sync'
	expect unsigned fail "$base/unsigned" bookworm "$key" 'is not signed|NO_PUBKEY|does not have a Release file'
	expect tampered-inrelease fail "$base/tampered-inrelease" bookworm "$key" 'BADSIG|signature|not signed'
	expect wrong-key fail "$base/site" bookworm /keys/other.gpg 'NO_PUBKEY|not signed|signature'
	apt_case tampered-deb "$base/tampered-deb" bookworm "$key"
	if (cd /work/tampered-deb && apt-get "${APT[@]}" download gospot) >/work/tdeb.log 2>&1; then
		echo "FAIL tampered-deb: apt accepted a modified .deb"; fails=$((fails + 1))
	elif grep -qE 'Hash Sum mismatch|unexpected size' /work/tdeb.log; then
		echo "PASS tampered-deb: rejected: $(grep -E 'Hash Sum mismatch|unexpected size' /work/tdeb.log | head -1 | cut -c1-200)"
	else echo "FAIL tampered-deb: failed for another reason"; cat /work/tdeb.log; fails=$((fails + 1)); fi
	;;
trixie)
	expect trixie ok "$base/site" trixie "$key"
	apt-cache "${APT[@]}" policy gospot gospot-radio | grep -E '^[a-z]|Candidate'
	if [ -n "$WANT_RADIO_TRIXIE" ]; then
		candidate gospot "$WANT_GOSPOT" && candidate gospot-radio "$WANT_RADIO_TRIXIE" &&
			echo "PASS trixie: gospot $WANT_GOSPOT and the Trixie build gospot-radio $WANT_RADIO_TRIXIE offered" ||
			{ echo "FAIL trixie: unexpected contents"; fails=$((fails + 1)); }
	else
		candidate gospot "$WANT_GOSPOT" && ! apt-cache "${APT[@]}" show gospot-radio >/dev/null 2>&1 &&
			echo "PASS trixie: gospot $WANT_GOSPOT offered, gospot-radio (Bookworm build) not offered" ||
			{ echo "FAIL trixie: unexpected contents"; fails=$((fails + 1)); }
	fi
	expect trixie-snapshot ok "$base/site" "trixie/snapshots/$SNAP_TAG" "$key"
	expect trixie-tampered-packages fail "$base/tampered-packages" trixie "$key" 'Hash Sum mismatch|unexpected size|Mirror sync'
	expect trixie-unsigned fail "$base/unsigned" trixie "$key" 'is not signed|NO_PUBKEY|does not have a Release file'
	expect trixie-tampered-inrelease fail "$base/tampered-inrelease" trixie "$key" 'BADSIG|signature|not signed|Bad signature'
	expect trixie-wrong-key fail "$base/site" trixie /keys/other.gpg 'NO_PUBKEY|not signed|signature|Missing key'
	;;
esac
echo "$SUITE: $fails failure(s)"
exit $fails
CHECK
mkdir "$tmp/keys" && cp "$tmp/site/gospot.gpg" "$tmp/other.gpg" "$tmp/keys/"

# Expected versions, from INCOMING: the newest of each package in a suite's
# directory (gospot is built for bookworm and published in both), and the
# gospot version of the second-newest release for the snapshot check.
newest() { # newest PACKAGE SUITE
	find "$incoming/$2" -name "$1_*_armhf.deb" -printf '%f\n' 2>/dev/null | sed "s/^$1_//; s/_armhf\.deb\$//" | sort -V | tail -1
}
snap_tag=$(find "$incoming/bookworm" -mindepth 1 -maxdepth 1 -type d -name 'deb-*' -printf '%f\n' | sort -t- -k2,2n | tail -2 | head -1)
snap_dir=$incoming/bookworm/$snap_tag
snap_deb=$(find "$snap_dir" -name 'gospot_*_armhf.deb')
want=(-e WANT_GOSPOT="$(newest gospot bookworm)" -e WANT_RADIO="$(newest gospot-radio bookworm)"
	-e WANT_RADIO_TRIXIE="$(newest gospot-radio trixie)"
	-e SNAP_TAG="${snap_dir##*/}" -e SNAP_GOSPOT="$(basename "$snap_deb" | sed 's/^gospot_//; s/_armhf\.deb$//')")
echo "expecting: ${want[*]}" >&2

rc=0
for suite in bookworm trixie; do
	echo "== apt checks in debian:$suite (linux/arm/v7)" >&2
	docker run --rm --platform linux/arm/v7 --network host -e PORT="$port" -e SUITE="$suite" "${want[@]}" \
		-v "$tmp/check.sh:/check.sh:ro" -v "$tmp/keys:/keys:ro" "debian:$suite" \
		bash -c 'mkdir /work && bash /check.sh' || rc=1
done
[ $rc -eq 0 ] && echo "ALL CHECKS PASSED" || echo "SOME CHECKS FAILED"
exit $rc
