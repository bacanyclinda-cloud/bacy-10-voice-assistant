"""Add assertions only to the disposable native Android test fixture."""
from pathlib import Path
base=Path(__file__).parent.parent/"gestures"
p=base/"GestureCheck.kt"
s=p.read_text()
marker='        var y=0'
assert s.count(marker)==1
s=s.replace(marker,'''        fun listed(reply:String): Boolean {
            if (!reply.startsWith("{")) return false
            val data=org.json.JSONObject(reply)
            val items=data.getJSONArray("targets")
            return items.length()==5 && !reply.contains("Send message") && items.getJSONObject(3).getString("kind")=="panel"
        }
        action("target_show") { listed(it) && org.json.JSONObject(it).getBoolean("numbers_visible") }
        action("target_hide") { it=="Numbers hidden." }
        action("target_tap",nth=2) { it.contains("current view") && tapped=="second" }
        action("target_scan") { listed(it) && !org.json.JSONObject(it).getBoolean("numbers_visible") }
        action("target_show") { listed(it) }
        action("target_point",nth=2) { listed(it) && tapped=="second" }
        action("target_tap",nth=2) { tapped=="first" }
        action("target_show") { listed(it) }
        steps.add { (root.getChildAt(0) as Button).text="Places changed";root.postDelayed({next()},600) }
        action("target_tap",nth=3) { it.contains("changed",true) && tapped=="first" }
        action("target_show") { listed(it) }
        action("target_scroll","down",nth=4) { pane.scrollY>0 && strip.scrollX==0 }
        steps.add { pane.scrollTo(0,0); root.postDelayed({next()},600) }
        action("target_show") { listed(it) }
        action("target_scroll","right",nth=5) { strip.scrollX>0 && pane.scrollY==0 }
        steps.add { strip.scrollTo(0,0); root.postDelayed({next()},600) }
'''+marker)
p.write_text(s)
p=base/"run_fixture.sh"
p.write_text(p.read_text().replace("COMPLETE 16","COMPLETE 29").replace("{1..50}","{1..80}"))
