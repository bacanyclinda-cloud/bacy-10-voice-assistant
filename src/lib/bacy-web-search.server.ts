// Read-only public web search. Only the explicit query is sent to a fixed endpoint.
export function explicitSearchQuery(text: string): string | null {
  const match = text.trim().match(/^(?:please\s+)?(?:search\s+(?:the\s+)?(?:web|internet|online)(?:\s+for)?|look\s+up)\s+(.+?)\s*$/i);
  return match?.[1]?.trim().slice(0, 350) || null;
}

function clean(s: string): string {
  return s.replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, "$1")
    .replace(/<[^>]*>/g, "").replace(/&amp;/g, "&").replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&#39;|&apos;/g, "'")
    .replace(/\s+/g, " ").trim();
}

export function parseSearchRss(xml: string) {
  const results: {title: string; url: string; summary: string}[] = [];
  for (const m of xml.matchAll(/<item\b[^>]*>([\s\S]*?)<\/item>/gi)) {
    const field = (tag: string) => clean(m[1].match(new RegExp("<" + tag + "\\b[^>]*>([\\s\\S]*?)<\\/" + tag + ">", "i"))?.[1] ?? "");
    const title = field("title").slice(0, 250);
    const url = field("link").slice(0, 2000);
    const summary = field("description").slice(0, 400);
    try {
      const parsed = new URL(url);
      if (parsed.protocol === "https:" && !parsed.username && !parsed.password && title) results.push({ title, url, summary });
    } catch { /* malformed link */ }
    if (results.length >= 5) break;
  }
  return results;
}

export async function searchPublicWeb(query: string): Promise<string> {
  const endpoint = new URL("https://www.bing.com/search");
  endpoint.searchParams.set("format","rss");
  endpoint.searchParams.set("q",query);
  try {
    const r = await fetch(endpoint, { signal: AbortSignal.timeout(10000), redirect: "error", headers: { Accept: "application/rss+xml, application/xml, text/xml" } });
    if (!r.ok || !r.body) throw new Error("Search unavailable");
    const reader = r.body.getReader();
    const decoder = new TextDecoder();
    let xml = "", size = 0;
    try {
      while (true) {
        const {done,value} = await reader.read();
        if (done) break;
        size += value.byteLength;
        if (size > 500000) throw new Error("Search response too large");
        xml += decoder.decode(value,{stream:true});
      }
      xml += decoder.decode();
    } finally { await reader.cancel().catch(()=>{}); }
    const results = parseSearchRss(xml);
    if (!results.length) return "The web search returned no readable results. I haven't verified an answer.";
    return results.map((r,i)=> (i+1)+". "+r.title+"\n"+r.summary+"\n"+r.url).join("\n\n");
  } catch { return "The web search service is unavailable. I haven't verified an answer."; }
}
