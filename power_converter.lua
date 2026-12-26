--------------------------------------------------
-- Copyright (C) 2022-2026 DustyBagel aka Bob64 --
-- See license.txt for details.                 --
--------------------------------------------------

--------------------------------------------------
--       Technic Elepower Power Convertert      --
--------------------------------------------------

local debug_mode = false

local function dump_info(meta)
	local variables = {
		"LV_EU_input", "LV_EU_supply", "LV_EU_demand",
		"inrush", "usage", "output", "storage"
	}
	local text = ""
	for index in ipairs(variables) do
		local string = variables[index]
		text = text .. "\n" .. string .. " = " .. meta:get_int(string)
	end
	core.chat_send_all(text)
end

local function update_networks(pos)
	ele.clear_networks(pos)
	-- Technic doesn't expose its clear_networks(pos) function
	-- but we can work arond it like this:
	core.registered_nodes["technic:mv_cable"].on_construct(pos)
end

local function set_infotext(pos, meta)
	local on = meta:get_int("on")
	local mode = meta:get_int("mode")
	local capacity = ele.helpers.get_node_property(meta, pos, "capacity")
	local storage = ele.helpers.get_node_property(meta, pos, "storage")
	local draw_rate = meta:get_int("draw_rate")

	local text = "Specialized Converter"
	if on == 1 then
		if mode == 1 then
			-- Technic -> Elepower
			local has_network = meta:get_string("network_id")
			if has_network then
				text = text.." Active"
			else
				text = test.." has no network"
			end
		else
			-- Technic <- Elepower
			if storage < draw_rate then
				text = text.." Out of Power"
			else
				text = text.." Active"
			end
		end
	else
		text = text.." Off"
	end

	text = text .. "\n" .. ele.capacity_text(capacity, storage)
	meta:set_string("infotext", text)
	if debug_mode then
		dump_info(meta)
	end
end

local function get_formspec(pos, meta)
	core.chat_send_all("meta after: "..dump(meta:to_table()))
	local on = meta:get_int("on")
	local mode = meta:get_int("mode")
	local draw_rate = meta:get_int("draw_rate")

	core.chat_send_all("on = "..on.." mode = "..mode.." draw_rate = "..draw_rate)

	local units = ""
	local mode_text = ""
	if mode == 1 then
		units = "(EUs)"
		mode_text = "Technic to Elepower"
	else
		units = "(EpUs)"
		mode_text = "Elepower to Technic"
	end

	local texture = ""
	if on == 1 then
		texture = "on_icon.png"
	else
		texture = "off_icon.png"
	end

	--TODO: Consider adding tooltips.
	local formspec = "formspec_version[9]"..
		"size[5,4.25]"..
		"field[0.25,0.5;4.5,1.0;draw_rate;Draw Rate "..units..";"..tostring(draw_rate).."]"..
		"button[0.25,1.75;4.5,1.0;set_mode;"..mode_text.."]"..
		"button[0.25,3.0;3.25,1.0;set_draw;Set Draw Rate]"..
		"image_button[3.75,3.0;1.0,1.0;"..texture..";on_off_switch;]"
	
	meta:set_string("formspec", formspec)
end

local common = {
	description = "A power converter for the two power systems.",
	tiles = {
		"converter_top.png",
		"converter_side.png",
		"converter_bottom.png",
	},
	paramtype2 = "facedir",
	is_ground_content = false,
	connected_sides = {
		"left", "right"
	},
	ele_capacity = 8000,
	ele_inrush = 0,
	ele_usage = 0,
	ele_output = 0,
	ele_no_automatic_ports = true,
	on_construct = function(pos)
		local meta = core.get_meta(pos)
		local mode = meta:get_int("mode")
		local capacity = ele.helpers.get_node_property(meta, pos, "capacity")

		meta:set_int("on", 0)
		meta:set_int("mode", 1)
		meta:set_int("draw_rate", capacity * 0.5)
		meta:set_int("inrush", 0)
		meta:set_int("usage", 0)
		meta:set_int("storage", 0)
		meta:set_int("output", 0)
		meta:set_int("LV_EU_supply", 0)
		meta:set_int("LV_EU_demand", 0)
		meta:set_int("tech_tick", 0)

		set_infotext(pos, meta)
		get_formspec(pos, meta)
	end,
	on_receive_fields = function(pos, formname, fields, sender)
		local meta = core.get_meta(pos)
		core.chat_send_all("Recieved: "..dump(fields))

		if fields.on_off_switch then
			local on = meta:get_int("on")
			if on == 1 then
				on = 0
			else
				on = 1
			end
			core.chat_send_all("on = "..on)
			meta:set_int("on", on)
			update_networks(pos)
		end

		if fields.set_draw or fields.draw_rate then
			-- This turns fields.draw_rate into a number and rounds it
			-- to the nearest whole number.
			local rate_num = math.floor(tonumber(fields.draw_rate) + 0.5)
			core.chat_send_all("RATE NUM: "..rate_num)
			local capacity = ele.helpers.get_node_property(meta, pos, "capacity")
			-- TODO: Future testing on this is needed. It might be
			-- possible to have a draw_rate bigger then half capacity
			-- but I'm unsure at this time.
			if rate_num ~= nil and rate_num <= (capacity * 0.5) then
				core.chat_send_all("Draw str = "..fields.draw_rate)
				core.chat_send_all("Draw Rate = "..rate_num)
				meta:set_int("draw_rate", rate_num)
			end
		end

		if fields.set_mode then
			local mode = meta:get_int("mode")
			if mode == 1 then
				mode = 0
				technic.swap_node(pos, "technic_elepower_compat:elepower_to_technic_converter")
				core.chat_send_all("mode = Elepower to Technic")
			else
				mode = 1
				technic.swap_node(pos, "technic_elepower_compat:technic_to_elepower_converter")
				core.chat_send_all("mode = Technic to Elepower")
			end
			meta:set_int("mode", mode)
			update_networks(pos)
		end

		core.chat_send_all("meta: "..dump(meta:to_table()))

		get_formspec(pos, meta)
	end,
	technic_on_disable = function(pos, node)
		local meta = core.get_meta(pos)
		meta:set_int("LV_EU_demand", 0)
		meta:set_int("LV_EU_supply", 0)
		meta:set_int("inrush", 0)
		meta:set_int("output", 0)
		meta:set_int("usage", 0)
		set_infotext(pos, meta)
	end,
}

