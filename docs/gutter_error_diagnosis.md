# Diagnosis: `Index p_gutter = -1 is out of bounds ((int)gutters.size() = 4)` in TextEdit

## Summary

The error is **not caused by project GDScript/scenes**. None of the project's scripts or scenes call any
`TextEdit`/`CodeEdit` line-gutter API with an invalid gutter index (verified by searching the whole project
for `gutter`, `set_line_gutter*`, `set_gutter*`, `add_gutter`, etc.). The only gutter-related project code
is in `addons/dialogue_manager/components/code_edit.gd`, which uses valid indices only:

```gdscript
add_gutter(0)
set_gutter_type(0, TextEdit.GUTTER_TYPE_ICON)
set_line_gutter_icon(line_number, 0, get_theme_icon("StatusError", "EditorIcons"))
```

The real cause is a **Godot 4.8-stable engine bug** in the editor's ScriptTextEditor (safe-lines gutter
coloring), tracked upstream as [godotengine/godot#124489](https://github.com/godotengine/godot/issues/124489).

## Where the error comes from

The message is produced by the engine's bounds assertion inside:

```cpp
// scene/gui/text_edit.cpp (4.8-stable), ~line 7687
void TextEdit::set_line_gutter_item_color(int p_line, int p_gutter, const Color &p_color) {
	ERR_FAIL_INDEX(p_line, text.size());
	ERR_FAIL_INDEX(p_gutter, (int)gutters.size());   // <-- line 7689
	...
}
```

So `p_gutter == -1` was passed to `TextEdit::set_line_gutter_item_color()`. In the user's log the failing
line is `scene/gui/text_edit.cpp:7689`, i.e. exactly this check.

## The caller (editor, not the project)

In `editor/script/script_text_editor.cpp` (4.8-stable), `ScriptTextEditor::_update_errors()` contains:

```cpp
	bool highlight_safe = EDITOR_GET("text_editor/appearance/gutters/highlight_type_safe_lines");
	bool last_is_safe = false;
	CodeEdit *te = code_editor->get_text_editor();

	for (int i = 0; i < te->get_line_count(); i++) {
		if (highlight_safe) {
			if (safe_lines.has(i + 1)) {
				te->set_line_gutter_item_color(i, line_number_gutter, safe_line_number_color);
				last_is_safe = true;
			} else if (last_is_safe && (te->is_in_comment(i) != -1 || te->get_line(i).strip_edges().is_empty())) {
				te->set_line_gutter_item_color(i, line_number_gutter, safe_line_number_color);
			} else {
				te->set_line_gutter_item_color(i, line_number_gutter, default_line_number_color);
				last_is_safe = false;
			}
		} else {
			te->set_line_gutter_item_color(i, 1, default_line_number_color);
		}
	}
```

`line_number_gutter` is a member of `ScriptTextEditor` declared in `editor/script/script_text_editor.h`
(line ~89) as `int line_number_gutter = -1;`. It is only assigned a real gutter index in
`ScriptTextEditor::_update_gutter_indexes()` (line ~1737: `line_number_gutter = i;`), which runs from
`enable_editor()` -> `_enable_code_editor()`. For every script tab that is **not** the current tab,
`enable_editor()` is never called, so `line_number_gutter` stays `-1` there.

`ScriptTextEditor::_update_errors()` is called (unconditionally) from `ScriptTextEditor::_validate_script()`
(line ~968), and `_validate_script()` is reachable without any readiness gate from:

* the `validate_script` signal (connected in `TextEditorBase`'s constructor without a check), emitted by
  `CodeTextEditor::_text_changed_idle_timeout()` ~2 seconds (`text_editor/completion/idle_parse_delay`)
  after **any text change in a script tab's buffer**;
* `ScriptTextEditor::_warning_clicked()`;
* the `NOTIFICATION_TRANSLATION_CHANGED` case (which checks only `is_ready() && is_visible_in_tree()`).

So for each non-current script tab that gets its buffer changed (e.g. by the editor's on-save reformatting
before Play / Save All: `trim_final_newlines`, `convert_indent`, trailing-whitespace trim), the editor calls
`_update_errors()` on that tab too, and for every line of that tab's code the invalid gutter index `-1`
is passed to `CodeEdit::set_line_gutter_item_color()` -> `TextEdit::set_line_gutter_item_color()`.
Since the loop continues, the error is printed **once per line** of the affected script — matching the
"repeats 6 times" symptom (the affected tab had 6 lines).

`gutters.size() = 4` is expected: the editor's script-editor `CodeEdit` has 4 gutters (main gutter,
line-number gutter, fold gutter, connection gutter inserted by `ScriptTextEditor`).

## Trigger chain (typical repro)

```
EditorRunBar::_run_scene()                 (Play / Cmd+R)
  -> EditorNode::try_autosave()           (run/auto_save/save_before_running, default on)
  -> save_editor_external_data()
  -> ScriptEditorPlugin::save_external_data()
  -> ScriptEditor::save_all_scripts()
  -> _auto_format_text() for every open script tab
     -> trim_final_newlines() / convert_indent() / trailing-whitespace trim
        -> TextEdit::_text_changed()
           -> CodeTextEditor idle parse timer (2.0 s)
              -> "validate_script" signal (unguarded)
                 -> ScriptTextEditor::_validate_script()  (for every open tab)
                    -> _update_errors()
                       -> set_line_gutter_item_color(i, line_number_gutter = -1, ...)
                          -> ERROR: scene/gui/text_edit.cpp:7689 - Index p_gutter = -1 is out of bounds
```

This is a general engine bug: it happens in any project with more than one script tab open and at least one
non-current tab whose buffer gets rewritten.

## Upstream references

* [#124489](https://github.com/godotengine/godot/issues/124489) — "Script editor: 'Index p_gutter = -1 is out of bounds' error spam from safe-lines gutter coloring" (filed 2026-10-15, still open; master still unguarded)
* [#124551](https://github.com/godotengine/godot/pull/124551) — "Clean up ScriptTextEditor lazy loading", claims to fix #124489 (not merged)
* Older duplicates of the same symptom: [#58075](https://github.com/godotengine/godot/issues/58075) (4.0.alpha), [#86856](https://github.com/godotengine/godot/issues/86856), [#91441](https://github.com/godotengine/godot/issues/91441), [#81135](https://github.com/godotengine/godot/issues/81135) / PR [#84907](https://github.com/godotengine/godot/pull/84907) (4.3, partially fixed there)

## Suggested engine fix

Guard the safe-lines coloring block in `ScriptTextEditor::_update_errors()` so it only runs when the
gutter index has actually been computed (i.e. the editor is enabled for this tab):

```diff
 	for (const KeyValue<String, List<EditorLanguage::ScriptError>> &KV : depended_errors) {
 		...
 	}
 
-	bool highlight_safe = EDITOR_GET("text_editor/appearance/gutters/highlight_type_safe_lines");
-	bool last_is_safe = false;
-	CodeEdit *te = code_editor->get_text_editor();
-
-	for (int i = 0; i < te->get_line_count(); i++) {
-		if (highlight_safe) {
-			if (safe_lines.has(i + 1)) {
-				te->set_line_gutter_item_color(i, line_number_gutter, safe_line_number_color);
-				last_is_safe = true;
-			} else if (last_is_safe && (te->is_in_comment(i) != -1 || te->get_line(i).strip_edges().is_empty())) {
-				te->set_line_gutter_item_color(i, line_number_gutter, safe_line_number_color);
-			} else {
-				te->set_line_gutter_item_color(i, line_number_gutter, default_line_number_color);
-				last_is_safe = false;
-			}
-		} else {
-			te->set_line_gutter_item_color(i, 1, default_line_number_color);
-		}
-	}
+	if (editor_enabled && line_number_gutter >= 0) {
+		bool highlight_safe = EDITOR_GET("text_editor/appearance/gutters/highlight_type_safe_lines");
+		bool last_is_safe = false;
+		CodeEdit *te = code_editor->get_text_editor();
+
+		for (int i = 0; i < te->get_line_count(); i++) {
+			if (highlight_safe) {
+				if (safe_lines.has(i + 1)) {
+					te->set_line_gutter_item_color(i, line_number_gutter, safe_line_number_color);
+					last_is_safe = true;
+				} else if (last_is_safe && (te->is_in_comment(i) != -1 || te->get_line(i).strip_edges().is_empty())) {
+					te->set_line_gutter_item_color(i, line_number_gutter, safe_line_number_color);
+				} else {
+					te->set_line_gutter_item_color(i, line_number_gutter, default_line_number_color);
+					last_is_safe = false;
+				}
+			} else {
+				te->set_line_gutter_item_color(i, 1, default_line_number_color);
+			}
+		}
+	}
```

(Longer term: represent `line_number_gutter` as `std::optional<int>` or add a `gutter_indexes_ready` flag so
no caller can pass a magic `-1`.)

## Workarounds (project side)

Since the engine 4.8-stable binary cannot be patched here, the error can be avoided by not letting a
non-current script tab's buffer change while it is open, e.g.:

* Before pressing Play / Save All, close all script tabs except the current one, or
* Disable the editor behaviors that rewrite files on save: *Editor > Editor Settings > Text Editor >
  Behavior > Convert Indent on Save* (off), *Trim Trailing Whitespace on Save* (off) and
  *Trim Final Newlines* (off), or
* Disable the safe-lines gutter item coloring: *Editor > Editor Settings > Text Editor > Appearance >
  Gutter > Highlight Type: Safe Lines* (uncheck). With safe lines unhighlighted, `_update_errors()`
  takes the `else` branch, which uses the valid gutter index `1`, so the invalid `-1` is never passed.

Note: none of these changes are required for the game itself; the error is editor noise only (the editor
and the project keep working).
