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
p=base/"GestureCheck.kt"
s=p.read_text()
marker='        root.postDelayed({next()},3000)'
assert s.count(marker)==1
s=s.replace(marker,'''        val editor=EditText(this)
        steps.add {
            root.removeAllViews()
            editor.hint="Search notes"
            editor.showSoftInputOnFocus=false
            editor.setSingleLine(false)
            root.addView(editor,-1,360)
            root.postDelayed({next()},800)
        }
        action("target_show") { it.contains("field") && it.contains("Search notes") }
        action("target_tap",nth=1) { editor.isFocused }
        action("voice_edit","type","Blue moon") { editor.text.toString()=="Blue moon" }
        action("voice_edit","delete_word") { editor.text.toString()=="Blue " }
        action("voice_edit","append","sky") { editor.text.toString()=="Blue sky" }
        action("voice_edit","start") { editor.selectionStart==0 }
        action("voice_edit","right") { editor.selectionStart==1 }
        action("voice_edit","end") { editor.selectionStart==8 }
        action("voice_edit","backspace") { editor.text.toString()=="Blue sk" }
        action("voice_edit","select_all") { editor.selectionStart==0 && editor.selectionEnd==7 }
        action("voice_edit","type","Green") { editor.text.toString()=="Green" }
        action("voice_edit","replace","New text") { editor.text.toString()=="New text" }
        action("voice_edit","clear") { editor.text.isEmpty() }
        steps.add {
            editor.inputType=android.text.InputType.TYPE_CLASS_TEXT or android.text.InputType.TYPE_TEXT_VARIATION_PASSWORD
            root.postDelayed({next()},600)
        }
        action("voice_edit","type","Blocked test") { editor.text.isEmpty() }
'''+marker)
p.write_text(s)
p=base/"run_fixture.sh"
p.write_text(p.read_text().replace("COMPLETE 29","COMPLETE 43").replace("{1..80}","{1..100}"))
