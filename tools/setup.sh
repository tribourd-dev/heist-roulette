#!/usr/bin/env bash
# One-command dev setup: installs Godot (version in tools/lib.sh) outside the repo,
# verifies its checksum, records its path in .godot-bin, and imports the project.
# Safe to re-run. Set GODOT=/path/to/godot to use an existing install instead.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

RELEASE_URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"

case "$(uname -s)" in
	MINGW*|MSYS*|CYGWIN*)
		asset="Godot_v${GODOT_VERSION}-stable_win64.exe.zip"
		install_dir="$(cygpath -u "$LOCALAPPDATA")/Godot/${GODOT_VERSION}"
		bin_rel="Godot_v${GODOT_VERSION}-stable_win64_console.exe"
		;;
	Darwin)
		asset="Godot_v${GODOT_VERSION}-stable_macos.universal.zip"
		install_dir="$HOME/Applications/Godot-${GODOT_VERSION}"
		bin_rel="Godot.app/Contents/MacOS/Godot"
		;;
	Linux)
		asset="Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"
		install_dir="$HOME/.local/share/godot/${GODOT_VERSION}"
		bin_rel="Godot_v${GODOT_VERSION}-stable_linux.x86_64"
		;;
	*)
		echo "Unsupported OS: $(uname -s)" >&2; exit 1 ;;
esac

sha512() {
	if command -v sha512sum >/dev/null 2>&1; then sha512sum "$1" | cut -d' ' -f1
	else shasum -a 512 "$1" | cut -d' ' -f1; fi
}

if [[ -n "${GODOT:-}" ]]; then
	if ! is_godot_version "$GODOT"; then
		echo "GODOT=$GODOT is not Godot $GODOT_VERSION (or not executable)." >&2
		echo "Unset GODOT to let this script install Godot $GODOT_VERSION." >&2
		exit 1
	fi
	bin="$GODOT"
	echo "Using GODOT=$bin"
else
	bin="$install_dir/$bin_rel"
	if is_godot_version "$bin"; then
		echo "Godot $GODOT_VERSION already installed at $bin"
	else
		echo "Downloading $asset ..."
		mkdir -p "$install_dir"
		tmp="$(mktemp -d)"
		trap 'rm -rf "$tmp"' EXIT
		curl -fsSL -o "$tmp/$asset" "$RELEASE_URL/$asset"
		curl -fsSL -o "$tmp/SHA512-SUMS.txt" "$RELEASE_URL/SHA512-SUMS.txt"
		# `|| true`: under set -e a missing entry would otherwise exit silently here.
		expected="$( (grep " $asset\$" "$tmp/SHA512-SUMS.txt" || true) | cut -d' ' -f1)"
		if [[ -z "$expected" ]]; then
			echo "$asset is not listed in SHA512-SUMS.txt for Godot $GODOT_VERSION; not installing." >&2
			echo "Check $RELEASE_URL/ (was the release renamed?)" >&2
			exit 1
		fi
		actual="$(sha512 "$tmp/$asset")"
		if [[ "$expected" != "$actual" ]]; then
			echo "Checksum mismatch for $asset; not installing." >&2
			exit 1
		fi
		echo "Checksum OK. Extracting to $install_dir"
		unzip -oq "$tmp/$asset" -d "$install_dir"
		chmod +x "$bin" 2>/dev/null || true
		if ! is_godot_version "$bin"; then
			echo "Installed binary $bin does not report Godot $GODOT_VERSION." >&2
			exit 1
		fi
	fi
fi

printf '%s\n' "$bin" > "$REPO_ROOT/.godot-bin"
echo "Saved Godot path to .godot-bin"

# Steam dev builds run as Valve's shared test app (480, "Spacewar") until we
# have our own App ID (online & voice spec). Gitignored.
printf '480
' > "$REPO_ROOT/steam_appid.txt"

# Git LFS: game assets under assets/ are LFS files (docs/ROADMAP.md §4).
if git lfs version >/dev/null 2>&1; then
	git -C "$REPO_ROOT" lfs install --local >/dev/null
	git -C "$REPO_ROOT" lfs pull
	echo "Git LFS: hooks installed, assets pulled."
else
	echo "WARNING: Git LFS is not installed. Assets under assets/ will be pointer files"
	echo "  and won't import. Install: https://git-lfs.com  then re-run tools/setup.sh"
fi

echo "Importing project ..."
"$bin" --headless --path "$REPO_ROOT" --import >/dev/null 2>&1 || {
	echo "Godot import failed. Run: \"$bin\" --headless --path \"$REPO_ROOT\" --import" >&2
	exit 1
}
echo "Import done."

if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
	echo "gh: installed and authenticated."
else
	echo "WARNING: GitHub CLI (gh) is missing or not logged in. It's needed for issues/PRs."
	echo "  Install: https://cli.github.com   then run: gh auth login"
fi

echo "Setup complete. Run tools/check.sh to verify."
