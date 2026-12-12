const E=new TextEncoder();function j(x,s=200){return new Response(JSON.stringify(x),{status:s,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}})}function b(x){let a="";for(const n of new Uint8Array(x))a+=String.fromCharCode(n);return btoa(a).replace(/=/g,"").replace(/\+/g,"-").replace(/\//g,"_")}async function eq(a,v){const [x,y]=await Promise.all([crypto.subtle.digest("SHA-256",E.encode(a)),crypto.subtle.digest("SHA-256",E.encode(v))]);let n=0;for(let i=0;i<32;i++)n|=new Uint8Array(x)[i]^new Uint8Array(y)[i];return n===0&&a.length===v.length}async function token(e){const t=Math.floor(Date.now()/1000),h=b(E.encode(JSON.stringify({alg:"HS256",typ:"JWT"}))),room="bacy10-"+crypto.randomUUID().replace(/-/g,"").slice(0,20),p=b(E.encode(JSON.stringify({iss:e.LIVEKIT_API_KEY,sub:"owner-"+crypto.randomUUID().replace(/-/g,"").slice(0,16),name:"BACY-10 owner",iat:t,nbf:t-5,exp:t+3600,video:{roomJoin:true,room,canPublish:true,canSubscribe:true,canPublishData:true},roomConfig:{agents:[{agentName:"bacy-10"}]}}))),unsigned=h+"."+p,k=await crypto.subtle.importKey("raw",E.encode(e.LIVEKIT_API_SECRET),{name:"HMAC",hash:"SHA-256"},false,["sign"]);return unsigned+"."+b(await crypto.subtle.sign("HMAC",k,E.encode(unsigned)))}const primary={async fetch(req,e){const path=new URL(req.url).pathname;if(path==="/health"&&req.method==="GET")return j({service:"BACY-10 token endpoint",online:true,configured:Boolean(e.LIVEKIT_URL&&e.LIVEKIT_API_KEY&&e.LIVEKIT_API_SECRET&&e.BACY10_PAIRING_KEY)});if(path==="/token"&&req.method==="POST"){if(!e.LIVEKIT_URL||!e.LIVEKIT_API_KEY||!e.LIVEKIT_API_SECRET||!e.BACY10_PAIRING_KEY)return j({error:"Token server awaiting secure configuration"},503);const auth=req.headers.get("Authorization")||"";if(!auth.startsWith("Bearer ")||!(await eq(auth.slice(7),e.BACY10_PAIRING_KEY)))return j({error:"Invalid pairing code"},401);return j({server_url:e.LIVEKIT_URL,participant_token:await token(e)},201)}return j({error:"Not found"},404)}};

function selfHosted(e){
  if(e.SELF_HOSTED_ENABLED!=="true"||!e.SELF_HOSTED_LIVEKIT_URL||!e.SELF_HOSTED_API_KEY||!e.SELF_HOSTED_API_SECRET||!e.BACY10_PAIRING_KEY)return null;
  let url;try{url=new URL(e.SELF_HOSTED_LIVEKIT_URL)}catch{return null}
  const host=url.hostname.toLowerCase().replace(/\.$/,"");
  if(url.protocol!=="wss:"||url.username||url.password||url.search||url.hash||host==="livekit.cloud"||host.endsWith(".livekit.cloud")||host==="livekit.io"||host.endsWith(".livekit.io")||host==="localhost"||host==="127.0.0.1"||host==="[::1]")return null;
  return {...e,LIVEKIT_URL:url.toString(),LIVEKIT_API_KEY:e.SELF_HOSTED_API_KEY,LIVEKIT_API_SECRET:e.SELF_HOSTED_API_SECRET};
}
export default{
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
