// BACY 10: isolated, local-only Nuance compatibility lab. Node >=20.
// No automatic sessions, no persistent recordings, no production dependencies.
import { createServer } from "node:http";
import { randomBytes } from "node:crypto";
import { pathToFileURL } from "node:url";

const API = "https://api.nuancelabs.ai";
const PORT = 38410;
const ORIGIN = "http://127.0.0.1:" + PORT;
export const MAX_SECONDS = 60;

export async function callNuance(path, key, body, fetcher = fetch) {
  if (!key || !key.startsWith("nk_")) throw new Error("NUANCE_API_KEY is missing or invalid");
  if (!["/usage", "/session-tokens"].includes(path)) throw new Error("Unsupported endpoint");
  const response = await fetcher(API + path, {
    method: body === undefined ? "GET" : "POST",
    headers: { Authorization: "Bearer " + key, "Content-Type": "application/json" },
    ...(body === undefined ? {} : { body: JSON.stringify(body) }),
    redirect: "error",
    signal: AbortSignal.timeout(15000),
  });
  if (!response.ok) throw new Error("Nuance HTTP " + response.status);
  return response.json();
}
export function hasCapacity(usage) {
  return Number.isFinite(usage.available_credits) && usage.available_credits > 0 &&
    usage.active_sessions === 0 && Number.isFinite(usage.limits?.concurrent_sessions) &&
    usage.limits.concurrent_sessions > 0;
}
export function createLab({ key, fetcher = fetch } = {}) {
  const csrf = randomBytes(32).toString("hex");
  let pending = false, lastToken = -Infinity;
  const json = (res, status, data) => {
    res.writeHead(status, { "Content-Type": "application/json", "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff" });
    res.end(JSON.stringify(data));
  };
  return createServer(async (req, res) => {
    if (req.headers.host !== "127.0.0.1:" + PORT) return json(res, 403, { error: "Local access only" });
    if (req.method === "GET" && req.url === "/") {
      res.writeHead(200, { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store", "Referrer-Policy": "no-referrer", "X-Frame-Options": "DENY" });
      return res.end(page(csrf));
    }
    if (req.method !== "POST" || req.headers.origin !== ORIGIN || req.headers["x-bacy-lab"] !== csrf)
      return json(res, 403, { error: "Local lab authorization required" });
    try {
      if (req.url === "/usage") {
        const u = await callNuance("/usage", key, undefined, fetcher);
        return json(res, 200, { available_credits: u.available_credits, active_sessions: u.active_sessions, limits: u.limits, credits: u.credits });
      }
      if (req.url !== "/token") return json(res, 404, { error: "Unknown route" });
      if (pending || Date.now() - lastToken < 90000) return json(res, 429, { error: "Wait 90 seconds between test starts" });
      pending = true;
      try {
        const u = await callNuance("/usage", key, undefined, fetcher);
        if (!hasCapacity(u)) return json(res, 409, { error: "No credits or another session is active" });
        lastToken = Date.now();
        const t = await callNuance("/session-tokens", key, { end_user_id: "bacy-local-lab", interface_setup: { video: { input: { camera: false } } } }, fetcher);
        if (typeof t.token !== "string" || !t.token.startsWith("st_")) throw new Error("Invalid session token");
        return json(res, 200, { token: t.token });
      } finally { pending = false; }
    } catch (e) { return json(res, 502, { error: e instanceof Error && /^Nuance HTTP [0-9]{3}$/.test(e.message) ? e.message : "Nuance request failed; check configuration and connection" }); }
  });
}
function page(csrf) {
  return `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>BACY 10 | Private compatibility lab</title>
<style>body{background:#111;color:#eee;font:16px system-ui;max-width:540px;margin:36px auto;padding:20px}video{width:100%;background:#000}button{padding:12px;margin:6px 4px 6px 0}pre{white-space:pre-wrap}small{color:#bbb}</style>
<h1>BACY 10 / Lab</h1><p>Temporary Nuance reference persona, not your BACY face. Microphone audio is sent to Nuance when you start. Do not share private information. Camera disabled in the client. No transcripts saved.</p>
<button id="usage">Check credits</button><button id="start">Start 60-second test</button><button id="stop" disabled>End test</button>
<video id="face" autoplay playsinline></video><audio id="voice" autoplay></audio><pre id="status">Idle. No session started.</pre><small>Use only where the developer agreement permits. No training, copying model data, or extracting proprietary assets.</small>
<script type="module">
import { createNuanceConversation } from "https://esm.sh/@nuancelabs/js-sdk@0.40.0";
const $ = id => document.getElementById(id);
const status = text => { $("status").textContent = text; };
async function request(path) {
  const r = await fetch(path, {method:"POST", headers:{"x-bacy-lab":${JSON.stringify(csrf)}}});
  const data = await r.json();
  if (!r.ok) throw Error(data.error || "Request failed");
  return data;
}
let call = null, timer = null;
function reset() { clearTimeout(timer); timer = null; call = null; $("start").disabled = false; $("stop").disabled = true; $("face").srcObject = null; $("voice").srcObject = null; }
async function stop() { const c = call; if (!c) return; try { await c.disconnect(); status("Session ended"); } catch { status("Disconnect failed; check active sessions in your Nuance dashboard."); } finally { if(call===c) reset(); } }
$("usage").onclick = async () => {try { const u = await request("/usage"); status("Available credits: "+u.available_credits+" | Active sessions: "+u.active_sessions); } catch(e) {status(e.message);} };
$("stop").onclick = stop;
$("start").onclick = async () => {
  if (call) return;
  $("start").disabled = true; $("stop").disabled = false; status("Connecting...");
  try {
    const c = createNuanceConversation({token:async()=> (await request("/token")).token, maxSessionSeconds:${MAX_SECONDS}, mediaDevices:{cameraEnabled:false}});
    call = c;
    c.onChange(event => {
      if (call!==c) return;
      if (event.type==="tracks-changed") {c.avatar.videoTrack?.attach($("face")); c.avatar.audioTrack?.attach($("voice"));}
      if (event.type==="avatar-presented") status("Ready. Say hello, then try a natural interruption.");
      if (event.type==="session-ended") {status("Session ended.");reset();}
      if (event.type==="state-changed") status("Call state: "+c.state);
    });
    timer=setTimeout(()=>void stop(), 90000);
    await c.connect();
    if(call!==c) await c.disconnect();
  } catch(e) {if(call) {try {await call.disconnect();}catch{}} reset(); status("Connection failed. Check credits, region, and microphone access.");}
};
window.addEventListener("pagehide",()=>{if(call) void call.disconnect();});
</script></html>`;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const key = process.env.NUANCE_API_KEY;
  if (!key?.startsWith("nk_")) { console.error("Set NUANCE_API_KEY in your local environment (never in Git)."); process.exitCode=1; }
  else if (process.argv.includes("--usage")) {
    try { const u=await callNuance("/usage",key); console.log(JSON.stringify({available_credits:u.available_credits,active_sessions:u.active_sessions,limits:u.limits},null,2)); }
    catch(e) { console.error(e.message); process.exitCode=1; }
  } else createLab({key}).listen(PORT,"127.0.0.1",()=>console.log("Private lab: "+ORIGIN));
}
