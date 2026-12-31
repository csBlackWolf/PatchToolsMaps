// Shared with the form. Accept only the fixed fields produced by SuiteReport.lua and MapTrace.lua.
const files = new Set("Actions AtlasPanel CombatPins Core DeferredPinInput EntranceIcons Forever Frame Locales MapTrace Nova Opacity Options OverlayData Places Reveal Terrain TerrainGeometry TramRecorder TramTimer Transit TransitComm TransitMapUtils TransitPins Window ZoneFollow Zoom".split(" "));
const faults = new Set(["AuraMawBuffs","AuraEditMode","AuraSecret","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN"]);
export function parse(code) {
  if (typeof code !== "string" || code.length>100 || /[^A-Za-z0-9|.:_-]/.test(code)) return;
  const fields=code.split("|");
  const [schema,client,version,build,fault]=fields;
  if (fields.length!==5 || schema!=="PTM1" || !/^[EF]$/.test(client)
      || !/^0\.4\.0-terrain\.(4[1-9]|[5-9]\d|\d{3,5})$/.test(version) || !/^[1-9]\d{4,5}$/.test(build)) return;
  if (!faults.has(fault) && !(files.has(fault.split(":")[0]) && /^[A-Za-z]+:[1-9]\d{0,5}$/.test(fault))) return;
  return [client,version,Number(build),fault];
}

