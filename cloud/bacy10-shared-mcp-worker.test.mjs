import test from 'node:test';
import assert from 'node:assert/strict';
import {handle} from './bacy10-shared-mcp-worker.mjs';

function request(path,method,params={},auth){
  return new Request('https://example.invalid'+path,{method:'POST',
    headers:{'Content-Type':'application/json',...(auth?{Authorization:auth}:{})},
    body:JSON.stringify({jsonrpc:'2.0',id:1,method,params})});
}
test('public discovery never exposes Gmail even when configured',async()=>{
  const res=await handle(request('/mcp','tools/list'),{BACY10_AGENT_KEY:'test-fixture'});
  const body=await res.json();
  assert.deepEqual(body.result.tools.map(t=>t.name),['bacy_build_status']);
});
test('private gateway is denied without separate authorisation',async()=>{
  const res=await handle(request('/private-mcp','tools/list'),{});
  assert.equal(res.status,401);
});
test('public route cannot call private Gmail',async()=>{
  const res=await handle(request('/mcp','tools/call',{name:'bacy_gmail_subjects',arguments:{count:3}}),{
    BACY10_AGENT_KEY:'test-fixture'
  },()=>{throw Error('Unexpected network request');});
  assert.equal((await res.json()).error.code,-32602);
});
test('real build tool returns only approved public fields',async()=>{
  const response=await handle(request('/mcp','tools/call',{name:'bacy_build_status',arguments:{}}),{},async(url)=>{
    assert.equal(new URL(url).hostname,'api.github.com');
    return Response.json({workflow_runs:[{id:123,status:'completed',conclusion:'success',
      html_url:'https://github.com/example/run/123',updated_at:'2026-12-08',unrelated:'not returned'}]});
  });
  const body=await response.json();
  const result=JSON.parse(body.result.content[0].text);
  assert.equal(result.status,'completed');
  assert.equal(result.unrelated,undefined);
});
test('invalid tool input is rejected',async()=>{
  const response=await handle(request('/mcp','tools/call',{name:'bacy_build_status',arguments:{url:'https://example.invalid'}}),{});
  assert.equal((await response.json()).error.code,-32602);
});
