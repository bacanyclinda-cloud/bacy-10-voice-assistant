        private fun editField(mode:String,text:String):String {
            val root=allowedRoot() ?:return unavailable()
            val field=root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT) ?:return "Tap a text field first."
            if(!field.refresh() || !field.isFocused || !field.isVisibleToUser || !field.isEditable ||
                !field.isEnabled || field.isPassword || field.packageName!=root.packageName)
                return "Select a visible editable field."
            if(text.length>1000) return "Dictate 1000 characters or fewer at a time."
            val value=if(Build.VERSION.SDK_INT>=26 && field.isShowingHintText) "" else field.text?.toString().orEmpty()
            val size=value.length
            val left=minOf(field.textSelectionStart,field.textSelectionEnd)
            val right=maxOf(field.textSelectionStart,field.textSelectionEnd)
            if(size>0 && (left !in 0..size || right !in 0..size) &&
               mode !in listOf("start","end","select_all","replace","clear","append")) return "Position the cursor first."
            val start=left.coerceIn(0,size)
            val end=right.coerceIn(0,size)
            fun select(a:Int,b:Int=a):Boolean {
                val args=android.os.Bundle().apply {
                    putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_START_INT,a)
                    putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_END_INT,b)
                }
                return field.performAction(AccessibilityNodeInfo.ACTION_SET_SELECTION,args)
            }
            val selection=when(mode) {
                "start" -> select(0)
                "end" -> select(size)
                "select_all" -> select(0,size)
                "left" -> select(if(start>0 && start==end) java.lang.Character.offsetByCodePoints(value,start,-1) else start)
                "right" -> select(if(end<size && start==end) java.lang.Character.offsetByCodePoints(value,end,1) else end)
                else -> null
            }
            if(selection!=null) return if(selection) "Cursor or selection updated." else "This app declined cursor control."
            if(mode in listOf("type","append","replace") && text.isEmpty()) return "Specify the exact text."
            var from=start
            var to=end
            var insert=""
            when(mode) {
                "type" -> insert=text
                "append" -> { from=size; to=size; insert=text }
                "replace" -> { from=0; to=size; insert=text }
                "clear" -> { from=0; to=size }
                "space" -> insert=" "
                "newline" -> {
                    if(!field.isMultiLine) return "This field does not support a new line."
                    insert="\n"
                }
                "backspace" -> if(start==end && start>0) from=java.lang.Character.offsetByCodePoints(value,start,-1)
                "delete_word" -> if(start==end && start>0) {
                    while(from>0 && value[from-1].isWhitespace()) from--
                    while(from>0 && !value[from-1].isWhitespace()) from--
                }
                else -> return "Specify an edit."
            }
            val updated=value.replaceRange(from,to,insert)
            if(updated==value) return "No text change needed."
            if(field.actionList.none { it.id==AccessibilityNodeInfo.ACTION_SET_TEXT }) return "This field does not allow edits."
            val args=android.os.Bundle().apply {
                putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,updated)
            }
            if(!field.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT,args)) return "The app declined text entry."
            if(!field.refresh() || field.text?.toString().orEmpty()!=updated)
                return "Edit requested. Check the field before trying again."
            select(from+insert.length)
            return "Text updated. Nothing submitted."
        }
