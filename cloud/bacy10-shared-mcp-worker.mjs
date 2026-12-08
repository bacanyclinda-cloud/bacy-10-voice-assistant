// BACY shared MCP gateway. No ChatGPT session cookies or exported credentials.
// /mcp exposes public project metadata only; /private-mcp is disabled unless
// a separate high-entropy bearer secret is explicitly configured.
// Private OAuth for ChatGPT is a separate integration, not yet implemented.
const repo = "bacanyclinda-cloud/bacy-10-voice-assistant";
const branch = "feature/chatgpt-plan-integration";
const app = "https://bacy-orbit-voice-companion.lovable.app";
const publicTools = [{
  name: "bacy_build_status",
  description: "Read the latest public Android build status for BACY 10's development branch. No private account access.",
  inputSchema: {type:"object",properties:{},additionalProperties:false},
  annotations:{readOnlyHint:true,destructiveHint:false,idempotentHint:true,openWorldHint:true},
  _meta:{securitySchemes:[{type:"noauth"}]}
}];
const gmailTool = {
  name:"bacy_gmail_subjects",description:"Read recent inbox subject, sender and date through the existing authorized BACY Gmail bridge. No message sending or editing.",
  inputSchema:{type:"object",properties:{count:{type:"integer",minimum:1,maximum:10}},additionalProperties:false},
  annotations:{readOnlyHint:true,destructiveHint:false,idempotentHint:true,openWorldHint:true}
};
const cloudflareTool={
  name:"bacy_cloudflare_workers",
  description:"List BACY 10 Workers in the owner's existing Cloudflare account. Read-only: names and modification dates only.",
  inputSchema:{type:"object",properties:{},additionalProperties:false},
  annotations:{readOnlyHint:true,destructiveHint:false,idempotentHint:true,openWorldHint:true}
};
async function ownerAuthorized(request,env){
  const auth=request.headers.get("Authorization")||"";
  if(!env.BACY10_AUTH||!auth.startsWith("Bearer ")||auth.length>250)return false;
  try{
    const response=await env.BACY10_AUTH.fetch("https://auth.internal/token",{
      method:"POST",headers:{"Authorization":auth}});
    // Validate against the same owner gate as BACY's existing memory worker.
    await response.body?.cancel();
    return response.status===201;
  }catch{return false;}
}
async function cloudflareWorkers(fetcher,env){
  if(!env.BACY_CF_READ_TOKEN||!env.BACY_CF_ACCOUNT_ID)throw Error("Cloudflare read-only connection is not configured");
  const response=await fetcher("https://api.cloudflare.com/client/v4/accounts/"+encodeURIComponent(env.BACY_CF_ACCOUNT_ID)+"/workers/scripts",{
    headers:{"Authorization":"Bearer "+env.BACY_CF_READ_TOKEN,"Accept":"application/json"},
    redirect:"error",signal:AbortSignal.timeout(8000)
  });
  if(!response.ok)throw Error("Cloudflare unavailable ("+response.status+")");
  const data=await response.json();
  if(!data.success||!Array.isArray(data.result))throw Error("Cloudflare response invalid");
  return {workers:data.result.filter(x=>typeof x.id==="string"&&x.id.startsWith("bacy10-")).map(x=>({name:x.id,modifiedAt:x.modified_on??null})).slice(0,50)};
}
const versions = ["2025-11-25","2025-06-18","2025-03-26"];
const headers = {"Cache-Control":"no-store","X-Content-Type-Options":"nosniff"};
const json = (body,status=200) => Response.json(body,{status,headers});
const rpc = (id,result) => json({jsonrpc:"2.0",id,result});
const err = (id,code,message) => json({jsonrpc:"2.0",id,error:{code,message}});
const result = (data,isError=false) => ({content:[{type:"text",text:JSON.stringify(data)}],isError});
async function permitted(request,env){
  const secret=env.BACY_MCP_BEARER;
  const supplied=request.headers.get("Authorization")||"";
  if(typeof secret!=="string"||secret.length<32||supplied.length>1024||!supplied.startsWith("Bearer "))return false;
  const enc=new TextEncoder();
  const [a,b]=await Promise.all([crypto.subtle.digest("SHA-256",enc.encode(secret)),
    crypto.subtle.digest("SHA-256",enc.encode(supplied.slice(7)))]);
  const x=new Uint8Array(a),y=new Uint8Array(b);let difference=0;
  for(let i=0;i<x.length;i++)difference|=x[i]^y[i];
  return difference===0;
}
async function limitedBody(request){
  if(!request.body)throw Error("empty");
  const reader=request.body.getReader();const decoder=new TextDecoder();let text="",bytes=0;
  try{while(true){const {done,value}=await reader.read();if(done)break;bytes+=value.byteLength;
    if(bytes>16384){await reader.cancel();throw Error("too large");}
    text+=decoder.decode(value,{stream:true});}return JSON.parse(text+decoder.decode());}
  finally{reader.releaseLock();}
}
async function buildStatus(fetcher){
  const url="https://api.github.com/repos/"+repo+"/actions/runs?branch="+encodeURIComponent(branch)+"&per_page=1";
  const response=await fetcher(url,{headers:{"Accept":"application/vnd.github+json","User-Agent":"BACY-10-MCP"},redirect:"error",signal:AbortSignal.timeout(8000)});
  if(!response.ok)throw Error("Public GitHub status unavailable ("+response.status+")");
  const data=await response.json();const run=data.workflow_runs?.[0];
  if(!run)return {repository:repo,branch,status:"No public workflow run returned"};
  return {repository:repo,branch,id:run.id,status:run.status,conclusion:run.conclusion,
    url:run.html_url,updatedAt:run.updated_at};
}
async function gmailSubjects(fetcher,env,count){
  if(!env.BACY10_AGENT_KEY)throw Error("Gmail bridge is not configured");
  const response=await fetcher(app+"/api/public/bacy/gmail-subjects",{
    method:"POST",headers:{"Authorization":"Bearer "+env.BACY10_AGENT_KEY,"Content-Type":"application/json"},
    body:JSON.stringify({count}),redirect:"error",signal:AbortSignal.timeout(12000)});
  if(!response.ok)throw Error("Authorized Gmail bridge unavailable ("+response.status+")");
  const data=await response.json();
  if(!Array.isArray(data.emails))throw Error("Invalid Gmail response");
  return {emails:data.emails.slice(0,count).map(e=>({subject:String(e.subject??"").slice(0,200),from:String(e.from??"").slice(0,200),date:String(e.date??"").slice(0,200)}))};
}
export async function handle(request,env,fetcher=fetch){
  const path=new URL(request.url).pathname;
  if(request.method==="GET"&&path==="/health")return json({service:"bacy-shared-mcp",status:"ok",publicReadOnly:true});
  if(path!=="/mcp"&&path!=="/private-mcp"&&path!=="/owner-mcp")return json({error:"Not found"},404);
  const ownerRoute=path==="/owner-mcp";
  if(ownerRoute&&!(await ownerAuthorized(request,env)))return json({error:"Unauthorized"},401);
  const privateRoute=path==="/private-mcp";
  if(privateRoute&&!(await permitted(request,env)))return json({error:"Unauthorized"},401);
  // Reject browser-origin calls; these endpoints are for server/native MCP clients.
  if(request.headers.has("Origin"))return json({error:"Origin not allowed"},403);
  if(request.method!=="POST")return new Response(null,{status:405,headers:{...headers,Allow:"POST"}});
  if(!(request.headers.get("Content-Type")||"").toLowerCase().startsWith("application/json"))return json({error:"JSON required"},415);
  let message;try{message=await limitedBody(request);}catch{return err(null,-32700,"Invalid JSON or request too large");}
  if(!message||Array.isArray(message)||message.jsonrpc!=="2.0"||typeof message.method!=="string")return err(null,-32600,"Invalid request");
  if(!Object.hasOwn(message,"id"))return new Response(null,{status:202,headers});
  const id=message.id;
  if(typeof id!=="string"&&typeof id!=="number"&&id!==null)return err(null,-32600,"Invalid id");
  const tools=[...publicTools,...(privateRoute&&env.BACY10_AGENT_KEY?[gmailTool]:[]),...(ownerRoute&&env.BACY_CF_READ_TOKEN&&env.BACY_CF_ACCOUNT_ID?[cloudflareTool]:[])];
  switch(message.method){
    case "initialize":return rpc(id,{protocolVersion:versions.includes(message.params?.protocolVersion)?message.params.protocolVersion:versions[0],
      capabilities:{tools:{listChanged:false}},serverInfo:{name:"BACY shared gateway",version:"0.1.0"}});
    case "ping":return rpc(id,{});
    case "tools/list":return rpc(id,{tools});
    case "tools/call":{
      const name=message.params?.name,args=message.params?.arguments??{};
      if(!args||typeof args!=="object"||Array.isArray(args))return err(id,-32602,"Invalid arguments");
      if(!tools.some(t=>t.name===name))return err(id,-32602,"Unknown or unauthorized tool");
      try{
        if(name==="bacy_build_status"){
          if(Object.keys(args).length)return err(id,-32602,"No arguments expected");
          return rpc(id,result(await buildStatus(fetcher)));
        }
        if(name==="bacy_cloudflare_workers"){
          if(Object.keys(args).length)return err(id,-32602,"No arguments expected");
          return rpc(id,result(await cloudflareWorkers(fetcher,env)));
        }
        const count=args.count??3;
        if(Object.keys(args).some(k=>k!=="count")||!Number.isInteger(count)||count<1||count>10)return err(id,-32602,"Count must be 1–10");
        return rpc(id,result(await gmailSubjects(fetcher,env,count)));
      }catch(e){return rpc(id,result({error:String(e.message||"Service unavailable").slice(0,200)},true));}
    }
    default:return err(id,-32601,"Method not found");
  }
}
export default {fetch(request,env){return handle(request,env);}};
