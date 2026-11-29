# NFSU2 VR (Dobutsu fork): notes for Claude

This is Dobutsu's fork of DR-89/nfsu2-vr. The root `CLAUDE.md` belongs to the upstream authors: its build
knowledge is useful, but its local paths (`/root/nfsu2x`, WSL, Eden, Switch) and its commit rules do not apply here.
The rules below win where they differ.

## Goals

1. Logitech G923 (PS/PC version) wired to Quest 3: steering, pedals, buttons, force feedback.
   The driver and the `lg4ff-hid` library live in the Wheel VR project (`~/orca/projects/Wheel VR`,
   `external/lg4ff-hid`). The NFSU1 counterparts live in the NFSU VR project (`~/orca/projects/NFSU VR`, fork
   Dobutsu/nfsu-vr): SDL2 lg4ff patch `patches/sdl2-g923-lg4ff.diff` (base SDL `release-2.32.10`, the same as
   `android/dependencies.json` here), `tools/nfsu-wheel/build.sh`, and the game-side integration
   (PR DR-89/nfsu-vr#2, branch `usb-racing-wheel`). Reuse them.
2. Quest 3 performance: stable 72 FPS in races. Baseline and plan in `FORK.md`.

## Git

- Remotes: `origin` = Dobutsu/nfsu2-vr (our fork, push here), `upstream` = DR-89/nfsu2-vr.
- Commits as `Dobutsu <39274204+Dobutsu@users.noreply.github.com>` (set in the local git config).
- Commit and push after each verified feature. Anything meant for upstream goes on a branch cut from
  `upstream/main` (no fork-only files such as `.claude/`, `FORK.md`, `scripts/quest-*.sh`). Show a PR to the user
  before opening it.
- Never commit game data (`game/`, `default.xbe`, ISO), generated C (`gen/`), or APKs.

## Headset

- The Quest is shared: `scripts/quest-lock.sh acquire "<what>"` before any install or run, `release` after.
- When the headset is not needed (also during builds): `scripts/quest-off.sh`.
- Never install a build on the headset without an explicit request.
- Package id `org.nfsu2.quest`. adb: `~/Library/Android/sdk/platform-tools/adb` (not on PATH).

## Builds

- Heavy builds (NDK, Gradle, regen of the game C) only through
  `~/orca/projects/mac-build-lock.sh run "nfsu2-vr: <what>" -- <command>`.
- Upstream builds on Windows (`tools/build-quest.ps1`). On this Mac: JDK 17 at `/opt/homebrew/opt/openjdk@17`,
  Android SDK at `~/Library/Android/sdk`.
