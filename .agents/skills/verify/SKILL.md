---
name: verify
description: Check that a change to this setup repo installs and works. Use after changing scripts, skills, or agents; skip for small docs edits.
---

# Verify

1. Run `./scripts/test.sh` (about 45 seconds). It uses a throwaway home folder and never touches the real one.
2. Run `DRY_RUN=1 ./bootstrap.sh` to see what would change on this machine.
3. After an approved `./bootstrap.sh`, run `./scripts/doctor.sh`.

It works when the smoke test passes and doctor ends with `Failures: 0`. Before bootstrap, "out of date" warnings for files you changed are normal.

If `shellcheck` is installed, run `shellcheck -x bootstrap.sh scripts/*.sh` after script changes. CI runs it too.
If something cannot run here, say what was not checked and carry on.
