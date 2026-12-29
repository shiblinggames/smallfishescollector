class_name Pad
extends RefCounted
## A CONTROLLER IN HAND (Kong, 2026-12-29: controller players saw keyboard
## keys). The last thing pressed decides: a pad button or a stick pushed, and
## every prompt names the pad's buttons; a key or a click, and they are keys
## again. Main hears every input and tells the prompts (group "pad_hints",
## each with pad_changed()). A fight's buttons are FIGHT, read by BattleStageDeck.

static var on: bool = false

## The pad's button for a key at sea (Main._bind).
const WORDS: Dictionary = { "Space": "A", "Enter": "A", "Esc": "B", "E": "Y", "M": "View", "I": "X", "Q": "LB", "N": "RB" }
const NAMES: Dictionary = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_BACK: "View",
}
## A fight's buttons, by the deck's open menu ("" is the row itself).
const FIGHT: Dictionary = {
	"": { JOY_BUTTON_A: KEY_F, JOY_BUTTON_X: KEY_R, JOY_BUTTON_B: KEY_D, JOY_BUTTON_Y: KEY_S, JOY_BUTTON_LEFT_SHOULDER: KEY_B, JOY_BUTTON_RIGHT_SHOULDER: KEY_TAB, JOY_BUTTON_BACK: KEY_X },
	"fire": { JOY_BUTTON_A: KEY_F, JOY_BUTTON_X: KEY_V, JOY_BUTTON_Y: KEY_M, JOY_BUTTON_B: KEY_ESCAPE, JOY_BUTTON_RIGHT_SHOULDER: KEY_TAB },
	"special": { JOY_BUTTON_A: KEY_1, JOY_BUTTON_X: KEY_2, JOY_BUTTON_B: KEY_ESCAPE },
	"surgery": { JOY_BUTTON_A: KEY_1, JOY_BUTTON_X: KEY_2, JOY_BUTTON_Y: KEY_3, JOY_BUTTON_RIGHT_SHOULDER: KEY_4, JOY_BUTTON_B: KEY_ESCAPE },
}


## The word for a key as a prompt should show it now.
static func word(key: String) -> String:
	return str(WORDS.get(key, key)) if on else key


## A fight's key ("F", "Esc", "1") as its pad button's name, "" for none.
static func fight_word(menu: String, key: String) -> String:
	var code: int = KEY_ESCAPE if key == "Esc" else OS.find_keycode_from_string(key)
	var map: Dictionary = FIGHT.get(menu, {})
	for b: int in map:
		if map[b] == code:
			return NAMES[b]
	return ""


## Nothing is picked on the screen under `root`, and the pad was pressed: pick
## its last button (the one the screen ends on), so the D-pad and A have
## somewhere to start. With no button there, A is Space: it skips what Space
## skips (title cards, a summons). True when the press was used.
static func reach(e: InputEvent, root: Node) -> bool:
	if not (e is InputEventJoypadButton) or not e.is_pressed():
		return false
	var b: JoyButton = (e as InputEventJoypadButton).button_index
	if not b in [JOY_BUTTON_A, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		return false
	var owner: Control = root.get_viewport().gui_get_focus_owner()
	if owner != null and owner.is_visible_in_tree():
		return false
	var seen: Rect2 = root.get_viewport().get_visible_rect()
	var list: Array = root.find_children("*", "BaseButton", true, false)
	list.reverse()
	for n: Node in list:
		var bt: BaseButton = n
		if bt.focus_mode == Control.FOCUS_ALL and not bt.disabled and bt.is_visible_in_tree() and seen.has_point(bt.get_global_rect().get_center()):
			bt.grab_focus()
			return true
	if b != JOY_BUTTON_A:
		return false
	var k: InputEventKey = InputEventKey.new()
	k.keycode = KEY_SPACE
	k.pressed = true
	k.set_meta("from_pad", true)
	Input.parse_input_event(k)
	return true


## Every input, from Main: which hand the player is using.
static func heard(e: InputEvent, tree: SceneTree) -> void:
	if e.has_meta("from_pad"):
		return
	var was: bool = on
	if (e is InputEventJoypadButton and e.is_pressed()) or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.5):
		on = true
	elif (e is InputEventKey or e is InputEventMouseButton) and e.is_pressed():
		on = false
	if on != was:
		tree.call_group("pad_hints", "pad_changed")
