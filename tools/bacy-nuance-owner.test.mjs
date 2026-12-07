import { test } from "node:test";
import assert from "node:assert/strict";
import worker from "../cloud/bacy-nuance-owner.mjs";

const origin="https://test-bacy.example";
const request=(path,init={})=>new Request(origin+path,init);
const json=(value,status=200)=>new Response(JSON.stringify(value),{status,headers:{"content-type":"application/json"}});
const env={
 NUANCE_API_KEY:"nk_fake_test_only_not_a_real_key",
 LOGIN_LIMIT:{limit:async()=>({success:true})},
 START_LIMIT:{limit:async()=>({success:true})},
 BACY10_AUTH:{fetch:async(_url,init)=>json({},init.headers.Authorization==="Bearer test-pairing"?201:401)},
 BACY10_MEMORY:{fetch:async()=>json({ok:true,facts:{name:"Example owner",preferences:"Enjoys short answers",password:"test credential",notes:"private unrelated notes"},memory_epoch:"test"})},
};
async function login(originValue="null"){
 const form=await worker.fetch(request("/"),env);
 const cookie=form.headers.get("set-cookie").split(";")[0];
 const csrf=(await form.text()).match(/name="csrf" value="([^"]+)"/)[1];
 const result=await worker.fetch(request("/login",{method:"POST",headers:{Origin:originValue,"Sec-Fetch-Site":"same-origin",Cookie:cookie,"Content-Type":"application/x-www-form-urlencoded"},body:new URLSearchParams({code:"test-pairing",csrf})}),env);
 return result;
}
test("mobile login accepts opaque Origin only with a matching first-party CSRF token",async()=>{
 const good=await login();
 assert.equal(good.status,303);
 assert.match(good.headers.get("set-cookie"),/HttpOnly; SameSite=Strict/);
 assert.ok(!good.headers.get("set-cookie").includes("test-pairing"));
 const bad=await worker.fetch(request("/login",{method:"POST",headers:{Origin:"null","Content-Type":"application/x-www-form-urlencoded"},body:"code=test-pairing&csrf=bad"}),env);
 assert.equal(bad.status,403);
 assert.equal((await login("https://untrusted.example")).status,403);
});
test("anonymous requests cannot read credits, mint tokens or save memory",async()=>{
 assert.equal((await worker.fetch(request("/usage"),env)).status,401);
 for(const p of ["/token","/memory-note"])assert.equal((await worker.fetch(request(p,{method:"POST",headers:{Origin:origin},body:"{}"}),env)).status,401);
});
test("authorized native session includes scoped Android tools and opt-in memory",async()=>{
 const auth=await login(origin);
 const cookie=auth.headers.get("set-cookie").split(";")[0];
 const original=globalThis.fetch;const calls=[];
 try{
  globalThis.fetch=async(url,init)=>{
   assert.ok(String(url).startsWith("https://api.nuancelabs.ai/"));
   if(String(url).endsWith("/usage"))return json({available_credits:10,active_sessions:0});
   assert.ok(String(url).endsWith("/session-tokens"));calls.push(JSON.parse(init.body));return json({token:"st_fake",warnings:[]});
  };
  const res=await worker.fetch(request("/token",{method:"POST",headers:{Origin:origin,Cookie:cookie,"Content-Type":"application/json"},body:JSON.stringify({persona:"sam",camera:false,native_bridge:true,memory:true})}),env);
  assert.equal(res.status,200);
  const config=calls[0], names=config.interface_setup.delegation.responses.tools.map(t=>t.name);
  assert.deepEqual(names,["open_android_app","android_control","recall_bacy_memory","remember_bacy_fact"]);
  assert.ok(config.interface_setup.delegation.responses.tools.every(t=>t.policy.confirm===true));
  assert.equal(config.interface_setup.video.input.camera,false);
  assert.match(config.personality.system_prompt,/Example owner/);
  assert.doesNotMatch(config.personality.system_prompt,/test credential|private unrelated notes|test-pairing/);
  const res2=await worker.fetch(request("/token",{method:"POST",headers:{Origin:origin,Cookie:cookie,"Content-Type":"application/json"},body:JSON.stringify({persona:"sam",camera:false,native_bridge:true,memory:false})}),env);
  assert.equal(res2.status,200);
  assert.deepEqual(calls[1].interface_setup.delegation.responses.tools.map(t=>t.name),["open_android_app","android_control"]);
  assert.doesNotMatch(calls[1].personality.system_prompt,/Example owner/);
 }finally{globalThis.fetch=original;}
});
