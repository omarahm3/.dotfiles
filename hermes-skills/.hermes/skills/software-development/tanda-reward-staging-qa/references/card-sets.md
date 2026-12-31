# Card sets: filing from a rulings file, and gaps found after a merge

## Filing a set from a rulings or code-read file

- Tool: `~/.hermes/state/jan-growth/code_read_cards.py` (check, file, show; state beside it). It imports the rule lines
  and the validator of `jan_cards.py` from `~/.hermes/cache/scratch/jan-cards/`. Scratch is pruned when idle, so copy that
  file beside the script and repoint the import before the next use. Keep a state script's imports out of scratch from
  the start. Filed cards stay readable through `tan-card.py show` and `cards.json` either way.
- A card must not name a card filed after it: the token stays unfilled.
- A Done-when line that greps the repo for a removed name needs "apart from the check itself".
- Quote facts you did not re-read as "from the rulings read".
- Check each defect's deciding line yourself with `git show origin/develop:<file> | sed -n` before filing.
- Add the new ids to `cards.json` so the watcher lists them, and run `jan-growth-state.py` once to prove it.

## Catching a gap after the merge

The fix rides on the dependent card:

1. File-level review thread on its open PR first, because the thread blocks the merge.
2. Card patch: `code_read_cards.py patch <ID>` re-sends the body with the filing sha.
3. Card comment. The implementer's next round answers the thread and resolves it.
4. Read the fix on the new head before trusting the resolve.

Watch such PRs with `~/.hermes/state/jan-growth/pr-watch.sh <KEYS>` (column, head, Juno verdict, open threads). The
jan-growth state script prints `open` for every column and cannot show a card parked in Ship behind a thread.
