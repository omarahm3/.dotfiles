# eng-loop stalls

## A repeated 'no Juno SHIP covering <head>' after a head change
- If the head changes after a SHIP (rebase or fixup) while the TAN card sits in Ship or Done, nothing re-dispatches Juno, and the PR stalls indefinitely. TAN-377/#1041 sat 5 h this way.
- eng-loop now moves the card back to In Review automatically, once per head, and logs `REQUEUED TAN-…`. If a card still sits there, run `tan-card.py status TAN-N "In Review" "<note>"` yourself.
- Juno refuses DM review requests ("JUNO DISPATCH GATE … not a card run"). Reviews only start from a card in In Review.
- Never answer a repeated not-merge-ready line with [SILENT] more than once for the same head. Check the card stage and the latest review commit.

## Editing sealed scripts
- `eng-loop.py` and the other files in juno-gate's SEALED list raise `ALERT: … changed outside Hermes since it was sealed` after an edit. Run `python3 ~/.hermes/scripts/juno-gate.py seal` after every deliberate edit. One stale alert on the same tick is normal.

## Behind develop
- Ask Vale (`@implementer`) to rebase, re-run the gate and push. Check it first with `git merge-tree --write-tree origin/develop <head>`.
- An eng-loop update job that ends `refusing: HEAD or tree changed during the gate run` collided with Vale's push. It's harmless.