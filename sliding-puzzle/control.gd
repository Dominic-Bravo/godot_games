extends Control

@onready var grid_container = $PuzzleGrid

const GRID_SIZE = 3
const SPACING = 10 
const MARGIN_PADDING = 40 
const SWIPE_THRESHOLD = 30 
const NUDGE_AMOUNT = 8.0 
const TILE_FONT_SIZE = 36 # <--- ADJUST THIS NUMBER TO MAKE THE NUMBERS LARGER OR SMALLER

var grid = [] 
var winning_order = []
var is_animating = false
var selected_tile: Button = null

# Dynamic responsive dimensions
var calculated_tile_size: Vector2 = Vector2(100, 100)
var touch_start_pos: Vector2 = Vector2.ZERO

# --- GAME STATS & SHUFFLE STATES ---
var move_count: int = 0
var time_elapsed: float = 0.0
var game_active: bool = false
var is_shuffling_live: bool = false
var shuffle_status_text: String = ""

# Track original tile colors so we can restore them when deselected
var tile_colors = {}

func _ready():
	setup_grid()
	animate_shuffle_live()
	
	get_tree().root.size_changed.connect(_on_window_resized)

func _process(delta: float):
	if game_active:
		time_elapsed += delta
		queue_redraw()

func _draw():
	var default_font = ThemeDB.fallback_font
	var default_font_size = ThemeDB.fallback_font_size
	var text_pos = Vector2(size.x / 2, MARGIN_PADDING / 2 + 15)
	
	var stats_text = ""
	var display_color = Color.WHITE
	
	if is_shuffling_live:
		stats_text = shuffle_status_text
		display_color = Color("#ffc107") 
	elif game_active:
		var minutes = int(time_elapsed) / 60
		var seconds = int(time_elapsed) % 60
		var time_string = "%02d:%02d" % [minutes, seconds]
		stats_text = "Moves: %d   •   Time: %s" % [move_count, time_string]
		display_color = Color("#f8f9fa") 
		
	# 1. DROP SHADOW TEXT
	var shadow_pos = text_pos + Vector2(2, 2)
	draw_string(default_font, shadow_pos, stats_text, HORIZONTAL_ALIGNMENT_CENTER, -1, default_font_size * 1.3, Color(0, 0, 0, 0.4))
	
	# 2. MAIN TEXT
	draw_string(default_font, text_pos, stats_text, HORIZONTAL_ALIGNMENT_CENTER, -1, default_font_size * 1.3, display_color)
	
	# 3. CLEAN BOUNDING FRAME
	var total_puzzle_width = (GRID_SIZE * calculated_tile_size.x) + (SPACING * (GRID_SIZE - 1))
	var offset_x = (grid_container.size.x - total_puzzle_width) / 2
	var offset_y = (grid_container.size.y - total_puzzle_width) / 2
	
	var frame_rect = Rect2(Vector2(offset_x - 8, offset_y - 8), Vector2(total_puzzle_width + 16, total_puzzle_width + 16))
	draw_rect(frame_rect, Color(1, 1, 1, 0.08), false, 2.0)

func setup_grid():
	grid.clear()
	winning_order.clear()
	selected_tile = null
	tile_colors.clear()
	
	for child in grid_container.get_children():
		child.queue_free()
			
	recalculate_tile_dimensions()
			
	# 1. Numbered Tiles
	for i in range((GRID_SIZE * GRID_SIZE) - 1):
		var button = Button.new()
		button.text = str(i + 1)
		
		# APPLY LARGER THEME FONT OVERRIDE HERE
		button.add_theme_font_size_override("font_size", TILE_FONT_SIZE)
		
		# GENERATE LOW-CONTRAST PASTEL COLOR (Using HSL values)
		var pastel_color = Color.from_ok_hsl(randf(), 0.35, 0.6)
		button.modulate = pastel_color
		tile_colors[button] = pastel_color 
		
		button.pressed.connect(_on_tile_pressed.bind(button))
		button.gui_input.connect(_on_tile_gui_input.bind(button))
		
		grid_container.add_child(button)
		grid.append(button)
		winning_order.append(button)
		
	# 2. Invisible Empty Space
	var empty_button = Button.new()
	empty_button.text = ""
	empty_button.modulate.a = 0.0 
	
	empty_button.pressed.connect(_on_empty_space_pressed.bind(empty_button))
	grid_container.add_child(empty_button)
	grid.append(empty_button)
	winning_order.append(empty_button)
	
	update_grid_layout()

