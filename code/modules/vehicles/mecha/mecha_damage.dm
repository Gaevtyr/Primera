/*!
 * # Mecha defence explanation
 * Mechs focus is on a more heavy-but-slower damage approach
 * For this they have the following mechanics
 *
 * ## Backstab
 * Basically the tldr is that mechs are less flexible so we encourage good positioning, pretty simple
 * ## Armor modules
 * Pretty simple, adds armor, you can choose against what
 * ## Internal damage
 * When taking damage will force you to take some time to repair, encourages improvising in a fight
 * Targeting different def zones will damage them to encurage a more strategic approach to fights
 * where they target the "dangerous" modules
 */

/// returns a number for the damage multiplier for this relative angle/dir
/obj/vehicle/sealed/mecha/proc/get_armour_facing(relative_dir)
	switch(relative_dir)
		if(180) // BACKSTAB!
			return facing_modifiers[MECHA_BACK_ARMOUR]
		if(0, 45) // direct or 45 degrees off
			return facing_modifiers[MECHA_FRONT_ARMOUR]
	return facing_modifiers[MECHA_SIDE_ARMOUR] //if its not a front hit or back hit then assume its from the side

///tries to deal internal damaget depending on the damage amount
/obj/vehicle/sealed/mecha/proc/try_deal_internal_damage(damage)
	var/internal_damage_threshold = (max_integrity/10) /// Mech internal damage can only occur if the resulting hit exceeds a tenth of the mecha's maximum integrity in a single blow.
	if(damage < internal_damage_threshold)
		return
	if(!prob(internal_damage_probability))
		return
	var/internal_damage_to_deal = possible_int_damage
	internal_damage_to_deal &= ~internal_damage
	if(internal_damage_to_deal)
		set_internal_damage(pick(bitfield_to_list(internal_damage_to_deal)))

/// The maintenance panel must stay accessible through the entire tool action.
/obj/vehicle/sealed/mecha/proc/can_service_panel(mob/living/user)
	return !QDELETED(src) && get_integrity() > 0 && (mecha_flags & PANEL_OPEN) && !QDELETED(user) && !(user in occupants) && !contains(user) && !user.combat_mode && user.Adjacent(src)

/// Cabin controls can only address one existing internal fault, never structural or equipment HP.
/obj/vehicle/sealed/mecha/proc/can_repair_internal(mob/living/user, flag_to_heal, external)
	if(QDELETED(src) || QDELETED(user) || !get_integrity() || !isnum(flag_to_heal) || !(flag_to_heal in bitfield_to_list(internal_damage)))
		return FALSE
	return external ? can_service_panel(user) : (user in occupants)

/obj/vehicle/sealed/mecha/proc/try_repair_int_damage(mob/living/user, flag_to_heal, obj/item/tool)
	var/external = !isnull(tool)
	if(!can_repair_internal(user, flag_to_heal, external) || DOING_INTERACTION(user, src))
		return FALSE
	balloon_alert(user, get_int_repair_fluff_start(flag_to_heal))
	log_message("[key_name(user)] starting internal damage repair for flag [flag_to_heal]", LOG_MECHA)
	var/completed = external ? tool.use_tool(src, user, 10 SECONDS) : do_after(user, 10 SECONDS, src)
	if(!completed || !can_repair_internal(user, flag_to_heal, external))
		if(QDELETED(src) || QDELETED(user))
			return FALSE
		balloon_alert(user, get_int_repair_fluff_fail(flag_to_heal))
		log_message("Internal damage repair for flag [flag_to_heal] failed.", LOG_MECHA, color="red")
		return FALSE
	clear_internal_damage(flag_to_heal)
	balloon_alert(user, get_int_repair_fluff_end(flag_to_heal))
	log_message("Finished internal damage repair for flag [flag_to_heal]", LOG_MECHA)
	return TRUE

///gets the starting balloon alert flufftext
/obj/vehicle/sealed/mecha/proc/get_int_repair_fluff_start(flag)
	switch(flag)
		if(MECHA_INT_FIRE)
			return "activating internal fire supression..."
		if(MECHA_INT_TEMP_CONTROL)
			return "resetting temperature module..."
		if(MECHA_CABIN_AIR_BREACH)
			return "activating cabin breach sealant..."
		if(MECHA_INT_CONTROL_LOST)
			return "recalibrating coordination system..."
		if(MECHA_INT_SHORT_CIRCUIT)
			return "flushing internal capacitor..."

