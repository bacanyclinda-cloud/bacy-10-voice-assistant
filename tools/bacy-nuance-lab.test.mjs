import test from "node:test";
import assert from "node:assert/strict";
import { callNuance, hasCapacity, MAX_SECONDS } from "./bacy-nuance-lab.mjs";

test("usage request sends credentials only to official fixed endpoint", async () => {
  const result = await callNuance("/usage","nk_test",undefined,async (url, options)=>{
    assert.equal(url,"https://api.nuancelabs.ai/usage");
    assert.equal(options.method,"GET");
    assert.equal(options.headers.Authorization,"Bearer nk_test");
    assert.equal(options.redirect,"error");
    return Response.json({available_credits:5});
  });
  assert.equal(result.available_credits,5);
});
test("no credit, active session, or malformed usage blocks a token",()=>{
  assert.equal(hasCapacity({available_credits:1,active_sessions:0,limits:{concurrent_sessions:1}}),true);
  for(const u of [{},{available_credits:0,active_sessions:0,limits:{concurrent_sessions:1}},{available_credits:1,active_sessions:1,limits:{concurrent_sessions:2}}]) assert.equal(hasCapacity(u),false);
  assert.equal(MAX_SECONDS,60);
});
test("provider failure does not leak response bodies",async()=>{
  await assert.rejects(callNuance("/usage","nk_test",undefined,async()=>new Response("private details",{status:401})),{message:"Nuance HTTP 401"});
});
test("unknown route or missing key never reaches network",async()=>{
  const noFetch=()=>{throw Error("unexpected network")};
  await assert.rejects(callNuance("/usage","",undefined,noFetch),/missing/);
  await assert.rejects(callNuance("/other","nk_test",undefined,noFetch),/Unsupported/);
});
