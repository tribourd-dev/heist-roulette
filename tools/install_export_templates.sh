#!/usr/bin/env bash
# Installs the official Godot export templates (Windows + Linux x86_64 only) for
# tools/export.sh. Checksum-verified; safe to re-run. Usage:
#   tools/install_export_templates.sh [path/to/Godot_v<ver>-stable_export_templates.tpz]
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
VERSION="4.7.2"
URL="https://github.com/godotengine/godot/releases/download/${VERSION}-stable"
TPZ="Godot_v${VERSION}-stable_export_templates.tpz"
case "$(uname -s)" in
	MINGW*|MSYS*|CYGWIN*) dest="$(cygpath -u "$APPDATA")/Godot/export_templates/${VERSION}.stable" ;;
	Darwin) dest="$HOME/Library/Application Support/Godot/export_templates/${VERSION}.stable" ;;
	*) dest="$HOME/.local/share/godot/export_templates/${VERSION}.stable" ;;
esac
WANT="windows_release_x86_64.exe windows_debug_x86_64.exe linux_release.x86_64 linux_debug.x86_64 version.txt"
have_all=1
for f in $WANT; do [ -f "$dest/$f" ] || have_all=0; done
if [ $have_all = 1 ]; then
	echo "export templates already installed in $dest"; exit 0
fi
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
src="${1:-}"
if [ -z "$src" ]; then
	echo "downloading $TPZ (about 1.2 GB)..."
	curl -fsSL -o "$tmp/$TPZ" "$URL/$TPZ"
	src="$tmp/$TPZ"
fi
curl -fsSL -o "$tmp/SHA512-SUMS.txt" "$URL/SHA512-SUMS.txt"
want="$(grep " $TPZ\$" "$tmp/SHA512-SUMS.txt" | cut -d' ' -f1)"
got="$(sha512sum "$src" | cut -d' ' -f1)"
if [ "$want" != "$got" ]; then
	echo "checksum mismatch for $src" >&2; exit 1
fi
mkdir -p "$dest"
for f in $WANT; do
	unzip -o -j -q "$src" "templates/$f" -d "$dest"
done
chmod +x "$dest"/linux_* 2>/dev/null || true
echo "installed export templates in $dest"
