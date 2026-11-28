local S = core.get_translator(core.get_current_modname())

local active_smoke = {}

local function stop_smoke(pos)
	local hash = core.hash_node_position(pos)
	local active = active_smoke[hash]
	if active then
		core.sound_stop(active.sound)
		core.delete_particlespawner(active.particle)
		active_smoke[hash] = nil
	end
end

local function start_smoke(pos)
	local hash = core.hash_node_position(pos)
	if active_smoke[hash] then
		return true
	end

	if core.get_node({ x = pos.x, y = pos.y + 1, z = pos.z }).name ~= "air" then
		return false
	end

	local particle = core.add_particlespawner({
		amount = 4,
		time = 0,
		collisiondetection = true,
		minpos = { x = pos.x - 0.25, y = pos.y + 0.4, z = pos.z - 0.25 },
		maxpos = { x = pos.x + 0.25, y = pos.y + 5, z = pos.z + 0.25 },
		minvel = { x = -0.2, y = 0.3, z = -0.2 },
		maxvel = { x = 0.2, y = 1, z = 0.2 },
		minacc = { x = 0, y = 0, z = 0 },
		maxacc = { x = 0, y = 0.5, z = 0 },
		minexptime = 1,
		maxexptime = 3,
		minsize = 4,
		maxsize = 8,
		texture = "smoke_particle.png",
	})

	local handler = core.sound_play("fire_small", {
		pos = pos,
		max_hear_distance = 5,
		loop = true,
	})

	active_smoke[hash] = { particle = particle, sound = handler }
	return true
end

local function migrate_meta(meta)
	if meta:get_string("smoke") ~= "" or meta:get_string("sound") ~= "" then
		if meta:get_int("smoke") ~= 0 then
			meta:set_int("smoke_enabled", 1)
		end
		meta:set_string("smoke", "")
		meta:set_string("sound", "")
	end
end

local function toggle_smoke(pos)
	local meta = core.get_meta(pos)
	migrate_meta(meta)

	if active_smoke[core.hash_node_position(pos)] then
		stop_smoke(pos)
		meta:set_string("smoke_enabled", "")
	elseif start_smoke(pos) then
		meta:set_int("smoke_enabled", 1)
	end
end

core.register_lbm({
	label = "Restore abriflame smoke",
	name = "abriflame:restore_smoke",
	nodenames = { "group:abriflame_fire" },
	run_at_every_load = true,
	action = function(pos)
		local meta = core.get_meta(pos)
		migrate_meta(meta)
		if meta:get_int("smoke_enabled") == 1 then
			start_smoke(pos)
		end
	end,
})

local fire_color_override = {
	frosted = "A4B0BE",
}

local palette = "[combine:16x16:"
for k, v in ipairs(abriglass.glass_list) do
	local color = fire_color_override[v[1]] or v[3]
	palette = palette .. ":" .. (k - 1) .. ",0=[combine\\:1x1\\^[noalpha\\^[colorize\\:#" .. color .. "\\:255"
end

local fire_animation = {
	type = "vertical_frames",
	aspect_w = 16,
	aspect_h = 16,
	length = 1.5,
}
local inv_image = "abriflame_fire_inv.png^[multiply:#FF6103^abriflame_fire_overlay_inv.png"

core.register_node("abriflame:fire_hardware", {
	inventory_image = inv_image,
	wield_image = inv_image,
	description = S("Hardware Fire"),
	drawtype = "firelike",
	paramtype = "light",
	paramtype2 = "color",
	palette = palette,
	use_texture_alpha = "blend",
	groups = { dig_immediate = 3, not_in_creative_inventory = 1, abriflame_fire = 1 },
	is_ground_content = false,
	sunlight_propagates = true,
	buildable_to = true,
	walkable = false,
	light_source = 14,
	waving = 1,
	drop = "",
	tiles = {
		{ name = "abriflame_fire_animated.png", animation = fire_animation },
	},
	overlay_tiles = {
		{ name = "abriflame_fire_overlay_animated.png", animation = fire_animation, color = "white" },
	},

	on_rightclick = function(pos)
		toggle_smoke(pos)
	end,

	on_destruct = function(pos)
		stop_smoke(pos)
		core.sound_play("fire_extinguish_flame", {
			pos = pos,
			max_hear_distance = 5,
			gain = 0.25,
		})
	end,
})

