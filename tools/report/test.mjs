import assert from "node:assert/strict";
import {DatabaseSync} from "node:sqlite";
import {readFileSync} from "node:fs";
import worker,{parse,reserve} from "./worker.mjs";
const code="PTM1|F|0.4.0-terrain.41|70938|AuraEditMode";
assert(parse(code));
assert(parse(code.replace("|F|","|E|").replace("AuraEditMode","AtlasPanel:15")));
for(const bad of ["@someone","https://evil.invalid","Places:12\n","Other:15","Core:0","AuraEditMode|extra"]) assert(!parse(code.replace("AuraEditMode",bad)));
const db=new DatabaseSync(":memory:");
db.exec(readFileSync(new URL("./schema.sql",import.meta.url),"utf8"));
const env={ORIGIN:"https://example.invalid",TURNSTILE_SECRET:"test",GITHUB_TOKEN:"test",
 DB:{prepare:sql=>({bind:(...args)=>({run:()=>({meta:db.prepare(sql).run(...args)})})})}};
let posts=0,verified=false;
globalThis.fetch=async(url,init)=>{
 if(url.includes("siteverify"))return Response.json({success:verified,hostname:"example.invalid",action:"ptm_report"});
 assert.equal(url,"https://api.github.com/repos/csBlackWolf/PatchTools/issues");
 assert(!init.body.includes("mockToken"));
 posts++;return new Response(null,{status:201});
};
async function submit(input){
 return (await worker.fetch(new Request("https://worker.invalid/report",{method:"POST",headers:{Origin:env.ORIGIN},body:input+"\nmockToken"}),env)).status;
}
assert.equal(await submit(code),403);
verified=true;
assert.equal(await submit(code+" spam"),400);
assert.equal(await submit(code),201);
assert.equal(await submit(code),429);
for(let i=1;i<=10;i++)assert.equal(await submit(code.replace("AuraEditMode","Core:"+i)),i===10?429:201);
assert.equal(posts,10);
console.log("PASS local only: validation, bot check, duplicate and daily cap");
