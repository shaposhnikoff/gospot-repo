#!/usr/bin/env bash
# Select the gospot-radio releases the apt repository publishes and download
# them.
#
#   scripts/fetch-releases.sh --list      print "<suite> <tag>" per selected release
#   scripts/fetch-releases.sh INCOMING    download them into INCOMING/<suite>/<tag>/
#
# The selection rules are in repo.conf: tag deb-<run>-<sha12>, not a draft or
# prerelease, commit on SOURCE_BRANCH, the newest KEEP_RELEASES of them. Each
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

# selected: "<run> <tag>" of the releases to publish, newest first.
selected() {
	local tags tag kept=0
	tags=$(gh api --paginate "repos/$SOURCE_REPO/releases?per_page=100" \
		--jq '.[] | select((.draft or .prerelease) | not) | .tag_name') ||
		die "cannot list the releases of $SOURCE_REPO"
	while read -r tag; do
		[ -n "$tag" ] || continue
		if [[ $tag =~ $TAG_RE ]]; then
			echo "${BASH_REMATCH[1]} $tag"
		else
			note "skipping release $tag: not a deb-<run>-<sha12> tag"
		fi
	done <<<"$tags" | sort -k1,1nr | while read -r _ tag; do
		# Read to the end rather than break, so sort never sees a closed pipe.
		if [ "$KEEP_RELEASES" -ne 0 ] && [ "$kept" -ge "$KEEP_RELEASES" ]; then
			continue
		fi
		if on_branch "$tag"; then
			echo "$tag"
			kept=$((kept + 1))
		else
			note "skipping release $tag: its commit is not on $SOURCE_BRANCH"
		fi
	done
}

if [ "$1" = --list ]; then
	selected | sed "s/^/$RELEASE_SUITE /" | LC_ALL=C sort
	exit 0
fi

incoming=$1
mkdir -p "$incoming"
tags=$(selected)
[ -n "$tags" ] || die "no usable release in $SOURCE_REPO"
while read -r tag; do
	dir=$incoming/$RELEASE_SUITE/$tag
	[ ! -e "$dir" ] || die "$dir already exists"
	mkdir -p "$dir"
	gh release download "$tag" --repo "$SOURCE_REPO" --dir "$dir" \
		--pattern '*.deb' --pattern SHA256SUMS ||
		die "cannot download release $tag"
	# Complete means: SHA256SUMS exists and names exactly the .deb files.
	listed=$(awk '{ sub(/^\*/, "", $2); print $2 }' "$dir/SHA256SUMS" 2>/dev/null | LC_ALL=C sort) || listed=
	present=$(cd "$dir" && ls -1 -- *.deb 2>/dev/null | LC_ALL=C sort) || present=
	if [ ! -f "$dir/SHA256SUMS" ] || [ -z "$present" ] || [ "$listed" != "$present" ]; then
		warn "skipping release $tag: SHA256SUMS does not list exactly its .deb files (incomplete upload?)"
		rm -rf -- "$dir"
		continue
	fi
	echo "fetched $tag: ${present//$'\n'/ }" >&2
done <<<"$tags"