func recalculate_tile_dimensions():
	var available_width = max(100, grid_container.size.x - (MARGIN_PADDING * 2))
	var available_height = max(100, grid_container.size.y - (MARGIN_PADDING * 2))
	
	var puzzle_area_side = min(available_width, available_height)
	var total_spacing = SPACING * (GRID_SIZE - 1)
	var available_pixel_space = puzzle_area_side - total_spacing
	
	var side_length = max(40, available_pixel_space / GRID_SIZE)
	calculated_tile_size = Vector2(side_length, side_length)

func update_grid_layout():
	for i in range(grid.size()):
		var node = grid[i]
		if node != null:
			node.custom_minimum_size = calculated_tile_size
			node.size = calculated_tile_size
			node.position = calculate_position(i)

func calculate_position(index: int) -> Vector2:
	var col = index % GRID_SIZE
	var row = index / GRID_SIZE
	var total_puzzle_width = (GRID_SIZE * calculated_tile_size.x) + (SPACING * (GRID_SIZE - 1))
	var offset_x = (grid_container.size.x - total_puzzle_width) / 2
	var offset_y = (grid_container.size.y - total_puzzle_width) / 2
	return Vector2(offset_x + (col * (calculated_tile_size.x + SPACING)), offset_y + (row * (calculated_tile_size.y + SPACING)))

func _on_window_resized():
	await get_tree().process_frame
	recalculate_tile_dimensions()
	if not is_animating:
		update_grid_layout()

# --- ASYNC LIVE SHUFFLE SYSTEM ---
func animate_shuffle_live():
	game_active = false
	is_shuffling_live = true
	
	var total_shuffle_steps = 45 
	
	for step in range(total_shuffle_steps):
		shuffle_status_text = "🎲 Scrambling Puzzle... (%d/%d)" % [step + 1, total_shuffle_steps]
		queue_redraw()
		
		var empty_idx = -1
		for k in range(grid.size()):
			if grid[k].text == "":
				empty_idx = k
				break
				
		var valid_neighbor_indices = []
		for j in range(grid.size()):
			if grid[j].text != "" and is_adjacent(j, empty_idx):
				valid_neighbor_indices.append(j)
				
		if valid_neighbor_indices.size() > 0:
			var random_tile_idx = valid_neighbor_indices[randi() % valid_neighbor_indices.size()]
			slide_tile_logic(random_tile_idx, empty_idx, 0.05)
			await get_tree().create_timer(0.06).timeout
			
	move_count = 0
	time_elapsed = 0.0
	is_shuffling_live = false
	game_active = true
	queue_redraw()

# --- MOBILE SWIPE DETECTION ---
func _on_tile_gui_input(event: InputEvent, button: Button):
	if is_animating or is_shuffling_live:
		return

	if event is InputEventMouseButton:
		if event.pressed:
			touch_start_pos = event.position
		else:
			var touch_end_pos = event.position
			var swipe_vector = touch_end_pos - touch_start_pos
			
			if swipe_vector.length() >= SWIPE_THRESHOLD:
				handle_swipe(button, swipe_vector)

