# Sentry triage (burst of notifications, "check Sentry")

Read-only through the Sentry MCP tools. Alert rules change only on the founder's yes.

1. Split first: `search_errors` with fields `project, environment, release, count(), count_unique(issue)`, period `24h`. `sh.mrg.tanda@...` is the live app, `sh.mrg.tanda.dev@...` is a test build. Report order: production and the live server, staging, test builds and emulator.
2. Then group by `issue, message, release, user.id, count()`, with min and max timestamp. The issue title hides the cause (one `prepareAsync` title can cover a closed database and a released object); the message is more specific.
3. Test-build events can arrive twice for one fault. Compare timestamps before treating the count as separate faults, and do not read an empty release as a separate source.
4. Rig or person: emulator device model, a staging test user, and times that match a device-check run mean the rig. State how much of the burst that is.
5. Cause per issue: `get_issue_details` (flow and step name the code path) and `get_issue_breadcrumbs` (what was tapped just before). Start-up steps logged twice can point to two starts at once, but are not proof.
6. `Demo success` and `Demo error` are messages, not crashes; read the error code before calling them a fault.
7. A rig-only event can still be a real app bug. Check whether the code is in the release build; file a card for each real one not on the board, and add the issue id to a card that already covers it.
   No event is not proof that nothing failed: `reportFailure` in `packages/mobile/src/services/observability/sentry.ts` turns an expected network error into a breadcrumb. Read that function before ruling a failed read out because Sentry is quiet, and use the phone log and the server log instead.
   Unknown cause does not mean unknown impact. Before you advise shipping or holding a build over an error nobody can reproduce, read on the release branch what the person sees after it: the read that rejects, the status it sets, whether the screen shows that status or just an empty list or a low total, and what triggers the next try (a retry only on return to the front leaves the screen wrong for the whole visit). Then say three things apart: what is shown wrong, whether stored data is lost, and how often it was seen and where. Mark it as read in code when no phone showed it. A retry at that read protects the screen but is not the cause, so the cause card stays open.
8. Live server: `/health` and `flyctl logs -a tanda-api --no-tail`. An empty log command is not proof of no errors, so confirm it printed lines.
9. Report one table: where, title with short ids, count, release, one-line cause, card. Name what has no card and why.
