# Settling a tester bug on the founder's emulator

Use when a tester finding cannot be reproduced and the founder wants it settled on a device. Give him numbered steps; he runs them and pastes output.

## Read stored state, not just the screen
The app DB lives in the app sandbox (dev client package `sh.mrg.tanda.dev`). Copy db + WAL + SHM or recent writes are missing:

```bash
snap() {
  for f in tanda.db tanda.db-wal tanda.db-shm; do
    adb exec-out run-as sh.mrg.tanda.dev cat files/SQLite/$f > /tmp/$f 2>/dev/null
  done
  sqlite3 -column -header /tmp/tanda.db "
    select month, income, currency, deleted_at is not null as deleted from budgets order by month;
    select key, value from user_settings where key in ('currency','dailyLimit','dailyLimitCurrency','dailyLimitMode');"
}
```

- `user_settings` is key/value (`key`, `value`), not columns. Run `select * from <table>` once before guessing a schema.
- Snap before and after every step; the pair separates "stored value changed" (data bug) from "display converts" (expected).

## Steps shape
1. Baseline snap.
2. Clean case (confirms the happy path).
3. Suspected trigger case (recreate the state the failing run had, e.g. what an earlier flow left behind).
4. Result table: outcome -> meaning -> next action (close card / paste snaps for a fix card).

## Currency heuristics
- Budgets are stored in their own currency; switching display currency must never change the row.
- A wrong amount off by exactly one exchange rate (value / original ~= rate) usually means the amount was ENTERED while the app was in the other currency, not a conversion bug. Test it: switch to that currency, set the amount, switch back; if the row reads `<amount> <other currency>` and the display matches, it is correct behaviour.

Close the card with the evidence table in the status note.
