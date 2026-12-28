# dotfiles

My configuration files, linked into the home directory with [GNU Stow](https://www.gnu.org/software/stow/).

## Install

It needs Git and GNU Stow (on Fedora: `sudo dnf install git stow`). From your regular user account:

```bash
git clone https://github.com/Gabriel-Moya/dotfiles.git ~/.dotfiles
~/.dotfiles/install.sh
```

Keep the folder: the files in the home directory are links to it. After a `git pull`, run `install.sh` again to link new files.

To link only some packages, pass their names:

```bash
~/.dotfiles/install.sh xcompose
```

A file that already exists in the home directory is moved to `~/.local/state/dotfiles/backup/<date>/` before the link is created.

## Packages

| Package | Files | What it does |
|---|---|---|
| `xcompose` | `~/.XCompose` | Accents, cedilla and English contractions with the same `'` key (see [XCompose](#xcompose)) |

Every folder except `tests` is a package, and its files have the same paths they have in the home directory. To add one, create the folder: `zed/.config/zed/settings.json` becomes `~/.config/zed/settings.json`.

This repository is public, so do not add files with passwords, tokens or keys.

To remove the links of a package:

```bash
stow --dir="$HOME/.dotfiles" --target="$HOME" --delete xcompose
```

## XCompose

These rules apply to every keyboard layout where `'` is a dead key, like the US international ones:

| Keys | Result |
|---|---|
| `'` + vowel | Accent: `é` |
| `'` + `c` | `ç` |
| `'` + any other consonant, digit or closing punctuation | Both characters: `I'm`, `'90s`, `['x']` |

The rules only see the key after the `'`, not the word. For an apostrophe before a vowel or a `c`, as in `o'clock`, type `AltGr` + `'`, or `'` and then space.

IBus reads the file when it starts. To apply a change, run `ibus restart` or log in again, and reopen the apps that do not use IBus.

## Tests

From your regular user account, with GNU Stow installed:

```bash
bash tests/install.sh
```

The tests use fake packages and temporary home directories, so your files are not touched.