local color_to_index = {}
local oldnodes = {}
for k, v in ipairs(abriglass.glass_list) do
	color_to_index[v[1]] = k - 1
	table.insert(oldnodes, "abriflame:" .. v[1] .. "_fire")
end

core.register_lbm({
	label = "abriflame: convert old fire",
	name = "abriflame:fire_convert",
	nodenames = oldnodes,
	run_at_every_load = false,
	action = function(pos, node)
		local color = node.name:split(":")[2]:split("_")[1]
		core.swap_node(pos, { name = "abriflame:fire_hardware", param2 = color_to_index[color] })
		local meta = core.get_meta(pos)
		migrate_meta(meta)
		if meta:get_int("smoke_enabled") == 1 then
			start_smoke(pos)
		end
	end,
})

if core.features.particlespawner_tweenable then
	core.register_abm({
		nodenames = { "group:abriflame_fire" },
		interval = 1,
		chance = 1,
		catch_up = false,
		action = function(pos, node)
			local colorinfo = abriglass.glass_list[node.param2 + 1]
			local color = colorinfo and ("#" .. colorinfo[3]) or "white"
			core.add_particlespawner({
				pos = {
					min = vector.add(pos, vector.new(-0.5, -0.5, -0.5)),
					max = vector.add(pos, vector.new(0.5, 0.5, 0.5)),
				},
				vel = { min = vector.new(-0.5, 0.5, -0.5), max = vector.new(0.5, 0.5, 0.5) },
				acc = vector.new(0, 0.1, 0),
				time = 1,
				amount = 100,
				exptime = 1,
				collisiondetection = true,
				collision_removal = true,
				glow = 14,
				texpool = {
					{
						name = "flame_spark.png^[multiply:" .. color,
						alpha_tween = { 1, 0 },
						scale_tween = { 0.5, 0 },
						blend = "screen",
					},
					{
						name = "flame_spark.png^[multiply:#c00",
						alpha_tween = { 1, 0 },
						scale_tween = { 0.5, 0 },
						blend = "screen",
					},
					{
						name = "flame_spark.png^[multiply:#800",
						alpha_tween = { 1, 0 },
						scale_tween = { 0.5, 0 },
						blend = "screen",
					},
					{
						name = "flame_spark.png^[multiply:#ff0",
						alpha_tween = { 1, 0 },
						scale_tween = { 0.5, 0 },
						blend = "screen",
					},
					{
						name = "flame_spark.png^[multiply:#fc0",
						alpha_tween = { 1, 0 },
						scale_tween = { 0.5, 0 },
						blend = "screen",
					},
					{
						name = "flame_spark.png^[multiply:#cc0",
						alpha_tween = { 1, 0 },
						scale_tween = { 0.5, 0 },
						blend = "screen",
					},
					{
						name = "flame_spark.png^[multiply:#f80",
						alpha_tween = { 1, 0 },
						scale_tween = { 0.5, 0 },
						blend = "screen",
					},
				},
			})
		end,
	})
end

local old_on_use = core.registered_items["fire:flint_and_steel"].on_use
-- fire starter tool
core.override_item("fire:flint_and_steel", {
	on_use = function(itemstack, user, pointed_thing)
		if pointed_thing.type ~= "node" then
			return itemstack
		end

		local pos = { x = pointed_thing.under.x, y = pointed_thing.under.y + 1, z = pointed_thing.under.z }

		if
			core.get_node(pos).name ~= "air"
			or core.is_protected(pos, user:get_player_name())
			or core.is_protected(pointed_thing.above, user:get_player_name())
		then
			return itemstack
		end

		local node = core.get_node(pointed_thing.under).name
		local param2 = core.get_node(pointed_thing.under).param2
		local nodesplit, namesplit = node:split(":"), {}
		if #nodesplit == 2 then
			namesplit = nodesplit[2]:split("_")
		end

		local index
		if
			nodesplit[1] == "abriglass"
			and #namesplit == 3
			and namesplit[1] == "stained"
			and namesplit[3] ~= "hardware"
		then
			index = color_to_index[namesplit[3]]
		elseif node == "abriglass:stained_glass_hardware" and abriglass.glass_list[param2 + 1] then
			index = param2
		end

		if index then
			core.set_node(pos, { name = "abriflame:fire_hardware", param2 = index })
		end

		return old_on_use(itemstack, user, pointed_thing)
	end,
})
core.register_alias("abriflame:flint", "fire:flint_and_steel")
