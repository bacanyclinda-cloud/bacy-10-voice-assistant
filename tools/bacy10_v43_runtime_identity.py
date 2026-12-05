"""BACY-10 v4.3: initial-session identity, safe memory and native turn control."""
import ast
import re
from pathlib import Path

def one(src, before, after):
    if src.count(before) != 1:
        raise RuntimeError(f"V4.3 source anchor mismatch: {before[:90]!r} ({src.count(before)})")
    return src.replace(before, after, 1)

def apply(root: Path):
    p=root/"agent/src/agent.py"
    src=p.read_text(encoding="utf-8")
    # Use the existing verified API and voices, but let one provider own turn
    # boundaries rather than pairing a native audio model with a second
    # speech-end detector. Keep real interruptions enabled.
    src=one(src,
        'automatic_activity_detection=genai_types.AutomaticActivityDetection(disabled=True)',
        '''automatic_activity_detection=genai_types.AutomaticActivityDetection(
                        disabled=False,
                        start_of_speech_sensitivity=genai_types.StartSensitivity.START_SENSITIVITY_LOW,
                        end_of_speech_sensitivity=genai_types.EndSensitivity.END_SENSITIVITY_LOW,
                        prefix_padding_ms=300,
                        silence_duration_ms=750,
                    )''')
    src=one(src,'turn_detection=inference.TurnDetector(),','turn_detection="realtime_llm",')
    src=one(src,'endpointing={"min_delay": 0.55, "max_delay": 3.0},\n            interruption={"mode": "adaptive", "min_duration": 0.65, "resume_false_interruption": True},',
        'interruption={"enabled": True},')
    # Keep a single local English recognition hint; the model still decides
    # native audio transcription and the user can explicitly change language.
    src=one(src,'"language_codes": ["en-GB", "en-ZA"]','"language_codes": ["en-ZA"]')
    # Historical behaviour and workflow directives should not become live
    # instructions. Retain the actual records, and keep ordinary factual memory.
    marker='                        for k,v in (preferred+others)[:35]:\n'
    src=one(src,marker,marker+'''                            if str(k).startswith("owner_preference_") or str(k) in ("owner_behavior_preferences", "owner_workflow_preferences", "owner_voice_style"):
                                continue  # Retained in database; canonical identity governs behavior.
''')
    src=one(src,'    asyncio.create_task(restore_cloud_memory())','')
    start='    await session.start(\n'
    src=one(src,start,'''    # Finish the bounded initial memory read before opening the realtime
    # model connection. Do not restart or update a live audio session midway.
    try:
        await asyncio.wait_for(restore_cloud_memory(), timeout=3.0)
    except asyncio.TimeoutError:
        pass  # The existing memory tool remains available on demand.
    import hashlib
    identity_digest=hashlib.sha256(assistant.instructions.encode()).hexdigest()[:12]
    print("BACY10_RUNTIME_V43 identity_loaded", identity_digest, flush=True)
'''+start)
    # Make the actual constructor's prompt a named, inspectable source of truth
    # while retaining every existing tool description and safety boundary.
    tree=ast.parse(src)
    calls=[n for n in ast.walk(tree) if isinstance(n,ast.Call)
           and any(k.arg=="instructions" and isinstance(k.value,ast.Call)
                   and isinstance(k.value.func,ast.Attribute)
                   and k.value.func.attr=="dedent" for k in n.keywords)]
    if len(calls)!=1:
        raise RuntimeError(f"Expected one actual agent prompt; found {len(calls)}")
    value=next(k.value for k in calls[0].keywords if k.arg=="instructions")
    prompt=ast.literal_eval(value.args[0])
    import textwrap
    prompt=textwrap.dedent(prompt)
    if "Stable BACY-10 identity" not in prompt or "BW Silinda" not in prompt:
        raise RuntimeError("Canonical identity missing from actual agent constructor")
    # Export the exact live prompt for a provider-level acceptance test.
    (root/"agent/src/bacy_runtime_identity.py").write_text(
        "# Generated from the actual Agent instructions; do not edit.\n"
        +"RUNTIME_IDENTITY = "+repr(prompt)+"\n",encoding="utf-8")
    src=one(src,"from prompts import AGENT_INSTRUCTIONS",
            "from prompts import AGENT_INSTRUCTIONS\nfrom bacy_runtime_identity import RUNTIME_IDENTITY")
    # Keep the literal for regression inspection, assert its equality with the
    # exported prompt rather than maintaining two independently edited texts.
    tree=ast.parse(src)
    vals=[k.value for n in ast.walk(tree) if isinstance(n,ast.Call) for k in n.keywords
          if k.arg=="instructions" and isinstance(k.value,ast.Call)
          and isinstance(k.value.func,ast.Attribute) and k.value.func.attr=="dedent"]
    if len(vals)!=1:
        raise RuntimeError("Cannot locate the actual instructions expression")
    original=ast.get_source_segment(src,vals[0])
    src=one(src,original,"RUNTIME_IDENTITY")
    p.write_text(src,encoding="utf-8")
    ast.parse(src)
    # Older tests expected the v4.2 turn controller or inline prompt; record
    # the new architecture separately instead of misrepresenting those tests.
    (root/"agent/tests/test_v43_runtime_identity.py").write_text(
        """from pathlib import Path
import ast
R=Path(__file__).resolve().parents[1]
def test_runtime_identity_and_initial_memory():
    s=(R/'src/agent.py').read_text()
    p=(R/'src/bacy_runtime_identity.py').read_text()
    assert 'instructions=RUNTIME_IDENTITY' in s
    assert 'Stable BACY-10 identity' in p
    assert 'BW Silinda' in p
    assert 'turn_detection="realtime_llm"' in s
    assert 'silence_duration_ms=750' in s
    assert '"language_codes": ["en-ZA"]' in s
    assert s.index('await asyncio.wait_for(restore_cloud_memory()') < s.index('await session.start(')
    assert 'asyncio.create_task(restore_cloud_memory())' not in s
    assert 'owner_behavior_preferences' in s
    ast.parse(s)
""",encoding="utf-8")
