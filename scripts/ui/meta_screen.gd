## The Lab: spend currency earned from runs on origins, pathogens and extra
## evolution cards. Unlocks are meant to add variety, not raw power.
extends Control

var toast: Label


func _ready() -> void:
	_build()


func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()


func _build() -> void:
	_clear()
	UIKit.make_background(self, Vector2(960, 540))

	var title := UIKit.title("THE LAB", 28, UIKit.GOLD)
	UIKit.place(title, 0, 12, 960, 34)
	add_child(title)

	var currency := UIKit.title(
		"currency: %d" % int(SaveSystem.meta.get("currency", 0)), 15, UIKit.ACCENT)
	UIKit.place(currency, 0, 46, 960, 20)
	add_child(currency)

	toast = UIKit.title("", 12, UIKit.DIM)
	UIKit.place(toast, 0, 468, 960, 16)
	add_child(toast)

	var scroll := ScrollContainer.new()
	UIKit.place(scroll, 70, 74, 820, 388)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	scroll.add_child(box)

	var db := GameState.content
	if db == null:
		return

	_add_section(box, "ORIGINS", db.origins, "origins")
	_add_section(box, "PATHOGENS", db.pathogens, "pathogens")

	var meta_cards: Array = []
	for u in db.upgrades:
		if typeof(u) == TYPE_DICTIONARY and bool(u.get("meta", false)):
			meta_cards.append(u)
	_add_section(box, "EXTRA EVOLUTION CARDS", meta_cards, "upgrades")

	var back := UIKit.button("BACK TO MENU", 14)
	UIKit.place(back, 400, 494, 160, 32)
	back.pressed.connect(_on_back)
	add_child(back)

	var reset := UIKit.button("RESET SAVE", 11)
	UIKit.place(reset, 780, 494, 110, 32)
	reset.pressed.connect(_on_reset)
	add_child(reset)


func _add_section(box: VBoxContainer, heading: String, items: Array, kind: String) -> void:
	var header := UIKit.label(heading, 12, UIKit.GOLD)
	box.add_child(header)
	var line := UIKit.hsep(800, UIKit.BORDER)
	box.add_child(line)

	for item in items:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		box.add_child(_item_row(item, kind))


func _item_row(item: Dictionary, kind: String) -> Control:
	var id := str(item.get("id", ""))
	var name := str(item.get("name", id))
	var desc := str(item.get("desc", ""))
	var cost := int(item.get("cost", 100))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var text_col := VBoxContainer.new()
	text_col.add_theme_constant_override("separation", 0)
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_child(UIKit.label(name, 14, UIKit.TEXT))
	if desc != "":
		text_col.add_child(UIKit.wrapped_label(desc, 11, UIKit.DIM))
	row.add_child(text_col)

	if SaveSystem.is_unlocked(kind, id):
		var owned := UIKit.label("OWNED", 13, UIKit.ACCENT)
		owned.custom_minimum_size = Vector2(80, 0)
		owned.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		owned.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(owned)
	else:
		var buy := UIKit.button("%d" % cost, 13)
		buy.custom_minimum_size = Vector2(80, 26)
		buy.disabled = int(SaveSystem.meta.get("currency", 0)) < cost
		buy.pressed.connect(func(): _buy(kind, id, cost, name))
		row.add_child(buy)

	return row


func _buy(kind: String, id: String, cost: int, display_name: String) -> void:
	if SaveSystem.spend(cost):
		SaveSystem.unlock(kind, id)
		Sfx.fanfare()
		_build()
		toast.text = "Unlocked: " + display_name
	else:
		Sfx.sting()
		toast.text = "Not enough currency."


func _on_back() -> void:
	Sfx.click()
	GameState.goto_menu()


func _on_reset() -> void:
	SaveSystem.meta = SaveSystem.default_meta()
	SaveSystem.save_meta()
	_build()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		GameState.goto_menu()
