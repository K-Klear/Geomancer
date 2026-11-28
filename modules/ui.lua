local UI = {active = {}, text_fields = {}}
local SET = require "modules.settings"
local MOD = require "modules.models"
local G = require "modules.global"

UI.COLOUR_DEFAULT = vmath.vector4(0.35, 0.75, 0.15, 1)
UI.COLOUR_DISABLED = vmath.vector4(0.1, 0.1, 0.1, 1)
UI.COLOUR_ERROR = vmath.vector4(0.05, 0.45, 0.05, 1)
UI.COLOUR_WHITE = vmath.vector4(1)
UI.COLOUR_BLACK = vmath.vector4(0, 0, 0, 1)

UI.BUTTON_FLASH_TIME = 0.2
UI.BUTTON_PRESS_TIME = 0.05
UI.EMPTY_VECTOR = vmath.vector3()

UI.input_enabled = true

UI.current_tab = "tab_file"

UI.tab = {
	tab_file = {path = "main:/file#tab_file", state = "active", render_order = 1, buttons = {}, fields = {}},
	tab_level = {path = "main:/level#tab_level", state = false, render_order = 1, buttons = {}, fields = {}},
	tab_event = {path = "main:/event#tab_event", state = false, render_order = 1, buttons = {}, fields = {}},
	tab_beat = {path = "main:/beat#tab_beat", state = false, render_order = 1, buttons = {}, fields = {}},
	tab_geo = {path = "main:/geo#tab_geo", state = false, render_order = 1, buttons = {}, fields = {}},
	tab_meta = {path = "main:/meta#tab_meta", state = false, render_order = 1, buttons = {}, fields = {}},
	tab_rotate = {path = "main:/rotate#tab_rotate", state = true, render_order = 1, buttons = {}, fields = {}},
	tab_art = {path = "main:/art#tab_art", state = false, render_order = 1, buttons = {}, fields = {}},
	model_viewer = {path = "main:/model_viewer#model_viewer1", render_order = 2, buttons = {}, fields = {}},
	tab_options = {path = "main:/options#options", state = true, render_order = 1, buttons = {}, fields = {}}
}

local mouse_held, r_ctr_held, l_ctr_held, l_shift_held, r_shift_held

local active_slider

local hover = {}

local button_gfx = {}
button_gfx[hash("button_white")] = {
	base = "button_white",
	up = "button_white_up",
	down = "button_white_down",
	hover = "button_white_hover",
	text_offset = vmath.vector3(5, -5, 0)
}
button_gfx[hash("button_exclusive")] = {
	base = "button_exclusive",
	up = "button_exclusive_unpress",
	down = "button_exclusive_press",
	hover = "button_exclusive_press_2",
	text_offset = vmath.vector3(1, -1, 0)
}

function UI.load_template(template, tab)
	if type(template) == "table" then
		for key, val in ipairs(template) do
			UI.load_template(val, tab)
		end
		return
	end
	for key, val in ipairs(UI.tab[tab].buttons) do
		if val.template == template then
			return
		end
	end
	local node = gui.get_node(template.."/button_white")
	local text = gui.get_node(template.."/text")
	table.insert(UI.tab[tab].buttons, {template = template, node = node, text = text, gfx = gui.get_flipbook(node)})
end

function UI.load_slider(template, tab, text_fn, margin, sections, multiplier, vertical)
	margin = margin or 16
	multiplier = multiplier or 1
	UI.tab[tab].sliders = UI.tab[tab].sliders or {}

	local background = gui.get_node(template.."/background")
	local handle = gui.get_node(template.."/handle")
	local pos = gui.get_position(background)
	local scale = gui.get(background, "scale.y")
	local size = gui.get_size(background) * scale
	if vertical then
		pos.y = pos.y + size.y - margin * scale-- * 2 -- I really don't know why this is the way it is. Should be same as horizontal
	else
		pos.x = pos.x + size.x - margin * scale
	end
	local aux_node = gui.new_box_node(pos, vmath.vector3(1))
	gui.set_visible(aux_node, false)
	table.insert(UI.tab[tab].sliders, {
		template = template, background = background, handle = handle, min = gui.get_node(template.."/line"), vertical = vertical,
		max = aux_node,	margin = margin, text_fn = text_fn, text = gui.get_node(template.."/text"), sections = sections,
		multiplier = multiplier
	})
end

function UI.set_slider_value(slider_tab, tab, value, screen_coord, slider_fn)
	local min, max
	if slider_tab.vertical then
		min = gui.get_screen_position(slider_tab.min).y
		max = gui.get_screen_position(slider_tab.max).y
	else
		min = gui.get_screen_position(slider_tab.min).x
		max = gui.get_screen_position(slider_tab.max).x
	end
	local pos = gui.get_screen_position(slider_tab.handle)
	local range = max - min
	if screen_coord then
		if slider_tab.vertical then
			pos.y = math.max(min, math.min(max, screen_coord))
			value = (pos.y - min) / range
		else
			pos.x = math.max(min, math.min(max, screen_coord))
			value = (pos.x - min) / range
		end
	end
	if slider_tab.sections > 0 then
		local half_section = 0.5 / slider_tab.sections
		value = math.floor((value + half_section) * slider_tab.sections)
		value = value / slider_tab.sections
		if slider_tab.vertical then
			pos.y = (range * value) + min
		else
			pos.x = (range * value) + min
		end
	end
	gui.set_screen_position(slider_tab.handle, pos)
	gui.set_text(slider_tab.text, slider_tab.text_fn(value * slider_tab.multiplier))
	if slider_fn then slider_fn(slider_tab.template, value * slider_tab.multiplier) end
end

function UI.slider_set_properties(template, tab, props)
	for key, val in ipairs(UI.tab[tab].sliders) do
		if val.template == template then
			if val == active_slider then
				active_slider = nil
			end
			for k, v in pairs(props) do
				val[k] = v
				if k == "value" then
					val[k] = val[k] / val.multiplier
					UI.set_slider_value(val, tab, val[k])
				end
			end
			return
		end
	end
end

