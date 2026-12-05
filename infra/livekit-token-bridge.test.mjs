import {test} from "node:test";
import assert from "node:assert/strict";
import {webcrypto,createHash,createHmac} from "node:crypto";
if (!globalThis.crypto) globalThis.crypto=webcrypto;
const {default:bridge}=await import("data:text/javascript;base64,"+Buffer.from(await (await import("node:fs/promises")).readFile(new URL("./livekit-token-bridge.js",import.meta.url),"utf8")).toString("base64"));
const env={LIVEKIT_URL:"wss://test.example",LIVEKIT_API_KEY:"test-key",LIVEKIT_API_SECRET:"test-secret",BACY10_PAIRING_KEY:"test-pair"};
const health=async e=>(await bridge.fetch(new Request("https://bridge.example/health"),e)).json();
const request=(key)=>new Request("https://bridge.example/token",{method:"POST",headers:{Authorization:"Bearer "+key}});
test("health identifies configured project without exposing secrets",async()=>{
 const result=await health(env);
 assert.equal(result.configured,true);
 assert.equal(result.project_fingerprint,createHash("sha256").update(env.LIVEKIT_URL).digest("hex"));
 assert.ok(!JSON.stringify(result).includes("test-secret"));
 assert.ok(!JSON.stringify(result).includes("test-key"));
 assert.notEqual(result.project_fingerprint,(await health({...env,LIVEKIT_URL:"wss://other.example"})).project_fingerprint);
});
test("reject insecure and invalid endpoints",async()=>{
 for(const value of ["https://test.example","ws://test.example","wss://user:pass@test.example","wss://test.example/path","wss://test.example?x=1"]){
 const e={...env,LIVEKIT_URL:value};
 assert.equal((await health(e)).configured,false);
 assert.equal((await bridge.fetch(request("test-pair"),e)).status,503);
 }
});
test("unauthorised request cannot obtain a token",async()=>{
 assert.equal((await bridge.fetch(request("wrong"),env)).status,401);
});
test("authorised token matches configured origin, key and signer",async()=>{
 const response=await bridge.fetch(request("test-pair"),env);
 assert.equal(response.status,201);
 const body=await response.json();
 assert.equal(body.server_url,env.LIVEKIT_URL);
 const [h,p,s]=body.participant_token.split(".");
 assert.equal(s,createHmac("sha256",env.LIVEKIT_API_SECRET).update(h+"."+p).digest("base64url"));
 const claims=JSON.parse(Buffer.from(p,"base64url").toString("utf8"));
 assert.equal(claims.iss,env.LIVEKIT_API_KEY);
 assert.equal(claims.roomConfig.agents[0].agentName,"bacy-10");
});
