#!/usr/bin/env bash
# Build the signed GoSpot apt repository from downloaded releases.
#
#   scripts/build-repo.sh INCOMING SITE
#
# INCOMING/<suite>/<tag>/ holds the .deb files of one release for one suite
# and their SHA256SUMS, as scripts/fetch-releases.sh writes them; <tag> is
# v<major>.<minor>.<patch>, and one release can have a directory in several
# suites.
# SITE must not exist yet. It receives:
#
#   dists/<suite>/{Release,InRelease,Release.gpg,main/binary-armhf/Packages*}
#       the newest version of each package (what apt upgrade installs)
#   dists/<suite>/snapshots/<tag>/...
#       a signed snapshot of the suite as it was right after release <tag>,
#       for a rollback with apt (see index.html)
#   pool/main/...        every published .deb (one copy, shared by all suites)
#   gospot.gpg, gospot.asc   the public signing key, binary and armored
#   index.html           the published versions and how to use them
#   releases.txt         "build <commit>" and the "<suite> <tag>" lines used
#
# Releases are applied oldest first, all suites of one release before its
# snapshots. A checksum mismatch, a .deb that SHA256SUMS does not list, a
# package outside PACKAGES (repo.conf), or a .deb whose version names another
# suite than its directory (version_suite in lib.sh) fails the build:
# nothing half-checked is ever signed.
#
# Signing: the secret key GPG_KEY_ID in GNUPGHOME (default: the only secret
# key there); GPG_PASSPHRASE unlocks it if set. BUILD_COMMIT (default: the
# commit of this checkout) is recorded in releases.txt.
#
# Needs reprepro, gpg, gpgv, sha256sum, dpkg-deb, awk.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$here")
. "$here/lib.sh"
load_conf "$root/repo.conf"

