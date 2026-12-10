## Summary

<!-- What does this change and why? Link the issue it fixes, e.g. "Fixes #12". -->

## Test plan

- [ ] CI passes (tests, ID check, docs, `bitbake -p`)
- [ ] Built `kiosk-image` for the affected machine, if recipes or layers changed
- [ ] Tested on the board, if boot, display, sound or networking changed
- [ ] Docs updated (README, `docs/`) when behaviour, settings or scripts changed
- [ ] No board or owner IDs, home paths or dates (`scripts/check-no-ids.sh --all`)