function UI.set_checkbox(checkbox, value)
	if value then
		gui.set_text(gui.get_node(checkbox.."/text"), "X")
	else
		gui.set_text(gui.get_node(checkbox.."/text"), "")
	end
end

function UI.load_text_field(template, char_limit, tab, validation)
	for key, val in ipairs(UI.tab[tab].fields) do
		if val.template == template then
			return
		end
	end
	table.insert(UI.tab[tab].fields, {template = template, char_limit = char_limit, node = gui.get_node(template.."/box"), text = gui.get_node(template.."/text"), validation = validation})
end

local function remove_hover(tab)
	if hover[tab] then
		local button = UI.tab[tab].buttons[hover[tab]]
		if mouse_held then
			gui.play_flipbook(button.node, button_gfx[button.gfx].up, function()
				gui.play_flipbook(button.node, button_gfx[button.gfx].base)
			end)
		else
			gui.play_flipbook(button.node, button_gfx[button.gfx].base)
		end
		gui.animate(button.text, "position", UI.EMPTY_VECTOR, go.EASING_LINEAR, UI.BUTTON_PRESS_TIME)
		hover[tab] = nil
	end
end

local active_text_field
local text_field_text = ""
local cursor_timer
local cursor_visible = false
local text_field_cursor

function UI.unload_template(tab, template)
	if template then
		if type(template) == "table" then
			for key, val in ipairs(template) do
				UI.unload_template(tab, val)
			end
			return
		else
			for key, val in ipairs(UI.tab[tab].buttons) do
				if val.template == template then
					if hover[tab] then
						if hover[tab] > key then
							hover[tab] = hover[tab] - 1
						elseif hover[tab] == key then
							remove_hover(tab)
						end
					end
					gui.play_flipbook(val.node, button_gfx[val.gfx].base)
					gui.set_position(val.text, UI.EMPTY_VECTOR)
					table.remove(UI.tab[tab].buttons, key)
					return
				end
			end
		end
	else
		for key, val in ipairs(UI.tab[tab].buttons) do
			gui.play_flipbook(val.node, button_gfx[val.gfx].base)
			gui.set_position(val.text, UI.EMPTY_VECTOR)
		end
		UI.tab[tab].buttons = {}
		UI.tab[tab].fields = {}
		hover[tab] = nil
	end
end


local function reset_cursor_timer(hide_cursor)
	if cursor_timer then
		timer.cancel(cursor_timer)
		cursor_visible = hide_cursor
		text_field_cursor()
	end
end

local function text_field_input(action_id, action)
	if action_id == hash("backspace") and (action.pressed or action.repeated) then
		if #text_field_text > 0 then
			text_field_text = string.sub(text_field_text, 1, -2)
			gui.set_text(active_text_field.text, text_field_text)
			reset_cursor_timer()
		end
	elseif action_id == hash("delete") and (action.pressed) then
		text_field_text = ""
		gui.set_text(active_text_field.text, text_field_text)
		reset_cursor_timer()
	elseif action_id == hash("text") then
		if #text_field_text + #action.text > active_text_field.char_limit and not SET.ignore_char_limit then
			return
		end
		text_field_text = text_field_text..action.text
		gui.set_text(active_text_field.text, text_field_text)
		reset_cursor_timer()
	elseif action_id == hash("paste") then
		local pasted_text
		if SET.ignore_char_limit then
			pasted_text = clipboard.paste()
		else
			pasted_text = string.sub(clipboard.paste(), 1, active_text_field.char_limit)
		end
		text_field_text = pasted_text
		gui.set_text(active_text_field.text, pasted_text)
		reset_cursor_timer()
	end
end

function text_field_cursor()
	--[[  USE THIS IF YOU GET DELETED NODE ERRORS
	if not active_text_field then
		cursor_visible = false
		if cursor_timer then
			timer.cancel(cursor_timer)
		end
		cursor_timer = nil
	else
		--]]
	cursor_visible = not cursor_visible
	if cursor_visible then
		gui.set_text(active_text_field.text, text_field_text.."|")
	else
		gui.set_text(active_text_field.text, text_field_text)
	end
	cursor_timer = timer.delay(0.5, false, text_field_cursor)
	--end
end

local function text_field_clicked(text_field)
	active_text_field = text_field
	gui.set_color(active_text_field.node, SET.colour_active_text_field)
	if UI.shift_held then
		text_field_text = ""
		active_text_field.previous_text = gui.get_text(active_text_field.text)
		gui.set_text(active_text_field.text, text_field_text)
	else
		text_field_text = gui.get_text(active_text_field.text)
		active_text_field.previous_text = text_field_text
	end
	cursor_visible = false
	text_field_cursor()
end

local function template_clicked(tab, button, fn, no_anim)
	local button_data = UI.tab[tab].buttons[button]
	if not no_anim then
		gui.play_flipbook(button_data.node, button_gfx[button_data.gfx].up)
		gui.animate(button_data.text, "position", UI.EMPTY_VECTOR, go.EASING_LINEAR, UI.BUTTON_PRESS_TIME)
	end
	fn(button_data.template, button_data.item)
	--SND.play("#beep")
end

local function shorten_number(num, char_limit)
	local length = #tostring(num)
	local diff = length - char_limit
	if diff > 0 then
		local decimal_length = length - #tostring(math.floor(num))
		if decimal_length > 0 then
			return G.round(num, math.max(decimal_length - diff - 1, 0))
		end
	end
	return num
end

