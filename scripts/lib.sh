# shellcheck shell=bash
# Helpers shared by the repository scripts; sourced, not executed.

# Messages go to stderr; in GitHub Actions they become annotations.
note() {
	if [ "${GITHUB_ACTIONS:-}" = true ]; then echo "::notice::$*" >&2; else echo "note: $*" >&2; fi
}
warn() {
	if [ "${GITHUB_ACTIONS:-}" = true ]; then echo "::warning::$*" >&2; else echo "warning: $*" >&2; fi
}
die() {
	if [ "${GITHUB_ACTIONS:-}" = true ]; then echo "::error::$*" >&2; else echo "error: $*" >&2; fi
	exit 1
}

# load_conf FILE: read KEY=value lines into shell variables. A variable that
# is already set in the environment wins, so a local run can override a
# setting (KEEP_RELEASES=3 scripts/fetch-releases.sh ...).
load_conf() {
	local line key
	while IFS= read -r line || [ -n "$line" ]; do
		case $line in '' | '#'*) continue ;; esac
		key=${line%%=*}
		[[ $key =~ ^[A-Z][A-Z0-9_]*$ && $line == *=* ]] || die "$1: bad line: $line"
		[ -n "${!key+x}" ] || printf -v "$key" '%s' "${line#*=}"
	done <"$1"
}

# in_list WORD LIST: true if WORD is an element of the comma-separated LIST.
in_list() {
	case ",$2," in *",$1,"*) return 0 ;; *) return 1 ;; esac
}

# Tags of the gospot-radio version releases: v<major>.<minor>.<patch>. Its CI
# pre-releases deb-<run>-<sha12> are never published.
# shellcheck disable=SC2034 # used by the scripts that source this file
TAG_RE='^v([0-9]+)\.([0-9]+)\.([0-9]+)$'

# version_suite VERSION: the suite a package version is built for. The
# gospot-radio CI builds for every suite but RELEASE_SUITE carry the suite as
# the last part of their version (0.7.0-1+ci.42+trixie); any other version
# is a RELEASE_SUITE build. Needs SUITES and RELEASE_SUITE (repo.conf).
version_suite() {
	local s list
	IFS=, read -r -a list <<<"$SUITES"
	for s in "${list[@]}"; do
		if [ "$s" != "$RELEASE_SUITE" ] && [[ $1 == *"+$s" ]]; then
			echo "$s"
			return
		fi
	done
	echo "$RELEASE_SUITE"
}

# deb_name_suite FILE: version_suite of the version in a
# <package>_<version>_<arch>.deb file name.
deb_name_suite() {
	local v=${1##*/}
	v=${v#*_}
	version_suite "${v%_*}"
}
