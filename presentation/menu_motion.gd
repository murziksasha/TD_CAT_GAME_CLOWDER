extends RefCounted

## Fades a hub screen in and eases its buttons on hover. Presentation only.

static func arm(host: Control) -> void:
	if host == null or host.has_meta("_menu_motion"):
		return
	host.set_meta("_menu_motion", true)
	host.visibility_changed.connect(func() -> void:
		if is_instance_valid(host) and host.visible:
			rebind(host)
			play(host)
	)
	if host.visible:
		rebind(host)
		play(host)

static func rebind(host: Control) -> void:
	if host == null:
		return
	_bind(host)

static func play(host: Control) -> void:
	if host == null:
		return
	if host.size == Vector2.ZERO:
		if not host.resized.is_connected(_play_when_sized):
			host.resized.connect(_play_when_sized.bind(host), CONNECT_ONE_SHOT)
		return
	if host.has_meta("_menu_tween") and host.get_meta("_menu_tween") is Tween:
		(host.get_meta("_menu_tween") as Tween).kill()
	host.pivot_offset = host.size * 0.5
	host.scale = Vector2(0.98, 0.98)
	host.modulate.a = 0.0
	var tw := host.create_tween()
	tw.set_parallel(true)
	tw.tween_property(host, "modulate:a", 1.0, 0.22)
	tw.tween_property(host, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	host.set_meta("_menu_tween", tw)

static func _play_when_sized(host: Control) -> void:
	if is_instance_valid(host) and host.visible:
		play(host)

static func _bind(node: Node) -> void:
	if node is BaseButton and not node.has_meta("_menu_hover"):
		node.set_meta("_menu_hover", true)
		node.mouse_entered.connect(_hover.bind(node, true))
		node.mouse_exited.connect(_hover.bind(node, false))
	for child in node.get_children():
		_bind(child)

static func _hover(button: BaseButton, entered: bool) -> void:
	if not is_instance_valid(button):
		return
	button.pivot_offset = button.size * 0.5
	if button.has_meta("_hover_tween") and button.get_meta("_hover_tween") is Tween:
		(button.get_meta("_hover_tween") as Tween).kill()
	var tw := button.create_tween()
	var target := Vector2(1.04, 1.04) if entered else Vector2.ONE
	tw.tween_property(button, "scale", target, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	button.set_meta("_hover_tween", tw)