function validAlias(value) {
  return /^[\p{L}\p{N}][\p{L}\p{N}_ -]{0,31}$/u.test(value);
}
const checks=new Set(("Zoom ZoomRestore ParentFit ZoneFollow PlayerFollow RevealTiles TerrainTiles PortalPosition MarkerSize Atlas AtlasLoot TramView TomTom BlizzardPin WaypointUnavailable PTMClock OwnClock MUReceived MUAccepted MUMalformed MURealm MUFlavor MURoute MUExpired MUFuture MUOffset MUOld MUCountdown MUPosition OwnCountdown PTMCountdown OwnPosition PTMPosition").split(" "));
const routes=new Set("1 2 241 285 292 293 295 301 302 303 11167 11391 11398 11457 11616".split(" "));
export function diagnostics(text) {
  if(text.length>16000 || /[^\x20-\x7e\n]/.test(text)) return;
  const [header,buildLine,settings,...rows]=text.split("\n");
  const h=/^PatchToolsMaps ([\w.-]+) \/ (Era|Forever)$/.exec(header);
  const b=/^Build (\d+) \/ BugGrabber (yes|no)$/.exec(buildLine);
  const r=/^Recording=(true|false) customFrame=(true|false)$/.exec(settings);
  if(!h || !b || !r || rows.length>160) return;
  const prefix=["PTM1",h[2][0],h[1],b[1],""].join("|");
  const issue=parse(prefix+"AuraSecret");
  if(!issue) return;
  issue[3]=null;
  const data={bugGrabber:b[2]==="yes",recording:r[1]==="true",customFrame:r[2]==="true",
    security:{},session:[],detected:[],metrics:{},checks:{},clocks:{},lua:{},routes:{}};
  for(const line of rows) {
    let m; if(line.startsWith('Transfer ')){const a=line.split(' ');if(!data.recording||a.length!==5||!routes.has(a[1])||+a[1]<3||!/^[0-9]{1,4}$/.test(a[2])||+a[2]>1200||!/^[-]?[0-9]{1,4}$/.test(a[3])||Math.abs(+a[3])>2530||!/^[01]$/.test(a[4]))return;const events=data.transfers??=[];if(events.length>=8)return;events.push({route:+a[1],gapDs:+a[2],driftDs:+a[3],worldChanged:+a[4]});continue;} if(line.startsWith('Tram ')){const a=line.split(' '),valid=(i,min,max)=>/^-?[0-9]{1,6}$/.test(a[i])&&+a[i]>=min&&+a[i]<=max,opt=(i,min,max)=>a[i]==='-'||valid(i,min,max),source=i=>['Own','PTM','MapUtils'].includes(a[i]),num=i=>a[i]==='-'?null:+a[i];if(!data.recording||a.length!==13||!valid(1,1,2)||!valid(2,1,2)||!valid(3,400,850)||!opt(4,10,400)||!(a[5]==='-'?a[6]==='-':source(5)&&valid(6,-500,850))||!(a[7]==='-'?a.slice(8,11).every(v=>v==='-'):source(7)&&valid(8,0,1433)&&valid(9,0,300)&&opt(10,0,1))||!valid(11,0,999999)||!opt(12,-717,717))return;const rides=data.tram??=[];if(rides.length>=8)return;rides.push({train:+a[1],destination:+a[2],rideDs:num(3),dwellDs:num(4),prediction:a[5],errorDs:num(6),peer:a[7],offsetDs:num(8),peerAge:num(9),peerAcross:num(10),transfers:num(11),driftDs:num(12)});continue;}
    if(line.startsWith(prefix) && parse(line) && !issue[3]) issue[3]=parse(line)[3];
    else if((m=/^(EditMode\.editModeSystemAnchorDirty|Tracker\.Update|Blizzard\.ShouldShowMawBuffs)=(secure|PatchToolsMaps|other)$/.exec(line))) {
      if(m[1] in data.security) return;
      data.security[m[1]]=m[2];
    } else if((m=/^(BugGrabber session|Detected): (.+)$/.exec(line)) && parse(prefix+m[2])) {
      const list=m[1]==="Detected"?data.detected:data.session;
      if(list.includes(m[2])) return;
      list.push(m[2]);
    } else if(!data.recording) return;
    else if((m=/^HiddenDs (-|\d{1,6})$/.exec(line)) && !data.steps) {
      data.hiddenDs=m[1]==="-"?null:+m[1];
      data.steps=[];
    } else if((m=/^Step (Attach|Show|Hide|Zone|MapChange|Refresh|Layout|Wheel|CombatStart|CombatEnd|Deferred|Blocked|Forbidden|AuraEditMode|AuraMawBuffs|AuraSecret|AuraTracker|AuraLayout|AuraBuffs) (\d{1,6}) ([01]) ([01]) ([SMOU]{6})$/.exec(line)) && data.steps && data.steps.length<20) {
      data.steps.push({event:m[1],ageDs:+m[2],combat:m[3]==="1",shown:m[4]==="1",states:m[5]});
    } else if((m=/^(AuraEditMode|AuraMawBuffs|AuraSecret|AuraCombat|AuraOutsideCombat|AuraMapOpen|AuraMapClosed|Refresh|Terrain|Transport|ADDON_ACTION_BLOCKED|ADDON_ACTION_FORBIDDEN|LuaErrors) n=(\d{1,12})(?: avg=(\d{1,10}\.\d{3}) ms max=(\d{1,10}\.\d{3}) ms)?$/.exec(line))) {
      if(m[1] in data.metrics || +m[3]>+m[4]) return;
      data.metrics[m[1]]={n:+m[2],avgMs:m[3] && +m[3],maxMs:m[4] && +m[4]};
    } else if((m=/^Check ([A-Za-z]+) n=(\d{1,12}) failed=(\d{1,12})$/.exec(line)) && checks.has(m[1])) {
      if(m[1] in data.checks || +m[3]>+m[2]) return;
      data.checks[m[1]]={n:+m[2],failed:+m[3]};
    } else if((m=/^Transport sync=(true|false)$/.exec(line)) && !("sync" in data)) data.sync=m[1]==="true";
    else if((m=/^Clock (\d+) source=(Own|PTM|MapUtils) age=(\d{1,10})s countdown=(true|false) position=(true|false)$/.exec(line)) && routes.has(m[1])) {
      if(m[1] in data.clocks) return;
      data.clocks[m[1]]={source:m[2],ageSeconds:+m[3],countdown:m[4]==="true",position:m[5]==="true"};
    } else if((m=/^Lua ([A-Za-z]+:\d+) x(\d{1,12})$/.exec(line)) && parse(prefix+m[1])) {
      if(m[1] in data.lua) return;
      data.lua[m[1]]=+m[2];
    } else if((m=/^Route (\d+) \(s\) n=([1-9]\d{0,9}) sum=(\d{1,12}\.\d{2}) avg=(\d{1,8}\.\d{2}) min=(\d{1,8}\.\d{2}) max=(\d{1,8}\.\d{2})$/.exec(line)) && routes.has(m[1])) {
      if(m[1] in data.routes || +m[5]>+m[4] || +m[4]>+m[6] || Math.abs(m[3]/m[2]-m[4])>.011) return;
      data.routes[m[1]]={n:+m[2],sum:+m[3],avg:+m[4],min:+m[5],max:+m[6]};
    } else return;
  }
  if(data.recording && !issue[3] && !Object.keys(data.metrics).length && !Object.keys(data.checks).length) return;
  return {issue,data};
}