func handle_swipe(button: Button, swipe_vector: Vector2):
	var tile_index = grid.find(button)
	var empty_index = -1
	for i in range(grid.size()):
		if grid[i].text == "":
			empty_index = i
			break
	
	var t_col = tile_index % GRID_SIZE
	var t_row = tile_index / GRID_SIZE
	var e_col = empty_index % GRID_SIZE
	var e_row = empty_index / GRID_SIZE
	
	if abs(swipe_vector.x) > abs(swipe_vector.y):
		if swipe_vector.x > 0 and e_col == t_col + 1 and t_row == e_row:
			slide_tile(tile_index, empty_index)
		elif swipe_vector.x < 0 and e_col == t_col - 1 and t_row == e_row:
			slide_tile(tile_index, empty_index)
	else:
		if swipe_vector.y > 0 and e_row == t_row + 1 and t_col == e_col:
			slide_tile(tile_index, empty_index)
		elif swipe_vector.y < 0 and e_row == t_row - 1 and t_col == e_col:
			slide_tile(tile_index, empty_index)
	
	clear_selection()

# --- CLICK CONTROLS ---
func _on_tile_pressed(pressed_button: Button):
	if is_animating or is_shuffling_live:
		return
	if selected_tile == pressed_button:
		clear_selection()
		return
		
	clear_selection()
	selected_tile = pressed_button
	selected_tile.modulate = tile_colors[selected_tile].blend(Color(0, 1, 1, 0.8))

func clear_selection():
	if selected_tile != null:
		selected_tile.modulate = tile_colors[selected_tile]
		selected_tile = null

func _on_empty_space_pressed(empty_node: Button):
	if is_animating or is_shuffling_live or selected_tile == null:
		return
		
	var tile_index = grid.find(selected_tile)
	var empty_index = grid.find(empty_node)
	
	if is_adjacent(tile_index, empty_index):
		slide_tile(tile_index, empty_index)
	
	clear_selection()

func is_adjacent(idx1: int, idx2: int) -> bool:
	var dist_x = abs((idx1 % GRID_SIZE) - (idx2 % GRID_SIZE))
	var dist_y = abs((idx1 / GRID_SIZE) - (idx2 / GRID_SIZE))
	return (dist_x == 1 and dist_y == 0) or (dist_x == 0 and dist_y == 1)

func slide_tile(tile_idx: int, empty_idx: int):
	move_count += 1
	slide_tile_logic(tile_idx, empty_idx, 0.15)

func slide_tile_logic(tile_idx: int, empty_idx: int, slide_duration: float):
	var tile_node = grid[tile_idx]
	var empty_node = grid[empty_idx]
	
	grid[empty_idx] = tile_node
	grid[tile_idx] = empty_node
	
	var current_starting_pos = calculate_position(tile_idx)
	var target_tile_pos = calculate_position(empty_idx)
	var target_empty_pos = calculate_position(tile_idx)
	
	is_animating = true
	var direction_vector = (target_tile_pos - current_starting_pos).normalized()
	var nudge_pos = current_starting_pos - (direction_vector * NUDGE_AMOUNT)
	
	var tween = create_tween()
	empty_node.position = target_empty_pos
	
	tween.tween_property(tile_node, "position", nudge_pos, slide_duration * 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(tile_node, "position", target_tile_pos, slide_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	
	tween.finished.connect(func():
		is_animating = false
		if not is_shuffling_live:
			check_win_condition()
	)

func check_win_condition():
	for i in range(grid.size()):
		if grid[i] != winning_order[i]:
			return 
			
	game_active = false 
	var minutes = int(time_elapsed) / 60
	var seconds = int(time_elapsed) % 60
	
	var dialog = AcceptDialog.new()
	dialog.dialog_text = "🎉 Puzzle Solved!\nTotal Moves: %d\nTime Taken: %02d:%02d" % [move_count, minutes, seconds]
	dialog.title = "Winner!"
	add_child(dialog)
	dialog.popup_centered()
	dialog.confirmed.connect(func(): 
		animate_shuffle_live()
		dialog.queue_free()
	)