local function create_list_item(tab, list_index, item)
	local list_tab = UI.tab[tab].scrolling_lists[list_index]
	local height_adjust = (item - 1) * list_tab.item_height
	local recycle = list_tab.existing_items[item]
	if list_tab.exclusive_button then
		local new
		if recycle then
			new = list_tab.exclusive_button.list[item]
		else
			new = gui.clone_tree(list_tab.exclusive_button.node)
			list_tab.exclusive_button.list[item] = new
		end
		local button_box = new[list_tab.exclusive_button.node_id]
		local pos = gui.get(list_tab.exclusive_button.node, "position.y")
		gui.set_parent(button_box, list_tab.root_node)
		gui.set(button_box, "position.y", pos - height_adjust)
		if (not list_tab.exclusive_button.enabled or list_tab.exclusive_button.enabled(item)) then
			if list_tab.exclusive_button.value_flipbook then
				gui.play_flipbook(new[list_tab.exclusive_button.text_id], list_tab.exclusive_button.value_fn(item))
			else
				gui.set_text(new[list_tab.exclusive_button.text_id], list_tab.exclusive_button.value_fn(item))
			end
			if item == list_tab.exclusive_button.selected then
				gui.play_flipbook(button_box, "button_exclusive_press_5")
			end
			if list_tab.exclusive_button.tint then
				gui.set_color(button_box, list_tab.exclusive_button.tint(item))
			end
			gui.set_enabled(button_box, true)
		else
			gui.set_enabled(button_box, false)
		end
	end
	for key, val in ipairs(list_tab.backgrounds) do
		local new
		if recycle then
			new = val.list[item]
		else
			new = gui.clone(val.node)
			val.list[item] = new
		end
		local pos = gui.get(val.node, "position.y")
		gui.set_parent(new, list_tab.root_node)
		gui.set(new, "position.y", pos - height_adjust)
		if (not val.enabled or val.enabled(item)) then
			gui.set_enabled(new, true)
			if val.tint then
				gui.set_color(new, val.tint(item))
			end
		else
			gui.set_enabled(new, false)
		end
	end
	for key, val in ipairs(list_tab.buttons) do
		local new
		if recycle then
			new = val.list[item]
			UI.unload_template(tab, val.template..item)
		else
			new = gui.clone_tree(val.node)
			val.list[item] = new
		end
		local pos = gui.get(val.node, "position.y")
		gui.set_parent(new[val.node_id], list_tab.root_node)
		gui.set(new[val.node_id], "position.y", pos - height_adjust)
		if (not val.enabled or val.enabled(item)) then
			if val.value_flipbook then
				gui.play_flipbook(new[val.text_id], val.value_fn(item))
			else
				gui.set_text(new[val.text_id], val.value_fn(item))
			end
			gui.set_enabled(new[val.node_id], true)
			if not list_tab.disabled then
				table.insert(UI.tab[tab].buttons, {template = val.template..item, node = new[val.node_id], text = new[val.text_id], item = item, stencil = list_tab.stencil_node, gfx = val.gfx})
			end
			if val.tint then
				gui.set_color(new[val.node_id], val.tint(item))
			end
		else
			gui.set_enabled(new[val.node_id], false)
		end
	end
	for key, val in ipairs(list_tab.labels) do
		local new
		if recycle then
			new = val.list[item]
		else
			new = gui.clone(val.node)
			val.list[item] = new
		end
		local pos = gui.get(val.node, "position.y")
		gui.set_parent(new, list_tab.root_node)
		gui.set(new, "position.y", pos - height_adjust)
		if (not val.enabled or val.enabled(item)) then
			if val.value_flipbook then
				gui.play_flipbook(new, val.value_fn(item))
			else
				gui.set_text(new, val.value_fn(item))
			end
			gui.set_enabled(new, true)
			if val.tint then
				gui.set_color(new, val.tint(item))
			end
		else
			gui.set_enabled(new, false)
		end
	end
	for key, val in ipairs(list_tab.fields) do
		local new
		local template = val.template..item
		if recycle then
			new = val.list[item]
			for k, v in ipairs(UI.tab[tab].fields) do
				if v.template == template then
					table.remove(UI.tab[tab].fields, k)
					break
				end
			end
		else
			new = gui.clone_tree(val.node)
			val.list[item] = new
		end
		local pos = gui.get(val.node, "position.y")
		gui.set_parent(new[val.node_id], list_tab.root_node)
		gui.set(new[val.node_id], "position.y", pos - height_adjust)
		if (not val.enabled or val.enabled(item)) then
			if val.validation.number and val.char_limit then
				gui.set_text(new[val.text_id], shorten_number(val.value_fn(item), val.char_limit))
			else
				gui.set_text(new[val.text_id], val.value_fn(item))
			end
			gui.set_enabled(new[val.node_id], true)

			table.insert(UI.tab[tab].fields, {
				template = template,
				char_limit = val.char_limit,
				node = new[val.node_id],
				text = new[val.text_id],
				validation = val.validation,
				item = item,
				stencil = list_tab.stencil_node
			})
			if val.tint then
				gui.set_color(new[val.node_id], val.tint(item))
			end
		else
			UI.unload_template(tab, val.template..item)
			gui.set_enabled(new[val.node_id], false)
		end
	end
	list_tab.existing_items[item] = true
end

local function delete_list_item(tab, list_index, item)
	local list_tab = UI.tab[tab].scrolling_lists[list_index]
	if list_tab.exclusive_button and list_tab.exclusive_button.list[item] then
		for k, v in pairs(list_tab.exclusive_button.list[item]) do
			gui.delete_node(v)
		end
		list_tab.exclusive_button.list[item] = nil
	end
	for key, val in ipairs(list_tab.buttons) do
		if val.list[item] then
			UI.unload_template(tab, val.template..item)
			for k, v in pairs(val.list[item]) do
				gui.delete_node(v)
			end
			val.list[item] = nil
		end
	end
	for key, val in ipairs(list_tab.fields) do
		if val.list[item] then
			local temp = val.template..item
			for k, v in ipairs(UI.tab[tab].fields) do
				if v.template == temp then
					table.remove(UI.tab[tab].fields, k)
					break
				end
			end
			for k, v in pairs(val.list[item]) do
				gui.delete_node(v)
			end
			val.list[item] = nil
		end
	end
	for key, val in ipairs(list_tab.labels) do
		if val.list[item] then
			gui.delete_node(val.list[item])
			val.list[item] = nil
		end
	end
	for key, val in ipairs(list_tab.backgrounds) do
		if val.list[item] then
			gui.delete_node(val.list[item])
			val.list[item] = nil
		end
	end
	list_tab.existing_items[item] = nil
end

