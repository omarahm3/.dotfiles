# Maestro suite design: what belongs on a device, and making it fast

Use when the founder says the flows are too slow, asks "do we need all of them", or asks what other apps do.

## Triage every flow into keep vs move
Read each flow's first comment line (`git show origin/develop:<flow> | grep -m1 '^# '`) plus its line count, then sort:
- KEEP on a device (target 10-12): cold start / session restore, sign-in and sign-out, OS permission dialogs (mic, notifications), voice capture, Android Back / swipe / tap-outside on sheets, keyboard and the manual form, paywall + test purchase (native SDK), email/deep links into the app, ONE shared-expense round trip across two accounts through sync, ONE currency round trip, notifications, one RTL pass, one large-font pass.
- MOVE below the UI: anything asserting math, formatting, card text, split/budget logic, sync rules or store state. Sentence flows are the worst offenders: each run calls the server AI parser, so they are slow AND nondeterministic. Test the parser at the API with fixed sentences, and the cards with fixed parser output, as bun tests on real SQLite (the same style Vale already writes).
- Delete a flow only after its checks exist as tests; say so in the plan so nobody reads it as lost coverage.

## Choosing the device set (the rule big teams use)
A flow earns a device slot only if it can break revenue, sign-in or the core loop AND it crosses a boundary lower tests cannot reach (the OS, a native module, the network, the store, a second account). One flow per risk, happy path only, under 2 min; a flaky or slower flow gets fixed or deleted, and a new flow must replace an old one. Rank the list by business risk (what loses users or money if it breaks). For a voice-first app voice belongs in the set: a dev/staging-only test hook makes the recorder return a bundled WAV, everything after it (upload, transcription, parse) stays real, and the flow asserts the amount and that the card appears, never the exact transcript; a canned transcript skips the part that breaks, emulator mic injection is flaky. Keep ONE typed sentence through the real server parser as the parser smoke; every other sentence check moves below the UI.

A "merged" journey is NOT the old flows concatenated: it is one happy path of about 80-150 lines; the old flows' other assertions go to the porting cards. Concatenation keeps every step, so the new flow is as slow and fragile as the ones it replaced. Check the tester's merges by line count, and count a journey's sub-flows in its size: moving steps into new `runFlow` files makes the top file short while every old step still runs, so the time is unchanged. Judge a trim by `git diff --stat origin/develop...<pr head>` (net lines removed across the journey and its sub-flows) and its `run-suite.sh` time, and state the target as fewer STEPS: e.g. store = sign in, open paywall, one purchase, Pro visible; reset-link = one reset mail, open the link, reset screen.

## Porting cards (moving checks below the UI)
Batch by area (sentences/parser, Month/budget/bills, People/spaces, Today/Search/You), priority below the reset and test-hook cards. Each PR must carry a table: flow -> test names -> what stays on device (OS dialogs, native sheets), proof-red on one assertion per flow, no flow edits. The tester deletes a batch's flows only after its porting card merges. When the last porting card merges, count the flows on develop (`git ls-tree --name-only origin/develop packages/mobile/.maestro/flows/ | grep -c yaml`): the tester adds new happy-path flows first and deletes nothing until told, so report the gap (count vs 12) and the deletion step as unblocked.

## Speed levers, in order (do not start with timeouts)
1. Isolation: restore the local Supabase DB from a template database before each flow and load an emulator snapshot of the signed-in app. A shared mutable fixture turns one broken flow into a cascade (dozens of red flows), which costs more than any wait.
2. Fewer flows (the triage above): the largest cut, no engineering.
3. Deep-link / test-hook setup into the screen under test instead of tapping there; most taps are navigation.
4. Shard across 2-3 emulators, only after isolation, each shard with its own DB.
5. Trim timeouts last. A `notVisible` / absent check returns at once when the element is already absent, so it is rarely the cost; optional "wait until visible" recovery steps in the shared start flow burn their full timeout every time the element never appears. Time one flow step by step before changing any timeout.

Target to quote: about 12 flows under 90 s each, 2 shards, under 10 min wall time, a red flow fails alone, run on every merge; the long tail as ~150 bun tests under 2 min.

## Framework question
Recommend shrinking Maestro, not switching to Detox: Detox means a second native build setup on Expo and a rewrite of every flow, and it inherits the same shared-state and UI-navigation problems. Industry framing when asked: the test pyramid (Google Testing Blog, "Just Say No to More End-to-End Tests", ~70/20/10 unit/integration/E2E) and Spotify's testing honeycomb (mostly integration, very few E2E). Do not invent specific company numbers beyond these.

## Process
Get the advisor's critique with the measured facts (flow count, command and timeout counts via `git grep -hoE 'timeout: [0-9]+' ... | sort | uniq -c`, the cascade numbers), then present one ranked plan with the cost (how many flows get deleted after porting) and ask one go. On go: a Vale card for the per-flow reset (proved on the flow that mutates fixtures), the tester times one flow and shrinks the suite, porting cards in batches.
