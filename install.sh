#!/bin/bash

# Links the files of each package into your home directory with GNU Stow. Every
# folder in this repository except tests is a package, and its files have the
# same paths they have in the home directory.
# Usage: ./install.sh [package...]
# Without arguments, every package is linked.

set -euo pipefail
trap 'printf "Error on line %s. Installation stopped.\n" "$LINENO" >&2' ERR

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ "$EUID" -eq 0 ]]; then
  echo "Run without sudo: the files are linked in your own home directory." >&2
  exit 1
fi

if ! command -v stow > /dev/null; then
  echo "GNU Stow was not found. Install it first (on Fedora: sudo dnf install stow)." >&2
  exit 1
fi

all_packages=()
for dir in "$REPO_DIR"/*/; do
  name="$(basename "$dir")"
  if [[ "$name" != tests ]]; then
    all_packages+=("$name")
  fi
done

# The shell completes a folder name with a slash at the end.
packages=("${@%/}")
if [[ ${#packages[@]} -eq 0 ]]; then
  packages=("${all_packages[@]}")
fi

# Check every name first, so a typo stops before anything is linked.
for package in "${packages[@]}"; do
  known=false
  for available in "${all_packages[@]}"; do
    if [[ "$package" == "$available" ]]; then
      known=true
    fi
  done
  if [[ "$known" == false ]]; then
    printf 'Unknown package: %s. Available packages: %s\n' "$package" "${all_packages[*]}" >&2
    exit 1
  fi
done

# Prints the files of a package, as paths from the home directory.
package_files() {
  find "$REPO_DIR/$1" -mindepth 1 ! -type d -printf '%P\0'
}

# Without --no-folding, Stow links a whole folder when it does not exist in the
# home directory yet. Everything an app saves there, even credentials, would
# then be written to this repository.
link_package() {
  local package="$1" file
  stow --no-folding --dir="$REPO_DIR" --target="$HOME" "$package" || return 1

  # Stow skips some names without saying so, like README and .gitignore.
  while IFS= read -r -d '' file; do
    if [[ ! "$HOME/$file" -ef "$REPO_DIR/$package/$file" ]]; then
      printf '%s was not linked.\n' "$HOME/$file" >&2
      return 1
    fi
  done < <(package_files "$package")
}

for package in "${packages[@]}"; do
  printf '==> %s\n' "$package"
  if ! link_package "$package"; then
    printf 'Package %s failed.\n' "$package" >&2
    exit 1
  fi
done

echo "Installation complete."