local function set_grip_size(tab, list_index)
	local list_tab = UI.tab[tab].scrolling_lists[list_index]
	local height = list_tab.size_y - 64
	local full_height = list_tab.item_height * list_tab.item_count - 64
	local grip_size = (height / full_height) * height
	local grip_list = {"scroll_grip", "scroll_background", "scroll_up", "scroll_down"}
	if not (list_tab.item_count > list_tab.max_item_count) or (grip_size > height) then
		grip_size = height
		if list_tab.scroll_bar_visible then
			for key, val in ipairs(grip_list) do
				gui.animate(list_tab[val], "color.w", 0, gui.EASING_INOUTSINE, 0.25)
			end
			list_tab.scroll_bar_visible = false
		end
	else
		if not list_tab.scroll_bar_visible then
			for key, val in ipairs(grip_list) do
				gui.animate(list_tab[val], "color.w", 1, gui.EASING_INOUTSINE, 0.25)
			end
			list_tab.scroll_bar_visible = true
		end
	end
	if grip_size < 32 then grip_size = 32 end 
	gui.set(list_tab.scroll_grip, "position.y", -32)
	gui.set(list_tab.scroll_grip, "size.y", grip_size)
	list_tab.grip_size = grip_size
	list_tab.grip_pos_min = -32
	list_tab.grip_pos_max = -(height - grip_size + 32)
	list_tab.grip_pos_range = list_tab.grip_pos_max - list_tab.grip_pos_min
end

local function end_scrolling(tab, list_index)
	UI.tab[tab].scrolling[list_index] = nil
end

function UI.select_exclusive_button(tab, list_index, selected, no_move, fast)
	local exclusive = UI.tab[tab].scrolling_lists[list_index].exclusive_button
	if not (exclusive.selected == selected) then
		if exclusive.list[exclusive.selected] then
			gui.play_flipbook(exclusive.list[exclusive.selected][exclusive.node_id], "button_exclusive_unpress")
		end
		exclusive.selected = selected
		if exclusive.list[exclusive.selected] then
			gui.play_flipbook(exclusive.list[exclusive.selected][exclusive.node_id], "button_exclusive_press")
		end
		UI.update_list(tab, list_index)
		if not no_move then
			UI.scroll_to_item(tab, list_index, selected, fast)
		end
	end
end

function UI.update_list(tab, list_index, item_count)
	local list_tab = UI.tab[tab].scrolling_lists[list_index]
	
	item_count = item_count or list_tab.item_count
	list_tab.item_count = item_count
	list_tab.target_max = math.max(list_tab.item_count - list_tab.max_item_count + 1, 1) * list_tab.item_height
	list_tab.target_min = -list_tab.item_height
	list_tab.scroll_max = list_tab.item_height * math.max(list_tab.item_count - list_tab.max_item_count, 0)
	if list_tab.scroll_target > list_tab.scroll_max then
		list_tab.scroll_target = list_tab.scroll_max
		gui.animate(list_tab.root_node, "position.y", list_tab.scroll_max, gui.EASING_LINEAR, SET.scroll_time * 0.5, 0, function() end_scrolling(tab, list_index) end)
		if not UI.tab[tab].scrolling[list_index] then
			UI.tab[tab].scrolling[list_index] = true
		end
	end
	if list_tab.exclusive_button and (list_tab.exclusive_button.selected > item_count) then
		list_tab.exclusive_button.selected = item_count
	end

	for item in pairs(list_tab.existing_items) do
		if (item < list_tab.visible_range_min) or (item > item_count) or (item > list_tab.visible_range_max) then
			delete_list_item(tab, list_index, item)
		else
			create_list_item(tab, list_index, item)
		end
	end
	
	
	for item = list_tab.visible_range_min, list_tab.visible_range_max do
		--delete_list_item(tab, list_index, item)
		--if not (item > item_count) then
			--create_list_item(tab, list_index, item)
		--end
	end
	for item = list_tab.visible_range_min, list_tab.visible_range_max do
		--if not (item > item_count) then
		--	create_list_item(tab, list_index, item)
		--end
	end
	set_grip_size(tab, list_index)
	UI.move_list_root(tab, list_index, true)
	
	--[[
	timer.delay(0.01, false, function()  -- this is just godawful
		for item = list_tab.visible_range_min, list_tab.visible_range_max do
			if not (item > item_count) then
				create_list_item(tab, list_index, item)
			end
		end
		set_grip_size(tab, list_index)
		UI.move_list_root(tab, list_index, true)
	end)
	--]]
end

function UI.destroy_list(tab, list_index)
	UI.update_list(tab, list_index, 0)
	local full_table = UI.tab[tab].scrolling_lists[list_index]
	local items_to_delete = {"backgrounds", "exclusive_button", "labels", "buttons", "fields"}
	for item_type in pairs(items_to_delete) do
		if full_table[item_type] then
			for key, val in ipairs(full_table[item_type]) do
				for k, v in pairs(val.list) do
					gui.delete_node(v)
				end
			end
		end
	end
	gui.delete_node(full_table.root_node)
end