///gets the successful finish balloon alert flufftext
/obj/vehicle/sealed/mecha/proc/get_int_repair_fluff_end(flag)
	switch(flag)
		if(MECHA_INT_FIRE)
			return "internal fire supressed"
		if(MECHA_INT_TEMP_CONTROL)
			return "temperature chip reactivated"
		if(MECHA_CABIN_AIR_BREACH)
			return "cabin breach sealed"
		if(MECHA_INT_CONTROL_LOST)
			return "coordination re-established"
		if(MECHA_INT_SHORT_CIRCUIT)
			return "internal capacitor reset"

///gets the on-fail balloon alert flufftext
/obj/vehicle/sealed/mecha/proc/get_int_repair_fluff_fail(flag)
	switch(flag)
		if(MECHA_INT_FIRE)
			return "fire supression canceled"
		if(MECHA_INT_TEMP_CONTROL)
			return "reset aborted"
		if(MECHA_CABIN_AIR_BREACH)
			return "sealant deactivated"
		if(MECHA_INT_CONTROL_LOST)
			return "recalibration failed"
		if(MECHA_INT_SHORT_CIRCUIT)
			return "capacitor flush failure"

/obj/vehicle/sealed/mecha/proc/set_internal_damage(int_dam_flag)
	internal_damage |= int_dam_flag
	log_message("Internal damage of type [int_dam_flag].", LOG_MECHA)
	SEND_SOUND(occupants, sound('sound/machines/warning-buzzer.ogg',wait=0))
	diag_hud_set_mechstat()

/obj/vehicle/sealed/mecha/proc/clear_internal_damage(int_dam_flag)
	if(internal_damage & int_dam_flag)
		switch(int_dam_flag)
			if(MECHA_INT_TEMP_CONTROL)
				to_chat(occupants, "[icon2html(src, occupants)][span_boldnotice("Life support system reactivated.")]")
			if(MECHA_INT_FIRE)
				to_chat(occupants, "[icon2html(src, occupants)][span_boldnotice("Internal fire extinguished.")]")
			if(MECHA_CABIN_AIR_BREACH)
				to_chat(occupants, "[icon2html(src, occupants)][span_boldnotice("Cabin breach has been sealed.")]")
			if(MECHA_INT_CONTROL_LOST)
				to_chat(occupants, "[icon2html(src, occupants)][span_boldnotice("Control module reactivated.")]")
			if(MECHA_INT_SHORT_CIRCUIT)
				to_chat(occupants, "[icon2html(src, occupants)][span_boldnotice("Internal capacitor has been reset successfully.")]")
	internal_damage &= ~int_dam_flag
	diag_hud_set_mechstat()

/obj/vehicle/sealed/mecha
	/// Target of the next hit from a zoned attack. Cleared before damage callbacks run.
	var/incoming_damage_zone
	/// A failed power bus isolates the cell even after the temporary EMP lockout expires.
	var/power_failed = FALSE
	/// Current and maximum HP per installed part. Equipment has its own integrity.
	var/list/part_integrity
	var/list/part_capacity

/// Subtypes inherit their chassis distribution unless their role calls for a different one.
/obj/vehicle/sealed/mecha/proc/initialize_parts()
	set_part_capacities(hull = 28, targeting = 10, power = 14, arm = 12, leg = 12)

/// Nominal HP per part. Scale to the actual chassis maximum and put rounding differences in the hull.
/obj/vehicle/sealed/mecha/proc/set_part_capacities(hull, targeting, power, arm, leg)
	var/scale = max_integrity / (hull + targeting + power + 2 * (arm + leg))
	var/leg_hp = round(leg * scale, 1)
	var/arm_hp = round(arm * scale, 1)
	part_capacity = list(
		BODY_ZONE_CHEST = max_integrity,
		BODY_ZONE_HEAD = round(targeting * scale, 1),
		BODY_ZONE_PRECISE_GROIN = round(power * scale, 1),
		BODY_ZONE_L_LEG = leg_hp,
		BODY_ZONE_R_LEG = leg_hp,
	)
	if(max_equip_by_category[MECHA_L_ARM])
		part_capacity[BODY_ZONE_L_ARM] = arm_hp
	if(max_equip_by_category[MECHA_R_ARM])
		part_capacity[BODY_ZONE_R_ARM] = arm_hp
	for(var/zone in part_capacity)
		if(zone != BODY_ZONE_CHEST)
			part_capacity[BODY_ZONE_CHEST] -= part_capacity[zone]
	part_integrity = part_capacity.Copy()

