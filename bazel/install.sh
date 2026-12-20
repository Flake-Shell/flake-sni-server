#!/usr/bin/env bash
# Installs flake-sni-server from a Bazel build. Run it through Bazel:
#
#   bazel run --config=release //:install -- [options]
#   bazel build --config=release //:install && sudo bazel-bin/install [options]
#
# Options:
#   --prefix=DIR      installation prefix (default: /usr/local)
#   --destdir=DIR     stage the files under DIR, as DESTDIR does for make
set -euo pipefail

prefix=/usr/local
destdir=
for arg in "$@"; do
  case "$arg" in
    --prefix=*) prefix="${arg#*=}" ;;
    --destdir=*) destdir="${arg#*=}" ;;
    -h|--help) sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 0 ;;
    *) echo "install: unknown option: $arg" >&2; exit 64 ;;
  esac
done

# `bazel run` starts us inside the runfiles tree; bazel-bin/install does not.
runfiles="${RUNFILES_DIR:-$0.runfiles}"
src="$runfiles/_main"
if [[ ! -x "$src/flake-sni-server" ]]; then
  echo "install: no build found in $src; run this through Bazel (see above)" >&2
  exit 1
fi

# `bazel run` runs us from the runfiles; resolve relative paths against the
# directory Bazel was started in.
resolve() {
  case "$1" in
    /*|'') printf '%s' "$1" ;;
    *) printf '%s/%s' "${BUILD_WORKING_DIRECTORY:-$PWD}" "$1" ;;
  esac
}
destdir="$(resolve "$destdir")"
root="$destdir$prefix"

mkdir -p "$root/bin"
install -m 755 "$src/flake-sni-server" "$root/bin/flake-sni-server"

echo "Installed flake-sni-server to $root"
