import {describe,it,expect} from "vitest";
import {explicitSearchQuery,parseSearchRss} from "../lib/bacy-web-search.server";
describe("explicit public search",()=>{
  it("does not treat a greeting or quoted command as a search",()=>{
    expect(explicitSearchQuery("Hi")).toBeNull();
    expect(explicitSearchQuery("What does search the web mean?")).toBeNull();
    expect(explicitSearchQuery("Please search the web for Johannesburg weather")).toBe("Johannesburg weather");
  });
  it("parses actual source titles and rejects non-HTTPS links",()=>{
    const xml='<rss><item><title>Example</title><link>https://example.org/a</link><description>Details &amp; facts</description></item><item><title>Bad</title><link>javascript:alert(1)</link></item></rss>';
    expect(parseSearchRss(xml)).toEqual([{title:"Example",url:"https://example.org/a",summary:"Details & facts"}]);
  });
});