// Loaders protect the manipulators. The pressurised Mk II shifts extra HP into the cabin.
/obj/vehicle/sealed/mecha/ripley/initialize_parts()
	set_part_capacities(hull = 44, targeting = 14, power = 26, arm = 34, leg = 24)

/obj/vehicle/sealed/mecha/ripley/mk2/initialize_parts()
	set_part_capacities(hull = 76, targeting = 16, power = 30, arm = 36, leg = 28)

/obj/vehicle/sealed/mecha/ripley/paddy/initialize_parts()
	set_part_capacities(hull = 70, targeting = 24, power = 28, arm = 28, leg = 36)

/obj/vehicle/sealed/mecha/ripley/mining/initialize_parts()
	set_part_capacities(hull = 40, targeting = 16, power = 24, arm = 32, leg = 28)

/obj/vehicle/sealed/mecha/ripley/cargo/initialize_parts()
	set_part_capacities(hull = 20, targeting = 8, power = 12, arm = 18, leg = 12)

/obj/vehicle/sealed/mecha/ripley/deathripley/initialize_parts()
	set_part_capacities(hull = 54, targeting = 16, power = 14, arm = 38, leg = 20)

// Tracked mining and medical response depend on mobility.
/obj/vehicle/sealed/mecha/clarke/initialize_parts()
	set_part_capacities(hull = 60, targeting = 18, power = 32, arm = 32, leg = 38)

/obj/vehicle/sealed/mecha/odysseus/initialize_parts()
	set_part_capacities(hull = 40, targeting = 12, power = 20, arm = 15, leg = 24)

/obj/vehicle/sealed/mecha/vim/initialize_parts()
	set_part_capacities(hull = 18, targeting = 6, power = 10, arm = 0, leg = 8)

/obj/vehicle/sealed/mecha/honker/initialize_parts()
	set_part_capacities(hull = 36, targeting = 12, power = 20, arm = 20, leg = 16)

/obj/vehicle/sealed/mecha/honker/dark/initialize_parts()
	set_part_capacities(hull = 80, targeting = 26, power = 38, arm = 42, leg = 36)

/obj/vehicle/sealed/mecha/reticence/initialize_parts()
	set_part_capacities(hull = 26, targeting = 10, power = 20, arm = 12, leg = 20)

// Light security chassis favour movement. Heavy combat chassis protect the cockpit and weapons.
/obj/vehicle/sealed/mecha/gygax/initialize_parts()
	set_part_capacities(hull = 60, targeting = 25, power = 35, arm = 30, leg = 35)

/obj/vehicle/sealed/mecha/gygax/dark/initialize_parts()
	set_part_capacities(hull = 78, targeting = 30, power = 40, arm = 36, leg = 40)

/obj/vehicle/sealed/mecha/durand/initialize_parts()
	set_part_capacities(hull = 140, targeting = 40, power = 60, arm = 50, leg = 55)

/obj/vehicle/sealed/mecha/marauder/initialize_parts()
	set_part_capacities(hull = 150, targeting = 50, power = 60, arm = 65, leg = 55)

/obj/vehicle/sealed/mecha/marauder/mauler/initialize_parts()
	set_part_capacities(hull = 150, targeting = 40, power = 60, arm = 75, leg = 50)

/obj/vehicle/sealed/mecha/marauder/seraph/initialize_parts()
	set_part_capacities(hull = 170, targeting = 70, power = 60, arm = 65, leg = 60)

/obj/vehicle/sealed/mecha/phazon/initialize_parts()
	set_part_capacities(hull = 50, targeting = 20, power = 50, arm = 20, leg = 30)

