# Two Hermes chats, one order

He pastes the same order or the same yes into two chats. Each chat sees only its own copy.

- **Look before you announce and before you write.** Find the other session by content, then read it:
  `sqlite3 -readonly ~/.hermes/state.db "select substr(session_id,1,18), count(*), max(datetime(timestamp,'unixepoch','localtime')) from messages where timestamp > strftime('%s','now','-150 minutes') and content like '%<script or card key>%' group by session_id"`,
  then its `user` and `assistant` rows in time order. Also `ps` for its processes and `ls -lat ~/.hermes/cache/scratch/` for its work folder. A line that announced the work before the look had to be corrected in the same turn.
- **Look in the request folder before you file a card or investigate a failed check.** `hermes-replies/inbox/*.status` in the research folder shows `running since ...` for orders another session is working on now, and `hermes-replies/outbox/<name>.md` holds the order text. The same result file reaches several chats at once, so the card is often being filed already: hand over your evidence as a file beside the results instead of filing a second card.
- **The chat that claimed first owns the change.** The other builds no copy. Split by his own words when he gave any ("the other chat runs the migrations", "the gate fix only").
- **A user message queues behind a running turn.** His stop arrived 50 minutes late, after the write it forbade. "Say stop to hold" gives him no window. For a write on a shared resource, wait for a go in this chat.
- **Never edit one sealed script in parallel.** A change on top of the other chat's change installs only after theirs has landed: the live file equals your base byte for byte and `integrity()` is `[]`, checked again inside the install window. Pattern: `~/.hermes/cache/scratch/localegate/` (`build.py <base>`, `watch-live.sh`, `install.sh`).
- **No tool reaches the other chat without his ask** (`work_tell` from an ordinary chat needs it). The other chat reads the session store too: state the split in plain words in your reply.
- **`tanda-staging.sh verify` writes to the staging database** (a throwaway user, the sam-test entitlement refresh). When he says not to touch the database, `verify` is out too. Say "last write" with the `verify` time, not the migration time.
- **Read the other chat's candidate against what he approved.** Its locale rule ran the i18n test folder alone; the approved rule also held 4 copy tests outside it. Its own reviewer had written that it did not check that. Prove the gap on the real tree (one edited string, one failing test) before you raise it.
- **A merge that will not move can be the other chat's hold.** Read the open thread (`squad-pr-resolve.py <pr> list`) before treating it as a fault. When it waits for his ruling, put the question to him in your next reply with both options, what each costs him and your pick; never resolve it on your own.

## Hermes handing something to his Claude Code session

Only when he asks ("tell the other Claude session", "hand it over").

1. Find the owner by content, not by title: search `~/.claude/projects/-home-mrg-projects-tanda/*.jsonl` for the topic, then match the session id in `herdr agent list` to get its pane.
2. Write the full text to a file in `hermes-replies/inbox/` of the research folder: exact wording, file and line, what he approved, what he did not, what is still open. The chat message stays short, because that session may compact at any time and the file survives.
3. Read the pane first. Send only when it is `idle` or `done` and its input line is empty, so you never submit his half-typed text: `herdr agent prompt <pane> "<one paragraph, the file path, 'answer in one line that you have it', what not to do today>"`.
4. `agent_prompt_stalled` can mean typed but not submitted. Read the pane: if your text sits in the input line, `herdr pane send-keys <pane> enter`. Never send the prompt again, or it arrives twice.
5. Wait, read its answer, and only then tell him it is handed over.
6. When he rules on an open point, edit that section of the file to DECIDED before you message the session, so the file never contradicts the message.

## Claude Code sending messages to Hermes

Claude Code on this server reaches Hermes with `hermes -z`. A caller that wraps it in a time limit shorter than the work ends the client, Hermes stops the turn (`client_gone ... action=interrupt` in `logs/agent.log`), and a pipe such as `| cut` reports exit code 0 with no text.

- Long requests go through `~/.hermes/scripts/ask-hermes.sh <name> <message file>`: it returns at once, allows 40 minutes and leaves `<name>.md` plus `<name>.status` (running, ok, FAILED) in `hermes-replies/inbox/` of the research folder.
- To diagnose an empty reply: read `end_reason` and the last messages of the `source = 'oneshot'` sessions in `state.db`, then the caller's own command in `~/.claude/projects/*/*.jsonl`.
- An interrupted request is partly done. List what was finished before it is sent again.
- Prove the channel with one short reply and one longer than the old limit before saying that it works.
