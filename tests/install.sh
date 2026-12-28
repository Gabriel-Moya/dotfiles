#!/bin/bash
# Checks what install.sh links in the home directory. A copy of install.sh runs
# with fake packages and a temporary home directory, so your files are not
# touched. It needs GNU Stow and a regular user account.
# Usage: bash tests/install.sh

set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

repo="$tmp/repo"
mkdir -p "$repo/shell" "$repo/app/.config/app" "$repo/tests"
cp "$repo_dir/install.sh" "$repo/install.sh"
echo "shell from the repository" > "$repo/shell/.shellrc"
echo "app from the repository" > "$repo/app/.config/app/settings"
touch "$repo/tests/not-a-package"

failures=0
output=""
status=0
home=""

# Each case has its own home directory, $tmp/<case>.
use_home() {
  home="$tmp/$1"
  mkdir -p "$home"
}

# install [install.sh arguments...]: keeps the status and the output.
install() {
  status=0
  output="$(env -u XDG_STATE_HOME HOME="$home" bash "$repo/install.sh" "$@" 2>&1)" || status=$?
}

# check <description> <expected> <actual>
check() {
  if [[ "$2" == "$3" ]]; then
    printf 'ok: %s\n' "$1"
  else
    printf 'FAILED: %s\n--- expected\n%s\n--- actual\n%s\n--- output of install.sh (status %s)\n%s\n' \
      "$1" "$2" "$3" "$status" "$output" >&2
    failures=$((failures + 1))
  fi
}

# Prints every file and link in the home directory, with the target of each link.
home_files() {
  (cd "$home" && find . ! -type d -printf '%P -> %l\n' | sort)
}

all_links=".config/app/settings -> ../../../repo/app/.config/app/settings
.shellrc -> ../repo/shell/.shellrc"

use_home new
install
check "every package is linked in a new home directory" "0
$all_links" "$status
$(home_files)"

install
check "a second run changes nothing" "0
$all_links" "$status
$(home_files)"

echo "secret" > "$home/.config/app/credentials"
check "what an app saves next to a link stays out of the repository" "app/.config/app/settings" \
  "$(cd "$repo" && find app -type f)"

use_home chosen
install shell
check "only the chosen package is linked" "0
.shellrc -> ../repo/shell/.shellrc" "$status
$(home_files)"

use_home completed
install shell/
check "a name completed by the shell is accepted" "0
.shellrc -> ../repo/shell/.shellrc" "$status
$(home_files)"

use_home typo
install shell tests
check "an unknown name stops before anything is linked" \
  "1 Unknown package: tests. Available packages: app shell " "$status $output $(home_files)"

use_home existing
mkdir -p "$home/.config/app"
echo "my shell" > "$home/.shellrc"
echo "my app" > "$home/.config/app/settings"
echo "my other file" > "$home/.config/app/other"
ln -s missing "$home/.broken"
install
backups=("$home"/.local/state/dotfiles/backup/*)
check "existing files are replaced by links" "0 repository repository" \
  "$status $(sed 's/.* //' "$home/.shellrc" "$home/.config/app/settings" | paste -sd ' ')"
check "existing files are moved to one backup, with the same paths" "1
my shell
my app" "${#backups[@]}
$(cat "${backups[0]}/.shellrc" "${backups[0]}/.config/app/settings")"
check "files that no package has stay where they are" "my other file missing" \
  "$(cat "$home/.config/app/other") $(readlink "$home/.broken")"

install
backups=("$home"/.local/state/dotfiles/backup/*)
check "a second run makes no backup" "0 1" "$status ${#backups[@]}"

use_home broken
ln -s missing "$home/.shellrc"
install shell
check "a broken link is moved too" "0 ../repo/shell/.shellrc missing" \
  "$status $(readlink "$home/.shellrc" "$home"/.local/state/dotfiles/backup/*/.shellrc | paste -sd ' ')"

use_home ignored
mkdir "$repo/ignored"
touch "$repo/ignored/.gitignore"
echo "my gitignore" > "$home/.gitignore"
install
check "a file that Stow skips is an error" "1 true" \
  "$status $([[ "$output" == *"$home/.gitignore was not linked."* ]] && echo true)"
check "after an error, the moved file is back" "my gitignore" "$(cat "$home/.gitignore")"
rm -r "$repo/ignored"

use_home without-stow
mkdir "$tmp/bin"
ln -s "$(command -v dirname)" "$tmp/bin/dirname"
status=0
output="$(PATH="$tmp/bin" HOME="$home" "$BASH" "$repo/install.sh" 2>&1)" || status=$?
check "without Stow, it says what to install" \
  "1 GNU Stow was not found. Install it first (on Fedora: sudo dnf install stow)." "$status $output"

use_home root
status=0
output="$(HOME="$home" unshare -r bash "$repo/install.sh" 2>&1)" || status=$?
check "root is refused" "1 Run without sudo: the files are linked in your own home directory." "$status $output"

if [[ "$failures" -gt 0 ]]; then
  exit 1
fi
