#!/usr/bin/env bash
# Staging re-check of a merged server parser change with clients that predate it (store builds on master):
#   old-client-voice-probe.sh <cases.ts exporting CASES {say,language,account,want,region?}>
# Body = what origin/master's packages/mobile/src/hooks/voiceProcessClient.ts sends (re-read it first):
# text, language, categories, defaultCurrency, today; no accepts, no region. Region cases are skipped
# because old clients never send one. Uses sam-test via admin magic link; key from the staging API's pm2 env.
set -euo pipefail
CASES=$(realpath "$1")
ID=$(pm2 jlist | python3 -c 'import json,sys;print([p["pm_id"] for p in json.load(sys.stdin) if p["name"]=="tanda-api-staging"][0])')
SRK=$(pm2 env "$ID" | grep -oP '^SUPABASE_SERVICE_ROLE_KEY: \K\S+')
th=$(curl -s -X POST http://127.0.0.1:56421/auth/v1/admin/generate_link -H "apikey: $SRK" -H "Authorization: Bearer $SRK" \
  -H 'Content-Type: application/json' -d '{"type":"magiclink","email":"sam-test@staging.tanda.test"}' \
  | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d.get("hashed_token") or d.get("properties",{}).get("hashed_token",""))')
export TOK=$(curl -s -X POST http://127.0.0.1:56421/auth/v1/verify -H "apikey: $SRK" -H 'Content-Type: application/json' \
  -d "{\"type\":\"magiclink\",\"token_hash\":\"$th\"}" | python3 -c 'import json,sys;print(json.load(sys.stdin).get("access_token",""))')
[ -n "$TOK" ] || { echo "no staging token"; exit 2; }
export CASES
cd ~/projects/tanda-develop/packages/server
bun -e '
const { CASES } = await import(process.env.CASES);
const cases = CASES.filter((c: any) => !c.region);
let bad = 0;
for (const c of cases) {
  const body = { text: c.say, language: c.language, categories: [], defaultCurrency: c.account, today: new Date().toISOString().slice(0, 10) };
  let got = "none";
  for (let a = 0; a < 6; a++) {
    try {
      const r = await fetch("http://127.0.0.1:3101/api/voice/process", { method: "POST",
        headers: { "Content-Type": "application/json", Authorization: `Bearer ${process.env.TOK}` }, body: JSON.stringify(body) });
      const j: any = await r.json().catch(() => ({}));
      if (r.status === 503 || r.status === 429) { got = `busy ${r.status}`; await Bun.sleep(5000 * (a + 1)); continue; }
      got = Array.isArray(j.data) ? (j.data[0]?.currency ?? "none") : `none(${r.status} ${JSON.stringify(j).slice(0, 80)})`;
      break;
    } catch (e) { got = `ERR ${String(e).slice(0, 40)}`; await Bun.sleep(5000 * (a + 1)); }
  }
  await Bun.sleep(2500);
  const ok = got === c.want; if (!ok) bad++;
  console.log(`${ok ? "PASS" : "FAIL"} [${c.language}] ${c.say} | account ${c.account} | want ${c.want} | got ${got}`);
}
console.log(bad ? `${bad}/${cases.length} FAILING` : `ALL PASS ${cases.length}/${cases.length}`);
'