const release=/^(?:unknown|v?\d{1,3}\.\d{1,3}\.\d{1,3}(?:-(?:local\.diagnostics|alpha|beta|rc|terrain)\.\d{1,5})?)$/;
const flags=new Set("suiteTrace combat collector Vendor Loot LootConfirmations DeleteConfirmation Minimap Quests Tooltips ActionBars Phasing autoSell autoRepair extendedZoom ghostColor cooldownNumbers autoLoot fastLoot simpleDelete autoQuestAccept autoQuestTurnIn modernActionBar tooltipIDs tooltipPrices replaceBags replaceBank autoSortOnOpen pawnUpgrades nativeFallback bankOpen sorting mapUnavailable".split(" "));
const counter=/^(?:Activity\.(?:VendorOpen|Repair|LootSweep|QuestEvent|BagsRefresh|BankRefresh|SortStart|SortComplete|SortInterrupted|MinimapUpdate|PhaseAlert|BarsApply|TooltipItem|RollPrompt|DeletePrompt)|PT\.(?:MoreErrors|Taint|(?:Client|Core|DiagnosticErrors|Diagnostics|SuiteReport|Extensions|ItemRules|Vendor|Tooltips|Loot|LootConfirmations|DeleteConfirmation|Minimap|Phasing|Quests|ActionBars|OptionsWindow|Options|Locales):\d{1,6})|Bags\.(?:Taint|(?:Core|Bank|Model|Options|Pawn|Window):\d{1,6})|(?:PT|Maps|Bags)\.ADDON_ACTION_(?:BLOCKED|FORBIDDEN)\.(?:UseContainerItem|PickupContainerItem|SplitContainerItem|UseAction|CastSpellByID|PickupAction|PlaceAction|AcceptQuest|CompleteQuest|GetQuestReward|SellCursorItem|RepairAllItems|RollOnLoot|ConfirmLootRoll|LootSlot|DeleteCursorItem|SetCVar|Other)\.(?:combat|outside))$/;
export function suite(text){
  if(typeof text!=="string" || text.length>30000 || /[^\x20-\x7e\n]/.test(text)) return;
  const at=text.indexOf("\nPatchToolsMaps ");
  const [header,...lines]=(at<0?text:text.slice(0,at)).split("\n");
  const h=/^PT3\|([FE])\|([^|]+)\|([1-9]\d{4,5})$/.exec(header);
  if(!h || !release.test(h[2])) return;
  const data={schema:"PT3",flags:{},security:{},counts:{}};
  const issue=[h[1],h[2],Number(h[3]),null];
  for(const line of lines){
    const [key,value,...extra]=line.split("=");
    if(extra.length) return;
    if(key.startsWith("Flag ") && flags.has(key.slice(5)) && (value==="0"||value==="1")){
      if(key.slice(5) in data.flags) return;
      data.flags[key.slice(5)]=value==="1";
    }else if(/^Security (ContainerClick|Use|Pickup|UseAction|Loot|Repair|Quest|Tracker|EditMode)$/.test(key) && /^(secure|PT|Maps|Bags|other)$/.test(value)){
      if(key.slice(9) in data.security) return;
      data.security[key.slice(9)]=value;
    }else if(key.startsWith("Count ") && counter.test(key.slice(6)) && /^[1-9]\d{0,7}$/.test(value)){
      if(key.slice(6) in data.counts) return;
      data.counts[key.slice(6)]=Number(value);
      if(!key.startsWith("Count Activity.")) issue[3]??=key.slice(6);
    }else if(line.startsWith("Bags ") && !data.bagsVersion && release.test(line.slice(5))){
      data.bagsVersion=line.slice(5);
    }else return;
  }
  if(!("suiteTrace" in data.flags) || !("combat" in data.flags)) return;
  if(at>=0){
    const m=diagnostics(text.slice(at+1));
    if(!m || m.issue[0]!==issue[0] || m.issue[2]!==issue[2]) return;
    data.maps=m.data;
    data.mapVersion=m.issue[1];
    if(m.issue[3]) issue[3]??="Maps."+m.issue[3];
  }
  return {issue,data};
}
const host="reports.taskwolf.de";
export const schema="CREATE TABLE IF NOT EXISTS reports(day INTEGER,client TEXT,version TEXT,build INTEGER,fault TEXT,hits INTEGER,PRIMARY KEY(day,client,version,build,fault))";
export const insert="INSERT INTO reports SELECT ?,?,?,?,?,1 WHERE (SELECT COUNT(*) FROM reports WHERE day=?)<500 ON CONFLICT(day,client,version,build,fault) DO UPDATE SET hits=min(9999,hits+1)";
const detailsSchema="CREATE TABLE IF NOT EXISTS diagnostics(id INTEGER PRIMARY KEY AUTOINCREMENT,day INTEGER NOT NULL,client TEXT,version TEXT,build INTEGER,fault TEXT,details TEXT NOT NULL)";
const dayIndex="CREATE INDEX IF NOT EXISTS diagnostics_day ON diagnostics(day)";
const space="(SELECT COUNT(*) FROM diagnostics WHERE day=?)<500";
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
      let raw="",bytes=0;
      const decoder=new TextDecoder("utf-8",{fatal:true});
      while(true) {
        const {done,value}=await reader.read();
        if (done) break;
        if ((bytes+=value.length)>33000) { await reader.cancel(); return reply(413); }
        raw+=decoder.decode(value,{stream:true});
      }
      raw+=decoder.decode();
      let alias;
      if(raw.startsWith("Alias ")){
        const end=raw.indexOf("\n");
        alias=raw.slice(6,end);
        if(end<0 || !validAlias(alias)) return reply(400);
        raw=raw.slice(end+1);
      }
      const at=raw.lastIndexOf("\n");
      const code=raw.slice(0,at),token=raw.slice(at+1);
      const full=code.startsWith("PT3|")?suite(code):code.startsWith("PTM2\n") && diagnostics(code.slice(5));
      const issue=full?full.issue:parse(code);
      if (at<1 || !issue || !token || token.length>2048) return reply(400);
      const check=await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify",{
        method:"POST",body:new URLSearchParams({secret:env.TURNSTILE_SECRET,response:token})
      });
      const result=await check.json();
      if (!check.ok || result.success!==true || result.action!=="ptm_report" || result.hostname!==host) return reply(403);
      const day=Math.floor(Date.now()/86400000);
      const db=env.DB;
      await db.prepare(schema).run();
      await db.prepare(detailsSchema).run();
      await db.prepare(dayIndex).run();
      const writes=[
        db.prepare("DELETE FROM reports WHERE day<=?").bind(day-30),
        db.prepare("DELETE FROM diagnostics WHERE day<=?").bind(day-30)
      ];
      // Store one receipt per submission, even for identical fault codes.
      const details=full?full.data:{codeOnly:true};
      if(alias) details.alias=alias;
      if(issue[3]) writes.push(db.prepare(insert.replace(" ON CONFLICT"," AND "+space+" ON CONFLICT")).bind(day,...issue,day,day));
      writes.push(db.prepare("INSERT INTO diagnostics(day,client,version,build,fault,details) SELECT ?,?,?,?,?,? WHERE "+space)
        .bind(day,...issue,JSON.stringify(details),day));
      const slot=(await db.batch(writes)).at(-1);
      if(slot.meta.changes!==1) return reply(429);
      const id=slot.meta.last_row_id;
      if(!Number.isSafeInteger(id) || id<1) return reply(503);
      return Response.json({reportId:(details.schema==="PT3"?"PT-":"PTM-")+String(id).padStart(6,"0")},{status:201,headers:{"Cache-Control":"no-store"}});
    } catch { return reply(503); }
  }
};
const page="__HTML__";
