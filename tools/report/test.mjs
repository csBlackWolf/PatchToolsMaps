import assert from "node:assert/strict";
import {DatabaseSync} from "node:sqlite";
import worker,{parse} from "./worker.mjs";
const code="PTM1|F|0.4.0-terrain.42|70938|AuraEditMode";
assert(parse(code));
assert(parse(code.replace("|F|","|E|").replace("AuraEditMode","AtlasPanel:15")));
for(const bad of ["@someone","https://evil.invalid","Places:12\n","Other:15","Core:0","AuraEditMode|extra"]) assert(!parse(code.replace("AuraEditMode",bad)));
const db=new DatabaseSync(":memory:");
const env={TURNSTILE_SECRET:"test",DB:{prepare:sql=>({run:()=>db.exec(sql),bind:(...args)=>()=>{const r=db.prepare(sql).run(...args);return {meta:{changes:r.changes,last_row_id:r.lastInsertRowid}}}}),batch:items=>items.map(fn=>fn())}};
let verified=false;
globalThis.fetch=async url=>{
 assert.equal(url,"https://challenges.cloudflare.com/turnstile/v0/siteverify");
 return Response.json({success:verified,hostname:"reports.taskwolf.de",action:"ptm_report"});
};
let receipts=new Set();
async function submit(input){
 const res=await worker.fetch(new Request("https://reports.taskwolf.de/report",{method:"POST",headers:{Origin:"https://reports.taskwolf.de"},body:input+"\nmockToken"}),env);
 if(res.status===201){
  const {reportId}=await res.json();
  assert.match(reportId,/^PTM-\d{6,}$/);
  assert(!receipts.has(reportId));receipts.add(reportId);
  assert.equal(Number(reportId.slice(4)),db.prepare("SELECT MAX(id) AS id FROM diagnostics").get().id);
 }
 return res.status;
}
assert.equal(await submit(code),403);
verified=true;
assert.equal(await submit(code+" spam"),400);
assert.equal(await submit(code),201);
assert.equal(await submit(code),201);
assert.equal(db.prepare("select hits from reports").get().hits,2);
for(let i=1;i<=500;i++)assert.equal(await submit(code.replace("AuraEditMode","Core:"+i)),i>=499?429:201);
console.log("PASS private storage, validation, bot check, duplicate and daily cap");

db.exec("DELETE FROM diagnostics;DELETE FROM reports");
const body=[
 "PatchToolsMaps 0.4.0-terrain.42 / Forever","Build 70938 / BugGrabber yes",
 "Recording=true customFrame=true","Tracker.Update=other",
 "Terrain n=20 avg=0.100 ms max=2.000 ms","Check MUAccepted n=3 failed=1",
 "Transport sync=true","Clock 241 source=MapUtils age=2s countdown=true position=false",
 "Lua Places:164 x1","Route 241 (s) n=2 sum=702.00 avg=351.00 min=350.00 max=352.00"
].join("\n");
const full="PTM2\n"+body;
for(const bad of ["Player Alice","Check Friend n=1 failed=0","Tracker.Update=secure",
 "Lua Private:123 x1",code.replace("|F|","|E|"),"Check MUOld n=1 failed=2"])assert.equal(await submit(full+"\n"+bad),400);
assert.equal(await submit("X".repeat(19000)),413);
assert.equal(await submit(full),201);
assert.equal(await submit(full+"\n"+code),201);
const stored=JSON.parse(db.prepare("SELECT details FROM diagnostics").get().details);
assert.equal(stored.checks.MUAccepted.failed,1);
assert.equal(stored.clocks["241"].source,"MapUtils");
assert.equal(stored.routes["241"].sum,702);
assert.equal(stored.security["Tracker.Update"],"other");
db.exec("DELETE FROM reports");
for(let i=2;i<500;i++)assert.equal(await submit(full+"\n"+code),201);
assert.equal(await submit(full+"\n"+code),429);
assert.equal(db.prepare("SELECT hits FROM reports").get().hits,498);
db.exec("UPDATE diagnostics SET day=1");
assert.equal(await submit(code),201);
assert.equal(db.prepare("SELECT COUNT(*) AS n FROM diagnostics").get().n,1);
assert.deepEqual(JSON.parse(db.prepare("SELECT details FROM diagnostics").get().details),{codeOnly:true});
assert.equal(await submit("Alias Füchschen\n"+full),201);
assert.equal(JSON.parse(db.prepare("SELECT details FROM diagnostics ORDER BY id DESC").get().details).alias,"Füchschen");
for(const bad of ["<script>","x@y","a".repeat(33),"x\nAlias Bob"])assert.equal(await submit("Alias "+bad+"\n"+code),400);
assert.equal(await submit(full.split("\n").slice(0,4).join("\n").replace("Recording=true","Recording=false")),201);
console.log("PASS diagnostics with and without faults, field restrictions, cap and expiry");

import {readFileSync} from "node:fs";
import {runInNewContext} from "node:vm";
import "./build.mjs";
const bundle=readFileSync("bundle.txt","utf8");
const mod=await import("data:text/javascript;base64,"+Buffer.from(bundle).toString("base64"));
const page=await (await mod.default.fetch(new Request("https://reports.taskwolf.de/"),env)).text();
const fields={};
const ui={document:{getElementById:id=>fields[id]={},createElement:()=>({}),head:{append:()=>{}}}};
runInNewContext(page.split("<script>")[1].split("</script>")[0],ui);
fields.alias.value="";
fields.input.value=body;
fields.input.oninput();
assert(fields.send.disabled);
fields.input.value=body+"\n"+code;
fields.input.oninput();
assert.equal(fields.preview.textContent,code);
fields.full.checked=true;
fields.full.onchange();
assert.equal(fields.preview.textContent,fields.input.value);
fields.send.onclick();
assert(!fields.input.value && !fields.preview.textContent);
console.log("PASS built portal, opt-in and preview clearing");

ui.fetch=async()=>Response.json({reportId:"PTM-000123"},{status:201});
await ui.submit("dummy");
assert.equal(fields.number.textContent,"PTM-000123");
assert.equal(fields.receipt.hidden,false);
console.log("PASS receipt and optional alias");