function UI.create_list(tab, stencil_node, item_features, list_index)
	local list_tab = {
		size_y = gui.get_size(stencil_node).y,
		root_node = gui.new_box_node(vmath.vector3(0, 0, 0), vmath.vector3(1, 1, 1)),
		backgrounds = {},
		labels = {},
		buttons = {},
		fields = {},
		scroll_target = 0,
		stencil_node = stencil_node,
		horizontal = item_features.horizontal,
		scroll_bar_visible = true,
		existing_items = {}
	}
	gui.set_parent(list_tab.root_node, stencil_node)
	gui.set_visible(list_tab.root_node, false)
	local min_y, max_y = 9999, -9999
	for key, val in ipairs(item_features) do
		if val.type == hash("background") then
			table.insert(list_tab.backgrounds, {
				node = val.node,
				list = {},
				tint = val.tint,
				enabled = val.enabled
			})
		elseif val.type == hash("exclusive_button") then
			list_tab.exclusive_button = {
				node = val.node,
				node_id = gui.get_id(val.node),
				text = val.text_node,
				text_id = gui.get_id(val.text_node),
				value_flipbook = val.value_flipbook,
				value_fn = val.value_fn,
				list = {},
				fn = val.fn,
				selected = 0,
				tint = val.tint,
				release_only = val.release_only,
				enabled = val.enabled
			}
			gui.set_enabled(val.node, false)
		elseif val.type == hash("label") then
			table.insert(list_tab.labels, {
				node = val.node,
				value_fn = val.value_fn,
				list = {},
				tint = val.tint,
				enabled = val.enabled
			})
		elseif val.type == hash("button") then
			table.insert(list_tab.buttons, {
				node = val.node,
				node_id = gui.get_id(val.node),
				text = val.text_node,
				text_id = gui.get_id(val.text_node),
				value_flipbook = val.value_flipbook,
				value_fn = val.value_fn,
				template = val.template,
				list = {},
				tint = val.tint,
				enabled = val.enabled,
				gfx = val.gfx or hash("button_white")
			})
		elseif val.type == hash("field") then
			table.insert(list_tab.fields, {
				node = val.node,
				node_id = gui.get_id(val.node),
				text = val.text_node,
				text_id = gui.get_id(val.text_node),
				value_fn = val.value_fn,
				template = val.template,
				list = {},
				tint = val.tint,
				enabled = val.enabled,
				char_limit = val.char_limit,
				validation = val.validation
			})
		end
		local size = gui.get_size(val.node)
		local pos = gui.get_position(val.node)
		local pivot = gui.get_pivot(val.node)
		if pivot == gui.PIVOT_N or pivot == gui.PIVOT_NE or pivot == gui.PIVOT_NW then
			min_y = math.min(min_y, pos.y - size.y)
			max_y = math.max(max_y, pos.y)
		elseif pivot == gui.PIVOT_CENTER or pivot == gui.PIVOT_E or pivot == gui.PIVOT_W then
			min_y = math.min(min_y, pos.y - size.y * 0.5)
			max_y = math.max(max_y, pos.y + size.y * 0.5)
		else
			min_y = math.min(min_y, pos.y + size.y)
			max_y = math.max(max_y, pos.y)
		end
		gui.set_enabled(val.node, false)
	end
	list_tab.item_height = max_y - min_y
	list_tab.max_item_count = math.floor(list_tab.size_y / list_tab.item_height)
	list_tab.size_y = list_tab.max_item_count * list_tab.item_height
	gui.set(list_tab.stencil_node, "size.y", list_tab.size_y)
	list_tab.visible_range_min = 1
	list_tab.visible_range_max = math.min(item_features.item_count, list_tab.max_item_count)
	list_tab.scroll_up = gui.get_node(item_features.scroll_prefix.."scroll_up")
	list_tab.scroll_down = gui.get_node(item_features.scroll_prefix.."scroll_down")
	list_tab.scroll_background = gui.get_node(item_features.scroll_prefix.."scroll_background")
	list_tab.scroll_grip = gui.get_node(item_features.scroll_prefix.."scroll_grip")
	local grip_list = {"scroll_grip", "scroll_background", "scroll_up", "scroll_down"}
	for key, val in ipairs(grip_list) do
		gui.set(list_tab[val], "color.w", 0)
	end

	local width = gui.get(list_tab.stencil_node, "size.x")
	gui.set_position(list_tab.scroll_down, vmath.vector3(width - 16, -(list_tab.size_y - 16), 0))
	gui.set_position(list_tab.scroll_up, vmath.vector3(width - 16, -16, 0))
	gui.set_position(list_tab.scroll_background, vmath.vector3(width - 16, -32, 0))
	gui.set_position(list_tab.scroll_grip, vmath.vector3(width - 16, -48, 0))
	gui.set(list_tab.scroll_background, "size.y", list_tab.size_y - 64)
	list_tab.scroll_grip_position = -48	
	UI.tab[tab].scrolling_lists = UI.tab[tab].scrolling_lists or {}
	UI.tab[tab].scrolling = UI.tab[tab].scrolling or {}
	list_index = list_index or #UI.tab[tab].scrolling_lists + 1
	UI.tab[tab].scrolling_lists[list_index] = list_tab
	UI.update_list(tab, list_index, item_features.item_count)
	return list_index
end

function UI.move_list_root(tab, list_index, adjust_grip)
	local list_tab = UI.tab[tab].scrolling_lists[list_index]
	local root_height = gui.get(list_tab.root_node, "position.y")
	local item_height_half = list_tab.item_height * 0.5
	local range_min = math.max(1, math.floor((root_height - item_height_half) / list_tab.item_height))
	local range_max = math.min(list_tab.item_count, math.floor((root_height - item_height_half + (list_tab.max_item_count + 2) * list_tab.item_height) / list_tab.item_height))
	for item = list_tab.visible_range_min, list_tab.visible_range_max do
		if item > range_max or item < range_min then
			delete_list_item(tab, list_index, item)
		end
	end
	for item = range_min, range_max do
		if not list_tab.existing_items[item] then
			create_list_item(tab, list_index, item)
		end
	end
	list_tab.visible_range_min = range_min
	list_tab.visible_range_max = range_max
	if adjust_grip and list_tab.scroll_max > 0 then
		local pos_ratio = root_height / list_tab.scroll_max
		local target_y = list_tab.grip_pos_min + list_tab.grip_pos_range * pos_ratio
		target_y = math.min(math.max(list_tab.grip_pos_max, target_y), list_tab.grip_pos_min)
		gui.set(list_tab.scroll_grip, "position.y", target_y)
		list_tab.scroll_grip_position = target_y
	end
end

function UI.scroll_to_item(tab, list_index, item, fast)
	local time_mult = 1
	if fast then time_mult = 0.75 end
	local list_tab = UI.tab[tab].scrolling_lists[list_index]
	if item == 0 then
		gui.set(list_tab.root_node, "position.y", 0)
		UI.tab[tab].scrolling[list_index] = nil
		list_tab.scroll_target = 0
	else
		list_tab.scroll_target = math.max(math.min((item - 1) * list_tab.item_height, list_tab.scroll_max), 0)
		gui.animate(list_tab.root_node, "position.y", list_tab.scroll_target, gui.EASING_LINEAR, SET.scroll_time * time_mult, 0, function() end_scrolling(tab, list_index) end)
		if not UI.tab[tab].scrolling[list_index] then
			UI.tab[tab].scrolling[list_index] = true
		end
	end
