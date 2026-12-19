import assert from "node:assert/strict";
import {DatabaseSync} from "node:sqlite";
import worker,{parse} from "./worker.mjs";
const code="PTM1|F|0.4.0-terrain.42|70938|AuraEditMode";
assert(parse(code));
assert(parse(code.replace("|F|","|E|").replace("AuraEditMode","AtlasPanel:15")));
for(const bad of ["@someone","https://evil.invalid","Places:12\n","Other:15","Core:0","AuraEditMode|extra"]) assert(!parse(code.replace("AuraEditMode",bad)));
const db=new DatabaseSync(":memory:");
const env={TURNSTILE_SECRET:"test",DB:{prepare:sql=>({run:()=>db.exec(sql),bind:(...args)=>()=>({meta:db.prepare(sql).run(...args)})}),batch:items=>items.map(fn=>fn())}};
let verified=false;
globalThis.fetch=async url=>{
 assert.equal(url,"https://challenges.cloudflare.com/turnstile/v0/siteverify");
 return Response.json({success:verified,hostname:"reports.taskwolf.de",action:"ptm_report"});
};
async function submit(input){
 return (await worker.fetch(new Request("https://reports.taskwolf.de/report",{method:"POST",headers:{Origin:"https://reports.taskwolf.de"},body:input+"\nmockToken"}),env)).status;
}
assert.equal(await submit(code),403);
verified=true;
assert.equal(await submit(code+" spam"),400);
assert.equal(await submit(code),201);
assert.equal(await submit(code),201);
assert.equal(db.prepare("select hits from reports").get().hits,2);
for(let i=1;i<=500;i++)assert.equal(await submit(code.replace("AuraEditMode","Core:"+i)),i===500?429:201);
console.log("PASS private storage, validation, bot check, duplicate and daily cap");
