const E=new TextEncoder();function j(x,s=200){return new Response(JSON.stringify(x),{status:s,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}})}function b(x){let a="";for(const n of new Uint8Array(x))a+=String.fromCharCode(n);return btoa(a).replace(/=/g,"").replace(/\+/g,"-").replace(/\//g,"_")}async function eq(a,v){const [x,y]=await Promise.all([crypto.subtle.digest("SHA-256",E.encode(a)),crypto.subtle.digest("SHA-256",E.encode(v))]);let n=0;for(let i=0;i<32;i++)n|=new Uint8Array(x)[i]^new Uint8Array(y)[i];return n===0&&a.length===v.length}async function token(e){const t=Math.floor(Date.now()/1000),h=b(E.encode(JSON.stringify({alg:"HS256",typ:"JWT"}))),room="bacy10-"+crypto.randomUUID().replace(/-/g,"").slice(0,20),p=b(E.encode(JSON.stringify({iss:e.LIVEKIT_API_KEY,sub:"owner-"+crypto.randomUUID().replace(/-/g,"").slice(0,16),name:"BACY-10 owner",iat:t,nbf:t-5,exp:t+3600,video:{roomJoin:true,room,canPublish:true,canSubscribe:true,canPublishData:true},roomConfig:{agents:[{agentName:"bacy-10"}]}}))),unsigned=h+"."+p,k=await crypto.subtle.importKey("raw",E.encode(e.LIVEKIT_API_SECRET),{name:"HMAC",hash:"SHA-256"},false,["sign"]);return unsigned+"."+b(await crypto.subtle.sign("HMAC",k,E.encode(unsigned)))}const primary={async fetch(req,e){const path=new URL(req.url).pathname;if(path==="/health"&&req.method==="GET")return j({service:"BACY-10 token endpoint",online:true,configured:Boolean(e.LIVEKIT_URL&&e.LIVEKIT_API_KEY&&e.LIVEKIT_API_SECRET&&e.BACY10_PAIRING_KEY)});if(path==="/token"&&req.method==="POST"){if(!e.LIVEKIT_URL||!e.LIVEKIT_API_KEY||!e.LIVEKIT_API_SECRET||!e.BACY10_PAIRING_KEY)return j({error:"Token server awaiting secure configuration"},503);const auth=req.headers.get("Authorization")||"";if(!auth.startsWith("Bearer ")||!(await eq(auth.slice(7),e.BACY10_PAIRING_KEY)))return j({error:"Invalid pairing code"},401);return j({server_url:e.LIVEKIT_URL,participant_token:await token(e)},201)}return j({error:"Not found"},404)}};

function selfHosted(e){
  if(e.SELF_HOSTED_ENABLED!=="true"||!e.SELF_HOSTED_LIVEKIT_URL||!e.SELF_HOSTED_API_KEY||!e.SELF_HOSTED_API_SECRET||!e.BACY10_PAIRING_KEY)return null;
  let url;try{url=new URL(e.SELF_HOSTED_LIVEKIT_URL)}catch{return null}
  const host=url.hostname.toLowerCase().replace(/\.$/,"");
  if(url.protocol!=="wss:"||url.username||url.password||url.search||url.hash||host==="livekit.cloud"||host.endsWith(".livekit.cloud")||host==="livekit.io"||host.endsWith(".livekit.io")||host==="localhost"||host==="127.0.0.1"||host==="[::1]")return null;
  return {...e,LIVEKIT_URL:url.toString(),LIVEKIT_API_KEY:e.SELF_HOSTED_API_KEY,LIVEKIT_API_SECRET:e.SELF_HOSTED_API_SECRET};
}
const legacy={
  async fetch(req,e){
    const url=new URL(req.url);
    if(url.pathname!=="/token/backup"||req.method!=="POST")return primary.fetch(req,e);
    const auth=req.headers.get("Authorization")||"";
    if(!e.BACY10_PAIRING_KEY||!auth.startsWith("Bearer ")||!(await eq(auth.slice(7),e.BACY10_PAIRING_KEY)))return j({error:"Invalid pairing code"},401);
    const backup=selfHosted(e);
    if(!backup)return j({error:"Independent backup not configured"},503);
    url.pathname="/token";
    return primary.fetch(new Request(url,{method:"POST",headers:req.headers}),backup);
  }
};


// Only the paired Android /token path uses cloud routing.
// Keep the original signing, owner preferences, and self-hosted path intact.
const limit = 950; // Reserve 50 minutes for a call in progress.
const month = now => new Date(now).toISOString().slice(0,7);
const initialMonth = "2026-12"; // Owner reported low minutes on project 1.

function project(env, slot) {
  if (slot === 1) return env;
  return {
    BACY10_PAIRING_KEY: env.BACY10_PAIRING_KEY,
    LIVEKIT_URL: env["LIVEKIT_URL_"+slot],
    LIVEKIT_API_KEY: env["LIVEKIT_API_KEY_"+slot],
    LIVEKIT_API_SECRET: env["LIVEKIT_API_SECRET_"+slot]
  };
}

function choose(now, last, usage, failed) {
  const cycle = month(now);
  const used = usage?.cycle === cycle ? usage.minutes : {};
  const current = last?.cycle === cycle;
  const retry = current && (now - last.start < 90000 || failed === last.room);
  const slots = cycle === initialMonth ? [2,3,4,1] : [1,2,3,4];
  if (retry) {
    const next = slots.indexOf(last.slot)+1;
    slots.push(...slots.splice(0,next));
  } else if (current && slots.includes(last.slot)) {
    slots.unshift(...slots.splice(slots.indexOf(last.slot),1));
  }
  return slots.find(i => (used[i] || 0) < limit) ??
    slots.find(i => (used[i] || 0) < 1000) ?? slots[0];
}

async function participants(e, room) {
  const t = Math.floor(Date.now()/1000);
  const encode = x => b(E.encode(JSON.stringify(x)));
  const data = encode({alg:"HS256",typ:"JWT"})+"."+encode({
    iss:e.LIVEKIT_API_KEY,iat:t,nbf:t-5,exp:t+30,video:{roomAdmin:true,room}
  });
  const key = await crypto.subtle.importKey("raw",E.encode(e.LIVEKIT_API_SECRET),
    {name:"HMAC",hash:"SHA-256"},false,["sign"]);
  const jwt = data+"."+b(await crypto.subtle.sign("HMAC",key,E.encode(data)));
  const base = e.LIVEKIT_URL.replace(/^wss:/,"https:").replace(/\/$/,"");
  if (!/^https:\/\/[a-z0-9-]+\.livekit\.cloud$/.test(base)) throw Error("Invalid project");
  const r = await fetch(base+"/twirp/livekit.RoomService/ListParticipants",{
    method:"POST",redirect:"error",signal:AbortSignal.timeout(3500),
    headers:{Authorization:"Bearer "+jwt,"Content-Type":"application/json"},
    body:JSON.stringify({room})
  });
  if (r.status === 404) return [];
  if (!r.ok) throw Error("Room lookup unavailable");
  return (await r.json()).participants || [];
}
const hasAgent = people => people.some(p=>p.kind==="AGENT" || p.kind===4);
async function verify(env, last) {
  await new Promise(resolve=>setTimeout(resolve,14500));
  const people = await participants(project(env,last.slot),last.room);
  if (!hasAgent(people)) await env.ROUTING.put("failed",last.room,{expirationTtl:3600});
}

// Estimate connected minutes for this phone, without storing audio or transcripts.
// A single scheduled writer avoids overlapping counters during quick reconnects.
async function sample(env, now) {
  const db = env.ROUTING;
  const last = await db.get("last","json");
  if (!last || last.cycle!==month(now) || now-last.start<15000) return;
  let usage = await db.get("usage","json");
  if (usage?.cycle !== last.cycle) usage={cycle:last.cycle,minutes:{}};
  if (usage.room===last.room && usage.done) return;
  const people = await participants(project(env,last.slot),last.room);
  const active = hasAgent(people);
  const previous = usage.room===last.room ? usage.count : 0;
  const elapsed = Math.ceil((now-last.start)/60000);
  const count = active ? elapsed : previous || 1;
  usage.minutes[last.slot]=(usage.minutes[last.slot]||0)+Math.max(0,count-previous);
  await db.put("usage",JSON.stringify({...usage,room:last.room,count,done:!active}),
    {expirationTtl:35*86400});
}

export default {
  async scheduled(event,env) { await sample(env,Date.now()); },
  async fetch(req,env,ctx) {
    if (new URL(req.url).pathname!=="/token" || req.method!=="POST" || !env.ROUTING)
      return legacy.fetch(req,env);
    const auth=req.headers.get("Authorization")||"";
    if (!env.BACY10_PAIRING_KEY || !auth.startsWith("Bearer ") ||
        !await eq(auth.slice(7),env.BACY10_PAIRING_KEY))
      return j({error:"Invalid pairing code"},401);
    const now=Date.now();
    let slot;
    try {
      const [last,usage,failed]=await Promise.all([
        env.ROUTING.get("last","json"),env.ROUTING.get("usage","json"),env.ROUTING.get("failed")
      ]);
      slot=choose(now,last,usage,failed);
    } catch { return legacy.fetch(req,env); }
    const e=project(env,slot);
    const response=await primary.fetch(req,e);
    if (response.status!==201) return legacy.fetch(req,env);
    const {participant_token:jwt}=await response.clone().json();
    const payload=jwt.split(".")[1].replace(/-/g,"+").replace(/_/g,"/");
    const room=JSON.parse(atob(payload)).video.room;
    const entry={room,slot,start:now,cycle:month(now)};
    try { await env.ROUTING.put("last",JSON.stringify(entry),{expirationTtl:35*86400}); }
    catch { /* Allow this call during transient KV write limits. */ }
    ctx.waitUntil(verify(env,entry));
    return response;
  }
};
