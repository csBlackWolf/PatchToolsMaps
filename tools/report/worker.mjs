// Public input is one versioned code. No free text, URLs or labels from clients.
const files = new Set("Actions AtlasPanel CombatPins Core DeferredPinInput EntranceIcons Forever Frame Locales MapTrace Nova Opacity Options OverlayData Places Reveal Terrain TerrainGeometry TramRecorder TramTimer Transit TransitComm TransitMapUtils TransitPins Window ZoneFollow Zoom".split(" "));
const faults = new Set(["AuraMawBuffs","AuraEditMode","AuraSecret","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN"]);
export function parse(code) {
  if (typeof code !== "string" || code.length>100 || /[^A-Za-z0-9|.:_-]/.test(code)) return;
  const fields=code.split("|");
  const [schema,client,version,build,fault]=fields;
  if (fields.length!==5 || schema!=="PTM1" || !/^[EF]$/.test(client)
      || version!=="0.4.0-terrain.41" || !/^[1-9]\d{4,5}$/.test(build)) return;
  if (!faults.has(fault) && !(files.has(fault.split(":")[0]) && /^[A-Za-z]+:[1-9]\d{0,5}$/.test(fault))) return;
  const game=client==="F" ? "Forever" : "Classic Era";
  return {
    key:[client,version,fault].join("|"),
    title:"[PTM] "+game+" – "+fault,
    body:["### Addon / Modul","PatchToolsMaps","### WoW-Version",game,
      "### Addon-Version",version,"### Fehlerkennung",fault,"### Build",build,
      "Kontolose Meldung. Die Fehlerkennung wurde formal geprüft. Der Fehler ist noch unbestätigt."].join("\n\n"),
    labels:["status: new","bug"]
  };
}

// A single conditional insert reserves the daily quota before any GitHub write.
export const reserve="INSERT OR IGNORE INTO reports(day, signature) SELECT ?, ? WHERE (SELECT COUNT(*) FROM reports WHERE day=?) < 10";
export default {
  async fetch(req,env) {
    if (!env.ORIGIN || req.headers.get("Origin")!==env.ORIGIN || new URL(req.url).pathname!=="/report") return new Response(null,{status:403});
    const reply=status=>new Response(null,{status,headers:{"Access-Control-Allow-Origin":env.ORIGIN,"Cache-Control":"no-store"}});
    if (req.method!=="POST") return reply(405);
    if (!env.DB || !env.TURNSTILE_SECRET || !env.GITHUB_TOKEN) return reply(503);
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
      if (!check.ok || result.success!==true || result.action!=="ptm_report" || result.hostname!==new URL(env.ORIGIN).hostname) return reply(403);
      const day=Math.floor(Date.now()/86400000);
      const {key,...payload}=issue;
      const slot=await env.DB.prepare(reserve).bind(day,key,day).run();
      if (slot.meta.changes!==1) return reply(429);
      const posted=await fetch("https://api.github.com/repos/csBlackWolf/PatchTools/issues",{
        method:"POST",redirect:"error",headers:{"Authorization":"Bearer "+env.GITHUB_TOKEN,
          "User-Agent":"PatchToolsMaps-reports","Content-Type":"application/json"},body:JSON.stringify(payload)
      });
      return reply(posted.status===201 ? 201 : 502);
    } catch { return reply(503); }
  }
};
