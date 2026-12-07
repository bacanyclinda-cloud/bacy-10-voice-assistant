const page="<!doctype html><html lang=\"en\"><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>BACY / Nuance</title><style>body{font:16px system-ui;background:#0b1415;color:#e2eee9;margin:0;padding:24px;max-width:640px;margin:auto}input,select,button,textarea{font:inherit;padding:12px;background:#182b2c;color:#e2eee9;border:1px solid #527b75;border-radius:6px;max-width:100%;box-sizing:border-box}button{margin:6px 4px 6px 0}button:disabled{opacity:.45}video{display:block;width:100%;background:#030706;aspect-ratio:3/4;object-fit:contain;margin:16px 0}small,p{line-height:1.5}textarea{width:100%;min-height:180px}label{display:block;margin:12px 0}</style><h1>Nuance Live</h1><p id=\"status\" role=\"status\">Loading controls. No session started.</p><label>Persona <select id=\"persona\"><option value=\"sam\">Sam</option><option value=\"sonia\">Sonia</option><option value=\"mira\">Mira</option></select></label><label><input id=\"camera\" type=\"checkbox\"> Allow my camera for this session</label><label><input id=\"record\" type=\"checkbox\"> Keep a research transcript and event timings in this page for this session</label><small>Microphone audio (and camera if enabled) goes to Nuance. A session uses credits. Requested maximum 90 seconds. Notes contain only visible conversation events, not hidden model internals. Do not share sensitive information. Record only with everyone present informed and consenting.</small><div><button id=\"usage\">Check credits</button><button id=\"start\" disabled>Start call</button><button id=\"end\" disabled>End call</button></div><video id=\"face\" autoplay playsinline></video><audio id=\"audio\" autoplay></audio><label>Session notes<textarea readonly id=\"notes\"></textarea></label><button id=\"copy\">Copy notes</button><button id=\"clear\">Clear notes</button><form method=\"post\" action=\"/logout\"><button>Sign out</button></form><script type=\"module\" src=\"/client.js?v=2\"></script></html>";
const client="\nlet sdk=null;\nconst el=id=>document.getElementById(id);\nconst status=x=>el(\"status\").textContent=x;\nlet call=null,busy=false,timer=null,capture=false,started=0,entries=[],delta=\"\";\nfunction note(type,text=\"\"){\n if(!capture||entries.length>=400)return;\n entries.push(Math.round(performance.now()-started)+\" ms | \"+type+(text?\" | \"+String(text).slice(0,2000):\"\"));\n el(\"notes\").value=entries.join(\"\\n\");\n}\nasync function request(path,body){\n const r=await fetch(path,{method:body?\"POST\":\"GET\",headers:body?{\"content-type\":\"application/json\"}:{},...(body?{body:JSON.stringify(body)}:{})});\n const v=await r.json().catch(()=>({}));if(!r.ok)throw Error(v.error||\"Request failed (HTTP \"+r.status+\")\");return v;\n}\nfunction reset(){\n clearTimeout(timer);timer=null;call=null;busy=false;\n el(\"start\").disabled=!sdk;el(\"end\").disabled=true;\n el(\"persona\").disabled=el(\"camera\").disabled=el(\"record\").disabled=false;\n el(\"face\").srcObject=null;el(\"audio\").srcObject=null;\n}\nasync function stop(){\n const c=call;if(!c)return;\n note(\"call_stop\");if(delta){note(\"assistant_partial\",delta);delta=\"\"}\n try{await c.disconnect()}catch{}finally{if(call===c)reset();status(\"Call ended.\")}\n}\nel(\"usage\").onclick=async()=>{try{const v=await request(\"/usage\");status(\"Available credits: \"+v.available_credits+\" | Active sessions: \"+v.active_sessions)}catch(e){status(e.message)}};\nel(\"start\").onclick=async()=>{\n if(busy||call||!sdk)return;\n busy=true;el(\"start\").disabled=true;el(\"end\").disabled=false;\n el(\"persona\").disabled=el(\"camera\").disabled=el(\"record\").disabled=true;\n capture=el(\"record\").checked;entries=[];delta=\"\";el(\"notes\").value=\"\";started=performance.now();\n const persona=el(\"persona\").value,camera=el(\"camera\").checked;\n note(\"start_requested\",persona);status(\"Connecting to Nuance…\");\n let tokenFailure=\"\";\n try{\n  const c=sdk.createNuanceConversation({token:async()=> {try{return (await request(\"/token\",{persona,camera})).token;}catch(e){tokenFailure=e.message;throw e;}},maxSessionSeconds:90,mediaDevices:{cameraEnabled:camera}});\n  call=c;\n  c.onChange(event=>{\n    if(call!==c)return;\n    if(event.type===\"tracks-changed\"){c.avatar.videoTrack?.attach(el(\"face\"));c.avatar.audioTrack?.attach(el(\"audio\"));}\n    if(event.type===\"avatar-preparing\")status(\"Preparing the digital human…\");\n    if(event.type===\"join-slow\")status(\"Connection is taking longer than usual.\");\n    if(event.type===\"state-changed\"&&c.state===\"queued\")status(\"Nuance is busy. Waiting for capacity…\");\n    if(event.type===\"avatar-presented\"){status(\"Connected. Say hello.\");note(\"avatar_presented\");}\n    if([\"speaking-changed\",\"avatar-ready\",\"avatar-preparing\",\"state-changed\",\"network-changed\",\"join-slow\",\"link-poor\",\"microphone-changed\",\"camera-changed\",\"mic-silent-changed\"].includes(event.type)){\n      const details={};\n      for(const [key,value] of Object.entries(event))if(key!==\"type\"&&[\"boolean\",\"number\",\"string\"].includes(typeof value))details[key]=String(value).slice(0,120);\n      note(event.type,JSON.stringify(details));\n    }\n    if(event.type===\"session-ended\"){if(delta)note(\"assistant_partial\",delta);delta=\"\";note(\"session_ended\",event.reason||\"\");reset();status(\"Session ended.\");}\n  });\n  c.onInterfaceEvent(event=>{\n    if(call!==c||!capture)return;\n    const t=event.type;\n    if(t===\"session.input_transcript.done\"){if(delta){note(\"assistant_partial\",delta);delta=\"\"}note(\"user\",event.transcript??event.text??\"\");}\n    else if(t===\"session.output_transcript.delta\"){delta=(delta+String(event.delta??\"\")).slice(0,12000);}\n    else if(t===\"session.output_transcript.done\"){note(\"assistant\",event.transcript??event.text??delta);delta=\"\";}\n    else if(typeof t===\"string\"&&/^(session\\.|response\\.)/.test(t)){\n      const details={};\n      for(const key of [\"status\",\"reason\",\"event_id\"])if(typeof event[key]===\"string\")details[key]=event[key].slice(0,120);\n      note(t,JSON.stringify(details));\n    }\n  });\n  timer=setTimeout(()=>void stop(),125000);\n  await c.connect();if(call!==c)await c.disconnect();\n }catch(e){\n   await stop();reset();\n   const name=e?.name||\"Error\";\n   const hint=({MediaAccessError:\"Microphone or camera permission failed.\",WebRTCUnavailableError:\"This browser cannot start WebRTC. Try Chrome.\",JoinTimeoutError:\"Call connection timed out.\",ActiveSessionError:\"Another Nuance call is active.\",LegalRequiredError:\"Accept the provider agreements in Nuance settings.\",MaintenanceError:\"Nuance is under maintenance.\"})[name];\n   const code=typeof e?.code===\"string\"&&/^[a-z0-9_]{1,64}$/i.test(e.code)?\" (\"+e.code+\")\":\"\";\n   status(tokenFailure||hint||(name===\"ApiError\"?\"Nuance API refused the call (HTTP \"+e.status+\")\"+code:\"Could not start the call (\"+name+\").\"));\n }\n};\nel(\"end\").onclick=()=>void stop();\nel(\"clear\").onclick=()=>{entries=[];delta=\"\";el(\"notes\").value=\"\"};\nel(\"copy\").onclick=async()=>{try{await navigator.clipboard.writeText(el(\"notes\").value);status(\"Notes copied.\")}catch{el(\"notes\").focus();el(\"notes\").select();status(\"Select and copy the notes.\")}};\naddEventListener(\"pagehide\",()=>{if(call)void call.disconnect()});\n\n(async()=>{try{sdk=await import(\"https://esm.sh/@nuancelabs/js-sdk@0.40.0\");if(typeof sdk.createNuanceConversation!==\"function\")throw Error(\"SDK unavailable\");if(!navigator.mediaDevices?.getUserMedia||!window.RTCPeerConnection){status(\"Microphone or WebRTC unavailable here. Try Chrome.\");return;}el(\"start\").disabled=false;status(\"Ready. Check credits or start a call.\");}catch{status(\"Nuance video SDK failed to load. Check credits still works. Try Chrome or another network.\");}})();\n";

