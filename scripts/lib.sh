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

# Release tags of the gospot-radio CI builds: deb-<run>-<sha12>.
# shellcheck disable=SC2034 # used by the scripts that source this file
TAG_RE='^deb-([0-9]+)-([0-9a-f]{12})$'
