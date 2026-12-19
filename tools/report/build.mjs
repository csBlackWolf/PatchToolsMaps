import {readFileSync,writeFileSync} from "node:fs";
const src=readFileSync("worker.mjs","utf8").replaceAll("export const ","const ").replaceAll("export function ","function ");
const protocol=src.slice(0,src.indexOf("const host="));
const html=readFileSync("pages/index.html","utf8").replace("/*PROTOCOL*/",()=>protocol);
writeFileSync("bundle.txt",src.replace('"__HTML__"',()=>JSON.stringify(html)));