end

function UI.disable_list(tab, list_index)
	local list_tab = UI.tab[tab].scrolling_lists[list_index]
	list_tab.disabled = true
	local templates_to_unload = {}
	for key, val in ipairs(list_tab.buttons) do
		for item in pairs(val.list) do
			table.insert(templates_to_unload, val.template..item)
		end
	end
	UI.unload_template(tab, templates_to_unload)
end

function UI.enable_list(tab, list_index)
	local list_tab = UI.tab[tab].scrolling_lists[list_index]
	UI.disable_list(tab, list_index)
	if not list_tab.disabled then return end
	list_tab.disabled = nil
	for key, val in ipairs(list_tab.buttons) do
		for item, v in pairs(val.list) do
			table.insert(UI.tab[tab].buttons, {template = val.template..item, node = v[val.node_id], text = v[val.text_id], item = item, stencil = list_tab.stencil_node, gfx = val.gfx})
		end
	end
end

local function exit_text_field(text_field_fn)
	if active_text_field then
		timer.cancel(cursor_timer)
		cursor_visible = false
		gui.set_color(active_text_field.node, vmath.vector4(1, 1, 1, 1))
		if text_field_fn then
			local valid = active_text_field.validation
			local rounded_text
			if valid then
				if valid.number or valid.integer then
					local f = loadstring("return "..text_field_text)
					if f then
						local env = math
						setfenv(f, env)
						local err, output = pcall(f)
						if err then
							text_field_text = output
						end
					end
					text_field_text = tonumber(text_field_text)
					if text_field_text then
						if math.abs(text_field_text) == 1/0 then
							text_field_text = 0
						end
						if valid.integer then
							text_field_text = math.floor(text_field_text)
						end
						if valid.max then
							text_field_text = math.min(text_field_text, valid.max(active_text_field.item))
						end
						if valid.min then
							text_field_text = math.max(text_field_text, valid.min(active_text_field.item))
						end
					else
						text_field_text = valid.default(active_text_field.item)
					end
					if active_text_field.char_limit then	-- auto-rounding
						rounded_text = shorten_number(text_field_text, active_text_field.char_limit)
					end
				elseif valid.hex then
					local dec = tonumber("0x"..text_field_text)
					if not (dec and dec < 16777216 and dec >= 0) or #text_field_text < 6 then
						text_field_text = valid.default(active_text_field.item)
					end
				elseif valid.text then
					if valid.not_empty then
						if text_field_text == "" then
							text_field_text = valid.default()
						end
					end
					if valid.json_safe then
						--gsub or soemthing i duuno
					end
				end
			end
			gui.set_text(active_text_field.text, rounded_text or text_field_text)
			text_field_fn(active_text_field.template, text_field_text, active_text_field.item)
		else
			gui.set_text(active_text_field.text, active_text_field.previous_text)
		end
		active_text_field.previous_text = nil
		active_text_field = nil
	end
end

