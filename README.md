# Andrew's Emacs Configuration

A hand-rolled, package.el-free Emacs setup: Evil, Vertico/Consult, Company +
Yasnippet, Treemacs, the Tokyo Night theme, a custom startup dashboard, and a
vterm code runner. Third-party packages are pinned to exact commits and fetched
by an installer rather than vendored into the repo.

## Install

```sh
git clone https://github.com/andrew-booshartig/eMacs-Ultra-Instinct-Public.git ~/.config/emacs
cd ~/.config/emacs
./install.sh
```

Then open Emacs. `install.sh` reads [`packages.lock.tsv`](packages.lock.tsv) and
clones every package at its pinned commit into `packages/` (which is gitignored).
Re-run it any time to repair or update your packages.

Requirements: `git`, Emacs 29+. For the vterm terminal you also need `cmake` and
`libtool` so Emacs can build its native module on first use.

## Make it yours

Personal settings live in `personal.el`, which is **gitignored** — it never
leaves your machine, so your private folder paths stay private.

```sh
cp personal.el.example personal.el
$EDITOR personal.el
```

There you can set your dashboard project folders, `org-directory`, and so on.
Without a `personal.el`, the dashboard simply shows the Emacs config folder.

## Updating packages

To bump a package, update its checkout under `packages/`, then regenerate the
lock file and commit it:

```sh
./lock-packages.sh
git add packages.lock.tsv && git commit -m "Bump packages"
```

## Layout

| Path | What |
|---|---|
| `init.el` | Main configuration, loaded in numbered sections |
| `modules/` | Feature modules (dashboard, fonts, notes, python, help menu) |
| `snippets/` | Yasnippet snippets |
| `packages.lock.tsv` | Pinned list of third-party packages (name · url · commit) |
| `install.sh` | Fetches the packages above |
| `lock-packages.sh` | Regenerates `packages.lock.tsv` from `packages/` |
| `personal.el` | Your private overrides (gitignored) |
