import worker from "./router.mjs";
import assert from "node:assert/strict";
import {createHmac} from "node:crypto";
const state = new Map(), calls=[];
const env={BACY10_PAIRING_KEY:"paired",ROUTING:{
  async get(k,type){let v=state.get(k);return v && type==="json"?JSON.parse(v):v},
  async put(k,v){state.set(k,v)}
}};
for(let i=1;i<=4;i++){
  const suffix=i===1?"":"_"+i;
  env["LIVEKIT_URL"+suffix]="wss://p"+i+".livekit.cloud";
  env["LIVEKIT_API_KEY"+suffix]="key"+i;
  env["LIVEKIT_API_SECRET"+suffix]="secret"+i;
}
let now=Date.parse("2026-12-15T10:00:00Z");
Date.now=()=>now;
globalThis.setTimeout=fn=>queueMicrotask(fn);
let people=[{kind:"AGENT"}];
globalThis.fetch=async()=>Response.json({participants:people});
const issue=async(code="paired",path="/token")=>worker.fetch(new Request("https://test"+path,
  {method:"POST",headers:{Authorization:"Bearer "+code}}),env,{waitUntil:p=>calls.push(p)});
async function check(i) {
  const res=await issue();
  await Promise.all(calls);
  assert.equal(res.status,201);
  const {server_url,participant_token}=await res.json();
  assert.equal(server_url,"wss://p"+i+".livekit.cloud");
  const [h,p,s]=participant_token.split(".");
  assert.equal(createHmac("sha256","secret"+i).update(h+"."+p).digest("base64url"),s);
  const claims=JSON.parse(Buffer.from(p,"base64url"));
  assert.equal(claims.iss,"key"+i);
  assert.equal(claims.roomConfig.agents[0].agentName,"bacy-10");
  assert.equal(claims.video.room,JSON.parse(state.get("last")).room);
}
assert.equal((await issue("bad")).status,401);
assert.equal(state.size,0);
assert.equal((await issue("paired","/token/backup")).status,503);
await check(2);
now+=950*60000;
await worker.scheduled({},env);
assert.equal(JSON.parse(state.get("usage")).minutes[2],950);
await check(3);
now+=10000;
people=[];
await check(4);
now+=120000;
await check(1);
now=Date.parse("2027-01-01T01:00:00Z");
people=[{kind:"AGENT"}];
await check(1);
now+=120000;
await worker.scheduled({},env);
assert.equal(JSON.parse(state.get("usage")).minutes[1],2);
await check(1);
now+=12000;
await check(2);
console.log("PASS authentication, signatures, reserve, retries, failed dispatch, monthly reset");