function UI.on_input(tab, action_id, action, button_fn, text_field_fn, suppress_text_fields, slider_fn)
	mouse_held = action.pressed or (mouse_held and not action.released)
	if action_id == hash("lctrl") then
		l_ctr_held = not action.released
		UI.ctrl_held = r_ctr_held or l_ctr_held
		return
	elseif action_id == hash("rctrl") then
		r_ctr_held = not action.released
		UI.ctrl_held = r_ctr_held or l_ctr_held
		return
	elseif action_id == hash("rshift") then
		r_shift_held = not action.released
		UI.shift_held = r_shift_held or l_shift_held
		return
	elseif action_id == hash("lshift") then
		l_shift_held = not action.released
		UI.shift_held = r_shift_held or l_shift_held
		return
	elseif action_id == hash("v") then
		if action.pressed and UI.ctrl_held then
			action_id = hash("paste")
		else
			return
		end
	elseif action_id == hash("c") then
		if action.pressed and UI.ctrl_held then
			action_id = hash("copy")
		else
			return
		end
	end
	if MOD.is_dragged or MOD.cursor_locked then
		return
	end
	if action.pressed and action_id == hash("escape") then
			if active_text_field then
				exit_text_field()
			else
				button_fn("escape")
			end
		return
	end
	if (action.pressed or action.repeated) then
		if action_id == hash("arrow_left") then
			button_fn("arrow_left")
			return
		elseif action_id == hash("arrow_right") then
			button_fn("arrow_right")
			return
		end
	end
	if UI.tab[tab].sliders then
		if action.x then
			if active_slider then
				if action_id == hash("touch") and action.released then
					active_slider = nil
					return
				end
				local coord = action.screen_x
				if active_slider.vertical then
					coord = action.screen_y
				end
				UI.set_slider_value(active_slider, tab, false, coord, slider_fn)
				return
			else
				if action_id == hash("touch") and action.pressed then
					for key, slider_tab in ipairs(UI.tab[tab].sliders) do
						if (not slider_tab.disabled) and gui.pick_node(slider_tab.background, action.x, action.y) then
							active_slider = slider_tab
							local coord = action.screen_x
							if active_slider.vertical then
								coord = action.screen_y
							end
							UI.set_slider_value(active_slider, tab, false, coord, slider_fn)
						end
					end
				end
			end
		end
	end
	if active_text_field and not suppress_text_fields then
		if action.pressed and (action_id == hash("touch") or action_id == hash("enter") or action_id == hash("tab")) then
			if action_id == hash("tab") then
				local field_index
				for key, val in ipairs(UI.tab[tab].fields) do
					if active_text_field.template == val.template then
						field_index = key
					end
				end
				if not field_index then
					return
				end
				if (l_shift_held or r_shift_held) then
					field_index = field_index - 1
					if field_index < 1 then
						field_index = #UI.tab[tab].fields
					end
				else
					field_index = field_index + 1
					if field_index > #UI.tab[tab].fields then
						field_index = 1
					end
				end
				exit_text_field(text_field_fn)
				timer.delay(0.015, false, function() -- this is just godawful
					text_field_clicked(UI.tab[tab].fields[field_index])
				end)
			else
				exit_text_field(text_field_fn)
			end
		elseif action_id == hash("copy") then
			reset_cursor_timer(true)
			clipboard.copy(gui.get_text(active_text_field.text))
		elseif action_id == hash("paste") then
			text_field_input(hash("paste"))
		else
			text_field_input(action_id, action)
		end
		return
	end
	if action_id == hash("enter") and action.pressed then
		button_fn("enter")
		return
	end
	if UI.tab[tab].scrolling_lists then
		for key, list_tab in ipairs(UI.tab[tab].scrolling_lists) do
			if not list_tab.disabled then
				if action.x and gui.pick_node(list_tab.stencil_node, action.x, action.y) then
					if action_id == hash("scroll_down") then
						if action.value > 0 then
							list_tab.scroll_target = math.min(list_tab.scroll_target + SET.scroll_speed, list_tab.target_max)
							gui.animate(list_tab.root_node, "position.y", list_tab.scroll_target, gui.EASING_LINEAR, SET.scroll_time, 0, function() end_scrolling(tab, key) end)
							if not UI.tab[tab].scrolling[key] then
								UI.tab[tab].scrolling[key] = true
							end
						else
							local root_pos = gui.get(list_tab.root_node, "position.y")
							list_tab.scroll_target = math.min(root_pos + (list_tab.scroll_target - root_pos) * 0.6, list_tab.scroll_max)--list_tab.target_max)
							gui.animate(list_tab.root_node, "position.y", list_tab.scroll_target, gui.EASING_OUTSINE, SET.scroll_time * .5, 0, function() end_scrolling(tab, key) end)
						end
						return
					elseif action_id == hash("scroll_up") then
						if action.value > 0 then
							list_tab.scroll_target = math.max(list_tab.scroll_target - SET.scroll_speed, list_tab.target_min)
							gui.animate(list_tab.root_node, "position.y", list_tab.scroll_target, gui.EASING_LINEAR, SET.scroll_time, 0, function() end_scrolling(tab, key) end)
							if not UI.tab[tab].scrolling[key] then
								UI.tab[tab].scrolling[key] = true
							end
						else
							local root_pos = gui.get(list_tab.root_node, "position.y")
							list_tab.scroll_target = math.max(root_pos + (list_tab.scroll_target - root_pos) * 0.6, 0)
							gui.animate(list_tab.root_node, "position.y", list_tab.scroll_target, gui.EASING_OUTSINE, SET.scroll_time * 0.5, 0, function() end_scrolling(tab, key) end)
						end
						return
					elseif gui.pick_node(list_tab.scroll_grip, action.x, action.y) then
						if action_id == hash("touch") and not action.released then
							UI.tab[tab].scrolling_grip_held = key
						end
					elseif action.pressed and gui.pick_node(list_tab.scroll_background, action.x, action.y) then
						local pos = gui.get_screen_position(list_tab.scroll_grip)
						local page_height = (list_tab.max_item_count - 1) * list_tab.item_height
						if list_tab.horizontal then
							if action.x < pos.x then
								page_height = -page_height
							end
							list_tab.scroll_target = math.min(math.max(list_tab.scroll_target + page_height, 0), list_tab.scroll_max)
							gui.animate(list_tab.root_node, "position.y", list_tab.scroll_target, gui.EASING_LINEAR, SET.scroll_time * 0.7, 0, function() end_scrolling(tab, key) end)
							if not UI.tab[tab].scrolling[key] then
								UI.tab[tab].scrolling[key] = true
							end
						else
							if action.y > pos.y then
								page_height = -page_height
							end
							list_tab.scroll_target = math.min(math.max(list_tab.scroll_target + page_height, 0), list_tab.scroll_max)
							gui.animate(list_tab.root_node, "position.y", list_tab.scroll_target, gui.EASING_LINEAR, SET.scroll_time * 0.7, 0, function() end_scrolling(tab, key) end)
							if not UI.tab[tab].scrolling[key] then
								UI.tab[tab].scrolling[key] = true
							end
						end
					elseif action_id == hash("touch") and not (UI.tab[tab].scrolling_grip_held) then
						local press_or_repeat = action.pressed or action.repeated
						if press_or_repeat and gui.pick_node(list_tab.scroll_up, action.x, action.y) then
							list_tab.scroll_target = math.max(list_tab.scroll_target - list_tab.item_height, 0)
							gui.animate(list_tab.root_node, "position.y", list_tab.scroll_target, gui.EASING_LINEAR, SET.scroll_time * 0.5, 0, function() end_scrolling(tab, key) end)
							gui.play_flipbook(list_tab.scroll_up, "scrollbar_button_press")
							if not UI.tab[tab].scrolling[key] then
								UI.tab[tab].scrolling[key] = true
							end
						elseif press_or_repeat and gui.pick_node(list_tab.scroll_down, action.x, action.y) then
							list_tab.scroll_target = math.min(list_tab.scroll_target + list_tab.item_height, list_tab.scroll_max)
							gui.animate(list_tab.root_node, "position.y", list_tab.scroll_target, gui.EASING_LINEAR, SET.scroll_time * 0.5, 0, function() end_scrolling(tab, key) end)
							gui.play_flipbook(list_tab.scroll_down, "scrollbar_button_press")
							if not UI.tab[tab].scrolling[key] then
								UI.tab[tab].scrolling[key] = true
							end
						elseif list_tab.exclusive_button then
							if (list_tab.exclusive_button.release_only and action.released) or (not list_tab.exclusive_button.release_only and press_or_repeat) then
								for item, button in pairs(list_tab.exclusive_button.list) do
									if gui.pick_node(button[list_tab.exclusive_button.node_id], action.x, action.y) then
										if not (item == list_tab.exclusive_button.selected) or list_tab.exclusive_button.release_only then
											local node_id = list_tab.exclusive_button.node_id
											if list_tab.exclusive_button.list[list_tab.exclusive_button.selected] then
												gui.play_flipbook(list_tab.exclusive_button.list[list_tab.exclusive_button.selected][node_id], "button_exclusive_unpress")
											end
											list_tab.exclusive_button.selected = item
											gui.play_flipbook(button[node_id], "button_exclusive_press")
											list_tab.exclusive_button.fn(key, item)
										end
										break
									end
								end
							end
						end
					end
				end
				if UI.tab[tab].scrolling_grip_held == key and (not action_id) and not (list_tab.grip_pos_range == 0) then
					gui.cancel_animations(list_tab.root_node, "position.y")
					if list_tab.horizontal then
						list_tab.scroll_grip_position = list_tab.scroll_grip_position - action.dx
					else
						list_tab.scroll_grip_position = list_tab.scroll_grip_position + action.dy
					end
					local target_y = math.min(math.max(list_tab.grip_pos_max, list_tab.scroll_grip_position), list_tab.grip_pos_min)
					gui.set(list_tab.scroll_grip, "position.y", target_y)
					local target_ratio = 1 - ((list_tab.grip_pos_max - target_y) / list_tab.grip_pos_range)
					target_y = target_ratio * list_tab.scroll_max
					gui.set(list_tab.root_node, "position.y", target_y)
					list_tab.scroll_target = target_y
					UI.move_list_root(tab, key)
				end
			end
		end
	end
	if action_id == hash("touch") then
		if action.released then
			if UI.tab[tab].scrolling_grip_held then
				local list_tab = UI.tab[tab].scrolling_lists[UI.tab[tab].scrolling_grip_held]
				list_tab.scroll_grip_position = gui.get(list_tab.scroll_grip, "position.y")
				UI.tab[tab].scrolling_grip_held = nil
			else
				for key, val in ipairs(UI.tab[tab].buttons) do
					if gui.pick_node(val.node, action.x, action.y) then
						if not val.stencil or gui.pick_node(val.stencil, action.x, action.y) then
							template_clicked(tab, key, button_fn)
							break
						end
					end
				end
				if not suppress_text_fields then
					for key, val in ipairs(UI.tab[tab].fields) do
						if gui.pick_node(val.node, action.x, action.y) then
							if not val.stencil or gui.pick_node(val.stencil, action.x, action.y) then
								text_field_clicked(val)
							end
						end
					end
				end
			end
		elseif action.pressed then
			for key, val in ipairs(UI.tab[tab].buttons) do
				if gui.pick_node(val.node, action.x, action.y) then
					gui.play_flipbook(val.node, button_gfx[val.gfx].down)
					gui.set_position(val.text, UI.EMPTY_VECTOR)
					gui.animate(val.text, "position", button_gfx[val.gfx].text_offset, go.EASING_LINEAR, UI.BUTTON_PRESS_TIME)
					break
				end
			end
		elseif action.repeated and not (UI.tab[tab].scrolling_grip_held) then
			for key, val in ipairs(UI.tab[tab].buttons) do
				if gui.pick_node(val.node, action.x, action.y) then
					--template_clicked(tab, key, button_fn, true) -- this is causing the issue with buttons getting triggered when moused over while held.
					break
				end
			end
		end
	elseif not action_id and not (UI.tab[tab].scrolling_grip_held) then
		local new_hover
		for key, val in ipairs(UI.tab[tab].buttons) do
			local error = pcall(gui.pick_node, val.node, action.x, action.y)
			if not error then
				print("not finding "..val.item)
			elseif gui.pick_node(val.node, action.x, action.y) then
				new_hover = key
				break
			end
		end
		if new_hover then
			if not (hover[tab] == new_hover) then
				--SND.play("#hover")
				remove_hover(tab)
				hover[tab] = new_hover
				local button_data = UI.tab[tab].buttons[hover[tab]]
				if mouse_held then
					gui.play_flipbook(button_data.node, button_gfx[button_data.gfx].down)
					gui.animate(button_data.text, "position", button_gfx[button_data.gfx].text_offset, go.EASING_LINEAR, UI.BUTTON_PRESS_TIME)
				else
					gui.play_flipbook(button_data.node, button_gfx[button_data.gfx].hover)
				end
			end
		else
			remove_hover(tab)
		end
	end
