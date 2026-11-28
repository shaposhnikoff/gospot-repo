#!/usr/bin/env bash
# Select the gospot-radio releases the apt repository publishes and download
# them.
#
#   scripts/fetch-releases.sh --list      print "<suite> <tag>" per selected release and suite
#   scripts/fetch-releases.sh INCOMING    download them into INCOMING/<suite>/<tag>/
#
# A release can carry builds for several suites: each .deb goes to the suite
# its version names (version_suite in lib.sh: 0.7.0-1+ci.42+trixie is a
# trixie build, anything without such a suffix a RELEASE_SUITE build), with
# the lines of SHA256SUMS that list it.
#
# The selection rules are in repo.conf: tag v<major>.<minor>.<patch>, not a
# draft or pre-release, commit on SOURCE_BRANCH, the newest KEEP_RELEASES of
# them by version. Each
# download holds the release's .deb files and its SHA256SUMS. A release whose
# SHA256SUMS is missing or does not list exactly its .deb files is skipped
# with a warning (it may still be uploading; the next run picks it up). The
# checksums themselves are verified by scripts/build-repo.sh.
#
# Needs gh, authenticated by GH_TOKEN or a gh login; the source repository is
# public, so any token that can read public repositories is enough.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib.sh"
load_conf "$here/../repo.conf"

[ $# -eq 1 ] || die "usage: $0 --list | INCOMING"
[[ $KEEP_RELEASES =~ ^[0-9]+$ ]] || die "KEEP_RELEASES must be a number"
command -v gh >/dev/null || die "gh is not installed"

# on_branch TAG: true if the commit of TAG is on SOURCE_BRANCH.
on_branch() {
	local status
	status=$(gh api "repos/$SOURCE_REPO/compare/$SOURCE_BRANCH...$1" --jq .status) ||
		die "cannot compare $1 with $SOURCE_BRANCH in $SOURCE_REPO"
	[ "$status" = behind ] || [ "$status" = identical ]
}

# selected: "<tag> <asset>..." of the releases to publish, newest first.
selected() {
	local tags tag pre assets kept=0 prereleases=0
	tags=$(gh api --paginate "repos/$SOURCE_REPO/releases?per_page=100" \
		--jq '.[] | select(.draft | not) | [.tag_name, (.prerelease | tostring), ([.assets[].name] | join(" "))] | join(" ")') ||
		die "cannot list the releases of $SOURCE_REPO"
	# Newest version first: v0.10.0 before v0.9.0.
	{
		while read -r tag pre assets; do
			[ -n "$tag" ] || continue
			if [ "$pre" = true ]; then
				prereleases=$((prereleases + 1))
			elif [[ $tag =~ $TAG_RE ]]; then
				echo "${tag#v} $tag $assets"
			else
				note "skipping release $tag: not a v<major>.<minor>.<patch> tag"
			fi
		done
		[ "$prereleases" -eq 0 ] || note "skipping $prereleases pre-releases (CI builds deb-<run>-<sha12>)"
	} <<<"$tags" | LC_ALL=C sort -k1,1Vr | while read -r _ tag assets; do
		# Read to the end rather than break, so sort never sees a closed pipe.
		if [ "$KEEP_RELEASES" -ne 0 ] && [ "$kept" -ge "$KEEP_RELEASES" ]; then
			continue
		fi
		if on_branch "$tag"; then
			echo "$tag $assets"
			kept=$((kept + 1))
		else
			note "skipping release $tag: its commit is not on $SOURCE_BRANCH"
		fi
	done
}

# suites_of ASSET...: the suites the .deb assets of one release are for.
suites_of() {
	local a
	for a; do
		case $a in *.deb) deb_name_suite "$a" ;; esac
	done | LC_ALL=C sort -u
}

if [ "$1" = --list ]; then
	selected | while read -r tag assets; do
		# shellcheck disable=SC2086 # asset names have no spaces
		for suite in $(suites_of $assets); do echo "$suite $tag"; done
	done | LC_ALL=C sort
	exit 0
fi

incoming=$1
mkdir -p "$incoming"
tags=$(selected)
[ -n "$tags" ] || die "no usable release in $SOURCE_REPO"
while read -r tag _; do
	dl=$incoming/.download/$tag
	for suite in ${SUITES//,/ }; do
		[ ! -e "$incoming/$suite/$tag" ] || die "$incoming/$suite/$tag already exists"
	done
	rm -rf -- "$dl"
	mkdir -p "$dl"
	gh release download "$tag" --repo "$SOURCE_REPO" --dir "$dl" \
		--pattern '*.deb' --pattern SHA256SUMS ||
		die "cannot download release $tag"
	# Complete means: SHA256SUMS exists and names exactly the .deb files.
	listed=$(awk '{ sub(/^\*/, "", $2); print $2 }' "$dl/SHA256SUMS" 2>/dev/null | LC_ALL=C sort) || listed=
	present=$(cd "$dl" && ls -1 -- *.deb 2>/dev/null | LC_ALL=C sort) || present=
	if [ ! -f "$dl/SHA256SUMS" ] || [ -z "$present" ] || [ "$listed" != "$present" ]; then
		warn "skipping release $tag: SHA256SUMS does not list exactly its .deb files (incomplete upload?)"
		rm -rf -- "$dl"
		continue
	fi
	# Split by suite: the .deb files and their SHA256SUMS lines.
	while read -r deb; do
		suite=$(deb_name_suite "$deb")
		in_list "$suite" "$SUITES" || die "$tag: $deb is for suite $suite, not one of SUITES ($SUITES)"
		mkdir -p "$incoming/$suite/$tag"
		mv -- "$dl/$deb" "$incoming/$suite/$tag/"
		awk -v f="$deb" '{ n = $2; sub(/^\*/, "", n) } n == f' "$dl/SHA256SUMS" >>"$incoming/$suite/$tag/SHA256SUMS"
	done <<<"$present"
	rm -rf -- "$dl"
	for suite in ${SUITES//,/ }; do
		[ -d "$incoming/$suite/$tag" ] || continue
		echo "fetched $tag for $suite: $(cd "$incoming/$suite/$tag" && ls -1 -- *.deb | tr '\n' ' ')" >&2
	done
done <<<"$tags"
rmdir -- "$incoming/.download" 2>/dev/null || true