[ $# -eq 2 ] || die "usage: $0 INCOMING SITE"
incoming=$(cd "$1" && pwd) || die "no such directory: $1"
site=$2
[ ! -e "$site" ] || die "$site already exists; give a new directory"
for tool in reprepro gpg gpgv sha256sum dpkg-deb awk; do
	command -v "$tool" >/dev/null || die "$tool is not installed"
done

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$site"
site=$(cd "$site" && pwd)

# --- Signing key -------------------------------------------------------------
gpg_secret_fprs() {
	gpg --batch --with-colons --list-secret-keys "$@" 2>/dev/null |
		awk -F: '$1 == "sec" { want = 1; next } want && $1 == "fpr" { print $10; want = 0 }'
}
fprs=$(gpg_secret_fprs ${GPG_KEY_ID:+"$GPG_KEY_ID"})
[ -n "$fprs" ] || die "no secret signing key${GPG_KEY_ID:+ $GPG_KEY_ID} in ${GNUPGHOME:-~/.gnupg}"
[ "$(wc -l <<<"$fprs")" -eq 1 ] || die "several secret keys found; set GPG_KEY_ID"
fpr=$fprs
sign() { # sign FILE: write InRelease and Release.gpg next to a Release file
	local dir pass=()
	dir=$(dirname "$1")
	if [ -n "${GPG_PASSPHRASE:-}" ]; then
		pass=(--pinentry-mode loopback --passphrase-fd 3)
	fi
	gpg --batch --yes --quiet --local-user "$fpr" --digest-algo SHA512 "${pass[@]}" \
		--clearsign --output "$dir/InRelease" "$1" 3<<<"${GPG_PASSPHRASE:-}" || return 1
	gpg --batch --yes --quiet --local-user "$fpr" --digest-algo SHA512 "${pass[@]}" \
		--armor --detach-sign --output "$dir/Release.gpg" "$1" 3<<<"${GPG_PASSPHRASE:-}"
}
gpg --batch --export --export-options export-minimal "$fpr" >"$site/gospot.gpg"
gpg --batch --export --export-options export-minimal --armor "$fpr" >"$site/gospot.asc"
[ -s "$site/gospot.gpg" ] || die "cannot export the public key $fpr"

# --- Releases ------------------------------------------------------------------
# releases: "<version> <suite> <tag>", oldest version first (v0.9.0 before
# v0.10.0).
releases=
for dir in "$incoming"/*/*/; do
	[ -d "$dir" ] || continue
	dir=${dir%/}
	tag=${dir##*/}
	suite=$(basename "$(dirname "$dir")")
	in_list "$suite" "$SUITES" || die "$dir: suite $suite is not in SUITES ($SUITES)"
	[[ $tag =~ $TAG_RE ]] || die "$dir: $tag is not a v<major>.<minor>.<patch> tag"
	releases+="${tag#v} $suite $tag"$'\n'
done
releases=$(LC_ALL=C sort -k1,1V -k3,3 <<<"$releases" | awk 'NF')
[ -n "$releases" ] || die "no release found under $incoming/<suite>/<tag>/"

# verify DIR: SHA256SUMS lists exactly the .deb files of DIR and matches them.
verify() {
	local dir=$1 name listed present deb pkg arch suite_of_dir
	suite_of_dir=$(basename "$(dirname "$dir")")
	[ -f "$dir/SHA256SUMS" ] || die "$dir: no SHA256SUMS"
	listed=$(awk '{ sub(/^\*/, "", $2); print $2 }' "$dir/SHA256SUMS" | LC_ALL=C sort)
	while read -r name; do
		[[ $name =~ ^[A-Za-z0-9][A-Za-z0-9._+~-]*\.deb$ ]] || die "$dir: SHA256SUMS names $name, not a .deb file name"
	done <<<"$listed"
	present=$(cd "$dir" && ls -1 -- *.deb 2>/dev/null | LC_ALL=C sort) || present=
	[ "$listed" = "$present" ] || die "$dir: SHA256SUMS lists [${listed//$'\n'/ }] but the release holds [${present//$'\n'/ }]"
	(cd "$dir" && sha256sum --check --strict --quiet SHA256SUMS) || die "$dir: checksum mismatch"
	for deb in "$dir"/*.deb; do
		pkg=$(dpkg-deb --field "$deb" Package)
		arch=$(dpkg-deb --field "$deb" Architecture)
		in_list "$pkg" "$PACKAGES" || die "$deb: package $pkg is not one of PACKAGES ($PACKAGES)"
		[ "$arch" = armhf ] || die "$deb: architecture $arch, not armhf"
		# A Bookworm build must never land in trixie, nor the other way round.
		[ "$(version_suite "$(dpkg-deb --field "$deb" Version)")" = "$suite_of_dir" ] ||
			die "$deb: version $(dpkg-deb --field "$deb" Version) is not a $suite_of_dir build"
	done
}

rr() {
	reprepro --basedir "$work" --confdir "$root/conf" --dbdir "$work/db" --outdir "$site" "$@"
}
# includedeb without an export per call; the suites are exported once at the end.
rr_add() { rr --export=silent-never includedeb "$@"; }
IFS=, read -r -a suites <<<"$SUITES"
for suite in "${suites[@]}"; do
	rr export "$suite" >/dev/null || die "suite $suite has no Codename in conf/distributions"
done

# One release at a time: its suite directories, then a snapshot of every
# suite it changed (portable packages change the other suites too).
while read -r tag; do
	touched=()
	for suite in "${suites[@]}"; do
		dir=$incoming/$suite/$tag
		[ -d "$dir" ] || continue
		verify "$dir"
		[[ " ${touched[*]} " == *" $suite "* ]] || touched+=("$suite")
		for deb in "$dir"/*.deb; do
			rr_add "$suite" "$deb"
			pkg=$(dpkg-deb --field "$deb" Package)
			in_list "$pkg" "$PORTABLE_PACKAGES" || continue
			for other in "${suites[@]}"; do
				[ "$other" = "$suite" ] && continue
				rr_add "$other" "$deb"
				[[ " ${touched[*]} " == *" $other "* ]] || touched+=("$other")
			done
		done
	done
	for s in "${touched[@]}"; do
		rr gensnapshot "$s" "$tag"
	done
	echo "added $tag to ${touched[*]}" >&2
done < <(awk '!seen[$3]++ { print $3 }' <<<"$releases")
rr export

# --- Signatures ----------------------------------------------------------------
while IFS= read -r -d '' release; do
	sign "$release" || die "cannot sign $release with $fpr (does the key need GPG_PASSPHRASE?)"
	gpgv --quiet --keyring "$site/gospot.gpg" "${release%/*}/InRelease" 2>/dev/null ||
		die "$release: InRelease does not verify"
	gpgv --quiet --keyring "$site/gospot.gpg" "${release%/*}/Release.gpg" "$release" 2>/dev/null ||
		die "$release: Release.gpg does not verify"
done < <(find "$site/dists" -type f -name Release ! -path '*/binary-*' -print0)

# --- releases.txt --------------------------------------------------------------
commit=${BUILD_COMMIT:-$(git -C "$root" rev-parse HEAD 2>/dev/null || echo local)}
{
	echo "build $commit"
	awk '{ print $2, $3 }' <<<"$releases" | LC_ALL=C sort
} >"$site/releases.txt"

# --- index.html ----------------------------------------------------------------
esc() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g'; }
# packages FILE: "<package> <version> <filename>" per stanza of a Packages file
packages() {
	awk '/^Package: /{p=$2} /^Version: /{v=$2} /^Filename: /{f=$2} /^$/{ if (p) print p, v, f; p=v=f="" }
	     END { if (p) print p, v, f }' "$1"
}
links() { # links FILE: the packages of FILE as download links
	local pkg ver file out=
	while read -r pkg ver file; do
		[ -n "$pkg" ] || continue
		out+="<a href=\"$(esc <<<"$file")\">$(esc <<<"$pkg") $(esc <<<"$ver")</a><br>"
	done < <(packages "$1" | LC_ALL=C sort)
	echo "${out:-—}"
}
url=$(esc <<<"$SITE_URL")
fpr_spaced=$(sed -E 's/(.{4})/\1 /g; s/ $//' <<<"$fpr")
{
	cat <<HTML
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>GoSpot apt repository</title>
<style>
:root { color-scheme: light dark; --fg: #1d2430; --bg: #ffffff; --muted: #5b6576; --line: #d9dee7; --code: #f3f5f8; --link: #0a58ca; }
@media (prefers-color-scheme: dark) { :root { --fg: #e6e9ef; --bg: #14171c; --muted: #9aa3b2; --line: #2e3440; --code: #1e232b; --link: #79a8ff; } }
body { margin: 0; padding: 0 16px 48px; background: var(--bg); color: var(--fg); font: 16px/1.5 system-ui, sans-serif; }
main { max-width: 60rem; margin: 0 auto; }
a { color: var(--link); }
pre, code { font: 14px/1.45 ui-monospace, monospace; background: var(--code); }
pre { padding: 12px; overflow-x: auto; border: 1px solid var(--line); border-radius: 6px; }
.table { overflow-x: auto; }
table { border-collapse: collapse; width: 100%; }
th, td { text-align: left; vertical-align: top; padding: 6px 10px; border-bottom: 1px solid var(--line); }
.muted { color: var(--muted); }
</style>
</head>
<body>
<main>
<h1>GoSpot apt repository</h1>
<p>Signed apt repository of the <a href="https://github.com/$(esc <<<"$SOURCE_REPO")">GoSpot</a> packages
for Raspberry Pi OS, armhf. Built from the releases of
<a href="https://github.com/$(esc <<<"$SOURCE_REPO")/releases">$(esc <<<"$SOURCE_REPO")</a>.</p>
<p>Signing key: <a href="gospot.gpg">gospot.gpg</a> (<a href="gospot.asc">armored</a>),
fingerprint <code>$fpr_spaced</code>.</p>
<h2>Use on a board</h2>
<pre>sudo curl -fsSL $url/gospot.gpg -o /usr/share/keyrings/gospot.gpg
cat &lt;&lt;'SRC' | sudo tee /etc/apt/sources.list.d/gospot.sources
Types: deb
URIs: $url
Suites: bookworm
Components: main
Signed-By: /usr/share/keyrings/gospot.gpg
SRC
sudo apt update
sudo apt install gospot gospot-radio</pre>
<p>On Trixie use <code>Suites: trixie</code>.</p>
HTML
	for suite in "${suites[@]}"; do
		printf '<h2>%s</h2>\n' "$(esc <<<"$suite")"
		printf '<p>Current: %s</p>\n' "$(links "$site/dists/$suite/main/binary-armhf/Packages")"
		printf '<div class="table"><table>\n<tr><th>Snapshot</th><th>Packages</th></tr>\n'
		for snap in $(ls -1 "$site/dists/$suite/snapshots" 2>/dev/null | LC_ALL=C sort -Vr); do
			printf '<tr><td><code>%s/snapshots/%s</code></td><td>%s</td></tr>\n' \
				"$(esc <<<"$suite")" "$(esc <<<"$snap")" \
				"$(links "$site/dists/$suite/snapshots/$snap/main/binary-armhf/Packages")"
		done
		printf '</table></div>\n'
	done
	cat <<HTML
<h2>Rollback</h2>
<p>Each snapshot is the suite as it was after that release, signed with the same key.
Point <code>Suites:</code> at a snapshot (for example <code>bookworm/snapshots/&lt;tag&gt;</code>), then run
<code>sudo apt update</code> and <code>sudo apt install --allow-downgrades gospot=&lt;version&gt; gospot-radio=&lt;version&gt;</code>.
Set <code>Suites:</code> back to the plain suite to follow new releases again.</p>
<p class="muted">Built from $(esc <<<"$commit") at $(date -u '+%Y-%m-%d %H:%M UTC').</p>
</main>
</body>
</html>
HTML
} >"$site/index.html"

echo "repository built in $site, signed by $fpr" >&2