/obj/vehicle/sealed/mecha/savannah_ivanov/initialize_parts()
	set_part_capacities(hull = 150, targeting = 40, power = 60, arm = 55, leg = 60)

/obj/vehicle/sealed/mecha/proc/part_percent(zone)
	return round(100 * part_integrity[zone] / part_capacity[zone], 0.1)

/// Initial wear affects the whole frame, unlike a hit on a single part.
/obj/vehicle/sealed/mecha/proc/set_starting_condition(fraction)
	for(var/zone in part_capacity)
		part_integrity[zone] = round(part_capacity[zone] * fraction, DAMAGE_PRECISION)
	sync_part_integrity()

/// The power bus contributes HP only while the chassis survives. Equipment has its own HP.
/obj/vehicle/sealed/mecha/proc/sync_part_integrity()
	var/total = 0
	for(var/zone in part_integrity)
		if(zone != BODY_ZONE_PRECISE_GROIN)
			total += part_integrity[zone]
	if(total > 0)
		total += part_integrity[BODY_ZONE_PRECISE_GROIN]
	update_integrity(round(total, DAMAGE_PRECISION))
	diag_hud_set_mechhealth()
	var/failed = !part_integrity[BODY_ZONE_PRECISE_GROIN]
	if(power_failed == failed)
		return
	power_failed = failed
	if(power_failed)
		on_power_failure()
	else
		to_chat(occupants, span_notice("Узел питания восстановлен."))
	set_mouse_pointer()

/// Stop running systems once. Repair reconnects the cell without restarting equipment.
/obj/vehicle/sealed/mecha/proc/on_power_failure()
	if(overclock_mode)
		toggle_overclock(FALSE)
	if(mecha_flags & LIGHTS_ON)
		toggle_lights(FALSE)
	for(var/obj/item/mecha_parts/mecha_equipment/module in flat_equipment)
		module.deactivate_module()
	to_chat(occupants, span_danger("Питание отключено! Для восстановления узла нужна сварка снаружи."))

/// Preserve damaged and missing mounts when upgrading or separating a chassis.
/obj/vehicle/sealed/mecha/proc/copy_part_condition(obj/vehicle/sealed/mecha/source)
	for(var/zone in part_integrity)
		if(zone in source.part_integrity)
			var/fraction = source.part_integrity[zone] / source.part_capacity[zone]
			part_integrity[zone] = fraction ? max(DAMAGE_PRECISION, round(part_capacity[zone] * fraction, DAMAGE_PRECISION)) : 0
	sync_part_integrity()

/// Only shots through a previously destroyed hull can reach the driver.
/obj/vehicle/sealed/mecha/proc/damage_exposed_pilot(damage, damage_type, damage_flag, armour_penetration)
	for(var/mob/living/pilot in return_drivers())
		var/blocked = damage_flag ? pilot.run_armor_check(BODY_ZONE_CHEST, damage_flag, armour_penetration = armour_penetration) : 0
		var/dealt = pilot.apply_damage(damage, damage_type, BODY_ZONE_CHEST, blocked)
		log_message("Hit through destroyed hull damaged [key_name(pilot)] for [dealt].", LOG_MECHA)
		return dealt
	return 0

/// The groin is the power distribution compartment, separate from chest plating.
/obj/vehicle/sealed/mecha/proc/part_zone(zone)
	return zone == BODY_ZONE_PRECISE_GROIN ? zone : deprecise_zone(zone)

/obj/vehicle/sealed/mecha/proc/part_name(zone)
	switch(zone)
		if(BODY_ZONE_CHEST)
			return "Корпус"
		if(BODY_ZONE_HEAD)
			return "Наведение"
		if(BODY_ZONE_PRECISE_GROIN)
			return "Питание"
		if(BODY_ZONE_L_ARM)
			return "Левая рука"
		if(BODY_ZONE_R_ARM)
			return "Правая рука"
		if(BODY_ZONE_L_LEG)
			return "Левая нога"
		if(BODY_ZONE_R_LEG)
			return "Правая нога"

/// 0 = normal, 1 = impaired, 2 = failed. Missing mounts (e.g. Vim) have no penalty.
/obj/vehicle/sealed/mecha/proc/part_severity(zone)
	var/remaining = part_integrity[zone]
	if(isnull(remaining) || remaining > part_capacity[zone] * 0.5)
		return 0
	return remaining > 0 ? 1 : 2