local t_to_e = {
	groups = {
		snappy=2, choppy=2, oddly_breakable_by_hand=2,
		technic_lv=1, technic_machine=1, ele_machine=1,
		ele_provider=1,
	},
	technic_run = function(pos, node)
		local meta = core.get_meta(pos)
		local capacity_max = ele.helpers.get_node_property(meta, pos, "capacity")
		local on = meta:get_int("on")
		local draw_rate = meta:get_int("draw_rate")
		local rate = 1.0
		local tick = meta:get_int("tech_tick")
		local charge = draw_rate * rate

		if on == 0 then
			meta:set_int("LV_EU_demand", 0)
			meta:set_int("usage", 0)
			return
		end
		
		-- Technic -> Elepower
		meta:set_int("LV_EU_supply", 0)
		meta:set_int("LV_EU_demand", draw_rate)
		meta:set_int("inrush", 0)
		meta:set_int("usage", charge)
		meta:set_int("output", 8000)

		local full = false
		
		-- first, check if there is room for energy
		core.chat_send_all("charge = "..charge)
		if charge + meta:get_int("storage") > capacity_max then
			-- No room, stop consuming energy
			meta:set_int("LV_EU_demand", 0)
			full = true
		else
			meta:set_int("LV_EU_demand", draw_rate)
		end
		-- NOTE: Technic seems to take 2 seconds to realize that we aren't
		-- demanding energy anymore so maybe we wait 2 seconds before adding
		-- to our cache?
		if meta:get_int("LV_EU_input") >= draw_rate then
			if false then
				meta:set_int("tech_tick", tick + 1)
			else
				meta:set_int("storage", meta:get_int("storage") + charge)
				if full then
					core.chat_send_all(
						"[Technic Elepower Compat] Technic energy recieved "..
						"but there is no capacity for it."
					)
				end
			end
		end
		set_infotext(pos, meta)
	end,
}

local e_to_t = {
	groups = {
		snappy=2, choppy=2, oddly_breakable_by_hand=2,
		technic_lv=1, technic_machine=1, ele_machine=1,
		ele_user=1,
	},
	technic_run = function(pos, node)
		local meta = core.get_meta(pos)
		local capacity = ele.helpers.get_node_property(meta, pos, "capacity")
		local on = meta:get_int("on")
		local draw_rate = meta:get_int("draw_rate")
		local storage = meta:get_int("storage")
		local rate = 1.0

		if on == 0 then
			meta:set_int("usage", 0)
			meta:set_int("LV_EU_supply", 0)
			return
		end
	
		-- Elepower -> Technic
		meta:set_int("LV_EU_demand", 0)
		meta:set_int("inrush", draw_rate * 2)
		meta:set_int("usage", draw_rate)
		meta:set_int("output", 0)

		-- Check if there is energy to take from.
		local possible_capacity = storage - (draw_rate * 0.5)
		core.chat_send_all("storage = "..meta:get_int("storage"))
		if draw_rate > storage then
			meta:set_int("LV_EU_supply", 0)
			core.chat_send_all(draw_rate.." is bigger than "..storage)
		else
			core.chat_send_all("CONFUSED PIKACHU FACE :()")
			meta:set_int("LV_EU_supply", draw_rate * rate)
		end

		if meta:get_int("LV_EU_supply") == draw_rate then
			meta:set_int("storage", storage - draw_rate)
		end
		set_infotext(pos, meta)
	end,
}

core.register_on_player_receive_fields(function(player, formname, fields)
	if formname ~= "technic_elepower_compat:power_converter_form" then
		return
	end
	core.chat_send_all("received: "..dump(fields))
end)

for k,v in pairs(common) do
	t_to_e[k] = v
	e_to_t[k] = v
end

ele.register_machine("technic_elepower_compat:technic_to_elepower_converter", t_to_e)
technic.register_machine(
	"LV", "technic_elepower_compat:technic_to_elepower_converter", technic.receiver
)

ele.register_machine("technic_elepower_compat:elepower_to_technic_converter", e_to_t)
technic.register_machine(
	"LV", "technic_elepower_compat:elepower_to_technic_converter", technic.producer
)

core.register_craft({
	output = "technic_elepower_compat:technic_to_elepower_converter",
	recipe = {
		{"", "", ""},
		{"", "", ""},
		{"", "", ""}
	}
})