end

local DIALOG = {}


function DIALOG.setup(dialog_name)
	UI.tab[dialog_name] = {buttons = {}, fields = {}, path = msg.url("#"), dialog_open = false}
	msg.post("#", hash("disable"))
end

function DIALOG.open(tab, dialog_name, data)
	exit_text_field()
	msg.post(UI.tab[dialog_name].path, hash("show"), data)
	UI.tab[dialog_name].render_order = UI.tab[tab].render_order + 1
	UI.tab[dialog_name].parent_name = tab
	msg.post("#", hash("release_input_focus"))
	UI.tab[tab].child_dialog = dialog_name
end

function DIALOG.show(DIALOG_DATA, parent)
	exit_text_field()
	gui.set_render_order(DIALOG_DATA.render_order)
	DIALOG_DATA.parent_tab = parent
	msg.post("#", hash("acquire_input_focus"))
	msg.post("#", hash("enable"))
	DIALOG_DATA.dialog_open = true
end

function DIALOG.close(DIALOG_NAME, data)
	exit_text_field()
	msg.post("#", hash("disable"))
	msg.post("#", hash("release_input_focus"))
	UI.tab[DIALOG_NAME].dialog_open = false
	data = data or {}
	data.dialog = DIALOG_NAME
	msg.post(UI.tab[DIALOG_NAME].parent_tab, hash("dialog_closed"), data)
	local parent = UI.tab[DIALOG_NAME].parent_name
	UI.tab[parent].child_dialog = nil
end

function DIALOG.hide(DIALOG_NAME)
	exit_text_field()
	local dialog_path = UI.tab[DIALOG_NAME].path
	msg.post(dialog_path, hash("disable"))
	msg.post(dialog_path, hash("release_input_focus"))
	UI.tab[DIALOG_NAME].dialog_open = false
	if UI.tab[DIALOG_NAME].child_dialog then
		DIALOG.close_all(DIALOG_NAME)
	end
end

function DIALOG.close_all(TAB_NAME)
	exit_text_field()
	if UI.tab[TAB_NAME].child_dialog then
		DIALOG.hide(UI.tab[TAB_NAME].child_dialog)
		UI.tab[TAB_NAME].child_dialog = nil
	end
end

UI.DIALOG = DIALOG

return UI