/// Movement penalties apply to the current speed, including terrain and overclocking.
/obj/vehicle/sealed/mecha/proc/damaged_move_delay()
	var/leg_penalty = (part_severity(BODY_ZONE_L_LEG) + part_severity(BODY_ZONE_R_LEG)) * 0.25
	return modified_move_delay(movedelay * (1 + leg_penalty))

/obj/vehicle/sealed/mecha/proc/damaged_step_cost()
	return step_energy_drain * (1 + 0.5 * part_severity(BODY_ZONE_PRECISE_GROIN))

/// Called once when the last structural part fails, even if the power bus is intact.
/obj/vehicle/sealed/mecha/proc/on_last_part_destroyed(damage_flag)
	atom_destruction(damage_flag)

/// Only warn on a threshold crossing, even if a hit takes the part straight to zero.
/obj/vehicle/sealed/mecha/proc/damage_part(zone, damage, damage_flag)
	if(!get_integrity() || !part_integrity[zone] || damage <= 0)
		return
	var/old_severity = part_severity(zone)
	part_integrity[zone] = max(0, round(part_integrity[zone] - damage, DAMAGE_PRECISION))
	sync_part_integrity()
	var/severity = part_severity(zone)
	if(severity == old_severity)
		return
	var/message = "[part_name(zone)] — [severity == 2 ? "отказ" : "повреждение"]."
	to_chat(occupants, span_warning(message))
	log_message(message, LOG_MECHA, color = "red")
	if(!get_integrity())
		on_last_part_destroyed(damage_flag)

/// Pick one module in mounting order. Internal cargo and patient compartments are protected.
/obj/vehicle/sealed/mecha/proc/module_at_zone(zone)
	var/category
	switch(zone)
		if(BODY_ZONE_L_ARM)
			return equip_by_category[MECHA_L_ARM]
		if(BODY_ZONE_R_ARM)
			return equip_by_category[MECHA_R_ARM]
		if(BODY_ZONE_HEAD)
			category = MECHA_UTILITY
		if(BODY_ZONE_CHEST)
			category = MECHA_ARMOR
		if(BODY_ZONE_PRECISE_GROIN)
			category = MECHA_POWER
		else
			return null
	for(var/obj/item/mecha_parts/mecha_equipment/module in equip_by_category[category])
		if(module.can_take_module_damage())
			return module
	return null

/// Unzoned hits reach one surviving part. Aimed hits stay on their selected mount.
/obj/vehicle/sealed/mecha/proc/try_damage_component(damage, def_zone, damage_flag)
	if(QDELETED(src) || damage <= 0)
		return
	var/zone = def_zone ? part_zone(def_zone) : null
	var/structural_zone = zone
	if(!(zone in part_integrity))
		var/list/remaining = list()
		for(var/candidate in part_integrity)
			if(part_integrity[candidate] > 0)
				remaining += candidate
		if(!length(remaining))
			return
		structural_zone = pick(remaining)
	damage_part(structural_zone, damage, damage_flag)
	if(QDELETED(src) || !get_integrity() || !zone || damage < component_damage_threshold)
		return
	var/obj/item/mecha_parts/mecha_equipment/module = module_at_zone(zone)
	module?.damage_module(damage)

/// A field repair restores only the selected mount. It cannot fix the attached item.
/obj/vehicle/sealed/mecha/proc/repair_part(zone)
	if(!(zone in part_integrity) || part_integrity[zone] >= part_capacity[zone] || !get_integrity())
		return FALSE
	part_integrity[zone] = min(part_capacity[zone], part_integrity[zone] + 0.2 * part_capacity[zone])
	sync_part_integrity()
	return TRUE

/// Pick by fraction, since two mounts on the same chassis can have different capacities.
/obj/vehicle/sealed/mecha/proc/most_damaged_part()
	var/lowest_fraction = 1
	var/target
	for(var/zone in part_integrity)
		var/fraction = part_integrity[zone] / part_capacity[zone]
		if(fraction < lowest_fraction)
			target = zone
			lowest_fraction = fraction
	return target