// Isolated owner surface. No private memory/device delegation or server transcript storage.
const origin="https://api.nuancelabs.ai";
const safe={"cache-control":"no-store","x-content-type-options":"nosniff","referrer-policy":"same-origin","x-frame-options":"DENY","permissions-policy":"microphone=(self), camera=(self)"};
const reply=(data,status=200)=>new Response(JSON.stringify(data),{status,headers:{...safe,"content-type":"application/json"}});
const html=(body,status=200)=>new Response(body,{status,headers:{...safe,"content-type":"text/html; charset=utf-8"}});
const enc=new TextEncoder();
async function sign(value,key){
 const k=await crypto.subtle.importKey("raw",enc.encode(key),{name:"HMAC",hash:"SHA-256"},false,["sign"]);
 const bytes=new Uint8Array(await crypto.subtle.sign("HMAC",k,enc.encode(value)));
 return Array.from(bytes,b=>b.toString(16).padStart(2,"0")).join("");
}
function eq(a,b){if(a.length!==b.length)return false;let d=0;for(let i=0;i<a.length;i++)d|=a.charCodeAt(i)^b.charCodeAt(i);return d===0}
async function authenticated(req,env){
 if(!env.NUANCE_API_KEY?.startsWith("nk_"))return false;
 const value=(req.headers.get("Cookie")||"").match(/(?:^|;\s*)bacy_lab=([^;]+)/)?.[1]||"";
 const [expiry,nonce,sig]=value.split(".");
 if(!/^\d{10}$/.test(expiry||"")||!/^[a-f0-9-]{36}$/.test(nonce||"")||!/^[a-f0-9]{64}$/.test(sig||""))return false;
 if(Number(expiry)<=Date.now()/1000)return false;
 return eq(sig,await sign(expiry+"."+nonce,env.NUANCE_API_KEY));
}
async function provider(env,path,body){
 const r=await fetch(origin+path,{method:body?"POST":"GET",redirect:"error",signal:AbortSignal.timeout(15000),headers:{Authorization:"Bearer "+env.NUANCE_API_KEY,"Content-Type":"application/json"},...(body?{body:JSON.stringify(body)}:{})});
 if(!r.ok){const err=await r.json().catch(()=>({}));const code=err.code??err.error?.code;return {status:r.status,code:typeof code==="string"&&/^[a-z0-9_]{1,64}$/i.test(code)?code:""};}return {status:r.status,data:await r.json()};
}
function login(message="",csrf=""){return '<!doctype html><html><meta name="viewport" content="width=device-width,initial-scale=1"><title>BACY owner login</title><style>body{font:16px system-ui;background:#0b1415;color:#e2eee9;padding:24px}input,button{font:inherit;padding:12px;margin:8px 0;max-width:90%}</style><h1>BACY / Nuance Live</h1><p>Owner-only access. Enter your existing BACY pairing code.</p><form method="post" action="/login"><input type="hidden" name="csrf" value="'+csrf+'"><label>Pairing code <input name="code" type="password" required autocomplete="off" maxlength="200"></label><br><button>Continue</button></form><p>'+message+'</p></html>'}
function loginResponse(message="",status=200){
 const csrf=crypto.randomUUID();
 return new Response(login(message,csrf),{status,headers:{...safe,"content-type":"text/html; charset=utf-8","Set-Cookie":"__Host-bacy_login="+csrf+"; Secure; HttpOnly; SameSite=Strict; Path=/; Max-Age=600"}});
}
export default {async fetch(req,env){
 try{
  const url=new URL(req.url),p=url.pathname;
  if(p==="/health"&&req.method==="GET")return reply({service:"BACY Nuance owner lab",configured:!!env.NUANCE_API_KEY?.startsWith("nk_")});
  if(req.method==="POST"&&p!=="/login"&&req.headers.get("Origin")!==url.origin)return reply({error:"Origin rejected"},403);
  if(p==="/login"&&req.method==="POST"){
    const source=req.headers.get("Origin"),site=req.headers.get("Sec-Fetch-Site");
    if((source&&source!=="null"&&source!==url.origin)||site==="cross-site"||site==="same-site")return loginResponse("Open this page directly and try again.",403);
    if(!env.NUANCE_API_KEY?.startsWith("nk_"))return loginResponse("Server API key not configured.",503);
    const limited=await env.LOGIN_LIMIT.limit({key:req.headers.get("CF-Connecting-IP")||"unknown"});
    if(!limited.success)return loginResponse("Too many login attempts.",429);
    const form=await req.formData();
    const cookie=(req.headers.get("Cookie")||"").match(/(?:^|;\s*)__Host-bacy_login=([a-f0-9-]{36})(?:;|$)/)?.[1]||"";
    const csrf=String(form.get("csrf")||"");
    if(!cookie||!eq(cookie,csrf))return loginResponse("Login expired. Please enter your pairing code again.",403);
    const code=String(form.get("code")||"").trim();
    if(!code||code.length>200)return loginResponse("Invalid code.",401);
    const auth=await env.BACY10_AUTH.fetch("https://auth.internal/token",{method:"POST",headers:{Authorization:"Bearer "+code}});
    if(auth.status!==201)return loginResponse(auth.status===401?"Pairing code rejected.":"BACY pairing service unavailable (HTTP "+auth.status+").",auth.status===401?401:503);
    const value=Math.floor(Date.now()/1000+900)+"."+crypto.randomUUID();
    return new Response(null,{status:303,headers:{...safe,Location:"/","Set-Cookie":"bacy_lab="+value+"."+await sign(value,env.NUANCE_API_KEY)+"; Secure; HttpOnly; SameSite=Strict; Path=/; Max-Age=900"}});
  }
  if(p==="/logout"&&req.method==="POST")return new Response(null,{status:303,headers:{...safe,Location:"/","Set-Cookie":"bacy_lab=; Secure; HttpOnly; SameSite=Strict; Path=/; Max-Age=0"}});
  const ok=await authenticated(req,env);
  if(p==="/"&&req.method==="GET")return ok?html(page):loginResponse();
  if(!ok)return reply({error:"Owner login required"},401);
  if(p==="/client.js"&&req.method==="GET")return new Response(client,{headers:{...safe,"content-type":"text/javascript; charset=utf-8"}});
  if(p==="/usage"&&req.method==="GET"){
    const u=await provider(env,"/usage");
    if(!u.data)return reply({error:"Usage unavailable (HTTP "+u.status+")"},502);
    return reply({available_credits:u.data.available_credits,active_sessions:u.data.active_sessions});
  }
  if(p==="/token"&&req.method==="POST"){
    const limited=await env.START_LIMIT.limit({key:"owner"});
    if(!limited.success)return reply({error:"Wait before starting another call."},429);
    const x=await req.json();
    if(!["sam","sonia","mira"].includes(x.persona)||typeof x.camera!=="boolean")return reply({error:"Invalid session settings"},400);
    const u=await provider(env,"/usage");
    if(!u.data)return reply({error:"Nuance usage check failed (HTTP "+u.status+")."},502);
    if(!(u.data.available_credits>0&&u.data.active_sessions===0))return reply({error:"No credits or another session is active."},409);
    const t=await provider(env,"/session-tokens",{end_user_id:"bacy-owner-lab",personality:{persona_id:x.persona,system_prompt:'You are '+({sam:'Sam',sonia:'Sonia',mira:'Mira'}[x.persona])+', a relaxed, curious conversational partner. Speak naturally in English, respond thoughtfully and directly, and do not pretend to be human.'},interface_setup:{video:{input:{camera:x.camera}}}});
    if(!t.data?.token?.startsWith("st_"))return reply({error:"Nuance token request failed (HTTP "+t.status+")"+(t.code?" "+t.code:"")},502);
    if(t.data.warnings?.length)return reply({error:"Nuance returned configuration warnings; no call was started."},502);
    return reply({token:t.data.token});
  }
  return reply({error:"Not found"},404);
 }catch{return reply({error:"Service unavailable"},503)}
}};
