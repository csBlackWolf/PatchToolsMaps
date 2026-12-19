// Public input is one versioned code. No free text, URLs or labels from clients.
const files = new Set("Actions AtlasPanel CombatPins Core DeferredPinInput EntranceIcons Forever Frame Locales MapTrace Nova Opacity Options OverlayData Places Reveal Terrain TerrainGeometry TramRecorder TramTimer Transit TransitComm TransitMapUtils TransitPins Window ZoneFollow Zoom".split(" "));
const faults = new Set(["AuraMawBuffs","AuraEditMode","AuraSecret","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN"]);
export function parse(code) {
  if (typeof code !== "string" || code.length>100 || /[^A-Za-z0-9|.:_-]/.test(code)) return;
  const fields=code.split("|");
  const [schema,client,version,build,fault]=fields;
  if (fields.length!==5 || schema!=="PTM1" || !/^[EF]$/.test(client)
      || !/^0\.4\.0-terrain\.(41|42)$/.test(version) || !/^[1-9]\d{4,5}$/.test(build)) return;
  if (!faults.has(fault) && !(files.has(fault.split(":")[0]) && /^[A-Za-z]+:[1-9]\d{0,5}$/.test(fault))) return;
  return [client,version,Number(build),fault];
}

const host="reports.taskwolf.de";
export const schema="CREATE TABLE IF NOT EXISTS reports(day INTEGER,client TEXT,version TEXT,build INTEGER,fault TEXT,hits INTEGER,PRIMARY KEY(day,client,version,build,fault))";
export const insert="INSERT INTO reports SELECT ?,?,?,?,?,1 WHERE (SELECT COUNT(*) FROM reports WHERE day=?)<500 ON CONFLICT(day,client,version,build,fault) DO UPDATE SET hits=min(9999,hits+1)";
export default {
  async fetch(req,env) {
    const url=new URL(req.url);
    const reply=status=>new Response(null,{status,headers:{"Cache-Control":"no-store"}});
    if(url.origin!=="https://"+host) return reply(404);
    if(req.method==="GET" && url.pathname==="/") return new Response(page,{headers:{
      "Content-Type":"text/html; charset=UTF-8","Cache-Control":"no-store","Referrer-Policy":"strict-origin",
      "Content-Security-Policy":"default-src 'none'; script-src 'unsafe-inline' https://challenges.cloudflare.com; style-src 'unsafe-inline'; frame-src https://challenges.cloudflare.com; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"
    }});
    if(url.pathname!=="/report") return reply(404);
    if(req.method!=="POST")return reply(405);
    if(req.headers.get("Origin")!==url.origin)return reply(403);
    if(!env.DB||!env.TURNSTILE_SECRET)return reply(503);
    if (!/^text\/plain\b/i.test(req.headers.get("Content-Type")||"") || !req.body) return reply(400);
    try {
      const reader=req.body.getReader();
      let raw="";
      const decoder=new TextDecoder();
      while(true) {
        const {done,value}=await reader.read();
        if (done) break;
        if (value.length+raw.length>2200) { await reader.cancel(); return reply(413); }
        raw+=decoder.decode(value);
      }
      const [code,token,...extra]=raw.split("\n");
      const issue=parse(code);
      if (!issue || extra.length || !token || token.length>2048) return reply(400);
      const check=await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify",{
        method:"POST",body:new URLSearchParams({secret:env.TURNSTILE_SECRET,response:token})
      });
      const result=await check.json();
      if (!check.ok || result.success!==true || result.action!=="ptm_report" || result.hostname!==host) return reply(403);
      const day=Math.floor(Date.now()/86400000);
      const db=env.DB;
      await db.prepare(schema).run();
      const [,slot]=await db.batch([
        db.prepare("DELETE FROM reports WHERE day<=?").bind(day-30),
        db.prepare(insert).bind(day,...issue,day)
      ]);
      return reply(slot.meta.changes===1?201:429);
    } catch { return reply(503); }
  }
};
const page="__HTML__";
