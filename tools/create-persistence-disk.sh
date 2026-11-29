#!/usr/bin/env bash
set -euo pipefail
SIZE="${1:-4G}"
OUT="${2:-sysvera-persistence.img}"
command -v truncate >/dev/null
command -v mkfs.ext4 >/dev/null
[[ ! -e "$OUT" ]] || { echo "Refusing to overwrite existing file: $OUT" >&2; exit 2; }
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
printf '/ union\n' > "$TMP/persistence.conf"
truncate -s "$SIZE" "$OUT"
mkfs.ext4 -F -q -L persistence -d "$TMP" "$OUT"
echo "Created $OUT ($SIZE), ext4 label=persistence"
echo "Attach it as a second disk in QEMU, then choose Persistent session."
