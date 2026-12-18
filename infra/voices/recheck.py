"""One tiny generation per public voice on one existing project. Never send owner content."""
import asyncio, aiohttp, json, logging, os
from pathlib import Path
from livekit.agents import inference, APIConnectOptions
logging.disable(logging.CRITICAL)
async def main():
    rows=json.loads(Path(__file__).with_name('candidates.json').read_text())
    assert len(rows)<=900
    slot=int(os.environ['SLOT'])
    opts=APIConnectOptions(max_retry=0,timeout=6)
    limit=asyncio.Semaphore(1)
    denied=asyncio.Event()
    async with aiohttp.ClientSession() as http:
        async def one(i,row):
            async with limit:
                if denied.is_set():return
                engine=None
                try:
                    engine=inference.TTS(model=row['model'],voice=row['id'],language="en",sample_rate=24000,
                        http_session=http,conn_options=opts,disable_system_default_fallback=True)
                    frames=0
                    loud=False
                    async with asyncio.timeout(12),engine.synthesize('Good morning.',conn_options=opts) as stream:
                        async for chunk in stream:
                            frames+=chunk.frame.samples_per_channel
                            if not loud: loud=any(abs(v)>100 for v in chunk.frame.data)
                    result='ok' if loud and frames>1000 else 'silent'
                except Exception as e:
                    result=type(e).__name__+str(getattr(e,'status_code',''))
                    if any(s in str(e).lower() for s in ['insufficient credit','quota exceeded','insufficient balance','payment required']):
                        denied.set()
                        result='quota'
                finally:
                    if engine: await engine.aclose()
                print('PROBE',i,result,flush=True)
                await asyncio.sleep(1.8)
        await asyncio.gather(*(one(i,r) for i,r in enumerate(rows) if i%4==slot-1 and i in [57,84,599,603,607,611,615,619,623,627,631,635,639,643,647,648,651,652,655,656,659,660,705,736,740,744,748,752,756,760,764,786,790,793,794,797,798,801,802,805,806,809,813,817,821,825,829]))
    if denied.is_set():raise RuntimeError('No remaining allowance')
asyncio.run(main())
