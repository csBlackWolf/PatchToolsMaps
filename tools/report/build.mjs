import {readFileSync,writeFileSync} from "node:fs";
const src=readFileSync("worker.mjs","utf8");
const html=readFileSync("pages/index.html","utf8");
writeFileSync("bundle.txt",src.replace('"__HTML__"',()=>JSON.stringify(html)).replaceAll("export const ","const ").replace("export function parse","function parse"));
