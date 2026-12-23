--------------------------------------------------
-- Copyright (C) 2022-2026 DustyBagel aka Bob64 --
-- See license.txt for details.                 --
--------------------------------------------------

--------------------------------------------------
--       Technic Elepower Power Convertert      --
--------------------------------------------------

local debug_mode = true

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

local function set_infotext(pos, meta)
	local on = meta:get_int("on")
	local mode = meta:get_int("mode")
	local capacity = ele.helpers.get_node_property(meta, pos, "capacity")
	local storage = ele.helpers.get_node_property(meta, pos, "storage")

	local text = "Specialized Converter"
	if on then
		if mode == 1 then
			-- Technic -> Elepower
			local has_network = meta:get_string("network_id")
			if has_network then
				text = text.." Active"
			else
				text = test.."has no network"
			end
		else
			-- Technic <- Elepower
			if storage < meta:get_int("usage") then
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
	ele_output = 0,
	ele_output = 0,
	ele_no_automatic_ports = true,
	on_construct = function(pos)
		local meta = core.get_meta(pos)
		local on = meta:set_int("on", 1)
		local mode = meta:set_int("mode", 0)
		local inrush = meta:set_int("inrush", 0)
		local usage = meta:set_int("usage", 0)
		local storage = meta:set_int("storage", 0)
		local output = meta:set_int("output", 0)
		local lv_supply = meta:set_int("LV_EU_supply", 0)
		local lv_demand = meta:set_int("LV_EU_demand", 0)
		set_infotext(pos, meta)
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
		-- IDEA: Make this work in such a way where you can simply
		-- handle both conversions simply by switching the names of
		-- the variables we change right? Like we simply swich the
		-- names of the variables depending on the mode and then
		-- we do the same calculations?
		local capacity_max = 8000
		local meta = core.get_meta(pos)
		local on = meta:get_int("on")
		local draw_rate = 1000
		local rate = 1.0

		if not on then
			meta:set_int("LV_EU_demand", 0)
			meta:set_int("usage", 0)
			return
		end

		local mode = meta:get_int("mode")
		local charge = draw_rate * rate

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
			meta:set_int("storage", meta:get_int("storage") + charge)
			if full then
				core.chat_send_all(
					"[Technic Elepower Compat] Technic energy recieved "..
					"but there is no capacity for it."
				)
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
		local draw_rate = 1000
		local rate = 1.0

		if not on then
			meta:set_int("usage", 0)
			meta:set_int("LV_EU_supply", 0)
			return
		end

		local mode = meta:get_int("mode")
	
		-- Elepower -> Technic
		meta:set_int("LV_EU_demand", 0)
		meta:set_int("inrush", draw_rate)
		meta:set_int("usage", draw_rate)
		meta:set_int("output", 0)

		-- Check if there is energy to take from.
		local possible_capacity = meta:get_int("storage") - draw_rate
		if possible_capacity > -1 then
			meta:set_int("storage", possible_capacity)
			meta:set_int("LV_EU_supply", draw_rate * rate)
		else
			meta:set_int("LV_EU_supply", 0)
		end
		set_infotext(pos, meta)
	end,
}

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