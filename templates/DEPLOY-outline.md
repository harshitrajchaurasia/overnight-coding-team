# Deploy (outline: fill in for your project; the superboss follows it for EVERY release)

## 1. Environments
| Env | Where | How it is built | URL |
|-----|-------|-----------------|-----|
| dev / sandboxes | factory worktrees | `factory/project/sandbox-up.sh` | localhost:33N0 |
| staging | <host> | <compose project / command> | <url> |
| prod | <host> | `<deploy script>` only | <url> |

## 2. Release checklist (the "deploy train": main reaches prod within ~2 h of a merge, batching merges)
1. `<CI_CMD>` green on main.
2. Migration? Review the SQL by hand; check it is additive or has a plan. Snapshot the prod DB first: `<backup command>`.
3. Staging build + full E2E on staging. Red → fix or revert before anything else.
4. Commit + push (explicit paths, no AI attribution lines if the owner asked for none).
5. `<deploy script>` (builds, health-checks, keeps the previous image for rollback).
6. Full E2E against the public URL. Red → `<deploy script> --rollback`, then investigate.
7. Update the tracker ("Resume here": prod = <commit>).

## 3. Rollback
`<deploy script> --rollback` (previous image) and, if a migration broke data, restore `<backup>`.

## 4. Never
Never start prod by hand outside the script. Never deploy from a worker. Never skip staging E2E because "it is a small change".
