# Disk: manual cleanup and what eats space

The automatic part is `~/.hermes/scripts/disk-guard.sh` (see SKILL.md, Disk).

## Safe to clear by hand when a DB job needs room

- `uv cache clean`, `~/.npm/_cacache`, `/tmp/metro-cache`, `/tmp/node-compile-cache`
- `~/.npm/_npx/<hash>` dirs no running process uses (`ps -eo args | grep -oE '_npx/[0-9a-f]+'`)
- Docker images no container or script references

Never touch Docker volumes, even when `docker volume ls -f dangling=true` lists them: `supabase_db_tanda` and
`supabase_storage_tanda` are the stopped DEV database the DB job fingerprints.

## Anything else needs his OK

Projects, spikes, worktrees and `/tmp/claude-*` scratchpads need an exact list with sizes and his OK.

1. Check each item for use (`/proc/*/{cwd,fd,maps}`, process args) and name the deletions that are permanent.
2. After his OK delete exactly the approved paths. A cleaner command acts on the tool's own configured cache, which can be
   another folder, so print it first and override it (`GOMODCACHE=<approved> go clean -modcache`).
3. Re-check `df` at every status; headroom drifts back toward 0 within hours.

## Finding what eats space

- Dips of several GB that recover by themselves are the isolated DB job's private checkout: match
  `~/.hermes/logs/disk-free.csv` with the job times before hunting a leak.
- No cleaner covers `~/.maestro/tests`.
- Each fresh-clone CI run takes about 4.5 GB (per-run `BUN_INSTALL_CACHE_DIR`; point it at the shared bun cache), each new
  Vale worktree's own install about 3.5 GB. Raising Aimpoint `max_parallel` multiplies the latter, so keep it near the
  Vale target (3).
