# Two Hermes chats, one order

He pastes the same order or the same yes into two chats. Each chat sees only its own copy.

- **Look before you announce and before you write.** Find the other session by content, then read it:
  `sqlite3 -readonly ~/.hermes/state.db "select substr(session_id,1,18), count(*), max(datetime(timestamp,'unixepoch','localtime')) from messages where timestamp > strftime('%s','now','-150 minutes') and content like '%<script or card key>%' group by session_id"`,
  then its `user` and `assistant` rows in time order. Also `ps` for its processes and `ls -lat ~/.hermes/cache/scratch/` for its work folder. A line that announced the work before the look had to be corrected in the same turn.
- **The chat that claimed first owns the change.** The other builds no copy. Split by his own words when he gave any ("the other chat runs the migrations", "the gate fix only").
- **A user message queues behind a running turn.** His stop arrived 50 minutes late, after the write it forbade. "Say stop to hold" gives him no window. For a write on a shared resource, wait for a go in this chat.
- **Never edit one sealed script in parallel.** A change on top of the other chat's change installs only after theirs has landed: the live file equals your base byte for byte and `integrity()` is `[]`, checked again inside the install window. Pattern: `~/.hermes/cache/scratch/localegate/` (`build.py <base>`, `watch-live.sh`, `install.sh`).
- **No tool reaches the other chat without his ask** (`work_tell` from an ordinary chat needs it). The other chat reads the session store too: state the split in plain words in your reply.
- **`tanda-staging.sh verify` writes to the staging database** (a throwaway user, the sam-test entitlement refresh). When he says not to touch the database, `verify` is out too. Say "last write" with the `verify` time, not the migration time.
- **Read the other chat's candidate against what he approved.** Its locale rule ran the i18n test folder alone; the approved rule also held 4 copy tests outside it. Its own reviewer had written that it did not check that. Prove the gap on the real tree (one edited string, one failing test) before you raise it.
