#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mode=${1:-android}
case "$mode" in android|ios) ;; *) echo "usage: $0 android|ios" >&2; exit 2;; esac
case "$(uname -s):$(uname -m)" in
  Darwin:arm64) host=aarch64-apple-darwin ;;
  Darwin:x86_64) host=x86_64-apple-darwin ;;
  Linux:x86_64) host=x86_64-unknown-linux-gnu ;;
  Linux:aarch64) host=aarch64-unknown-linux-gnu ;;
  *) echo "Unsupported hardware simulator host" >&2; exit 1 ;;
esac
bin="native/$host/hardware-a"
[ -x "$bin" ] || { echo "Missing executable: $bin (copy the native package from cndt-mpc-core)" >&2; exit 1; }
work=$(mktemp -d "${TMPDIR:-/tmp}/cndt-hardware-a.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
"$bin" "$mode" "$work"
