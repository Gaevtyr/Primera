/// returns a number for the damage multiplier for this relative angle/dir
/obj/vehicle/sealed/mecha/proc/get_armour_facing(relative_dir)
	switch(relative_dir)
		if(180) // BACKSTAB!
			return facing_modifiers[MECHA_BACK_ARMOUR]
		if(0, 45) // direct or 45 degrees off
			return facing_modifiers[MECHA_FRONT_ARMOUR]
	return facing_modifiers[MECHA_SIDE_ARMOUR] //if its not a front hit or back hit then assume its from the side

/// The maintenance panel must stay accessible through the entire tool action.
/obj/vehicle/sealed/mecha/proc/can_service_panel(mob/living/user)
	return !QDELETED(src) && get_integrity() > 0 && (mecha_flags & PANEL_OPEN) && !QDELETED(user) && !(user in occupants) && !contains(user) && !user.combat_mode && user.Adjacent(src)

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
	return 100 * part_integrity[zone] / part_capacity[zone]

/// Match the damage map without rounding a functioning part down to zero.
/obj/vehicle/sealed/mecha/proc/part_percent_text(zone)
	var/percent = part_percent(zone)
	if(percent > 0 && percent < 1)
		return "&lt;1%"
	if(percent > 99 && percent < 100)
		return "&gt;99%"
	return "[round(percent, 1)]%"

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
	diag_hud_set_mechstat()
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
	if(light_on || (mecha_flags & LIGHTS_ON))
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

/// Read the actual HP, never the rounded percentage shown on the dashboard.
/obj/vehicle/sealed/mecha/proc/has_cabin_breach()
	return (mecha_flags & IS_ENCLOSED) && part_integrity[BODY_ZONE_CHEST] <= part_capacity[BODY_ZONE_CHEST] * 0.25

/obj/vehicle/sealed/mecha/proc/has_power_short()
	return !power_failed && (part_severity(BODY_ZONE_PRECISE_GROIN) || wires?.is_cut(WIRE_ZAP))

/// A live, critically damaged bus heats the air inside a sealed cabin.
/obj/vehicle/sealed/mecha/proc/has_power_fire()
	return cabin_sealed && get_charge() > 0 && part_integrity[BODY_ZONE_PRECISE_GROIN] <= part_capacity[BODY_ZONE_PRECISE_GROIN] * 0.25

/obj/vehicle/sealed/mecha/proc/steering_lost()
	return part_severity(BODY_ZONE_L_LEG) == 2 && part_severity(BODY_ZONE_R_LEG) == 2

/obj/vehicle/sealed/mecha/proc/has_part_warning()
	for(var/zone in part_integrity)
		if(part_severity(zone))
			return TRUE
	return wires?.is_cut(WIRE_ZAP)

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

/// Split one post-armor hit. Ambient hits pick a surviving part but never target equipment.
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
	if(!part_integrity[structural_zone])
		// An already destroyed mount exposes the hull, not its attached equipment.
		damage_part(BODY_ZONE_CHEST, damage, damage_flag)
		return

	if(structural_zone != BODY_ZONE_CHEST && part_integrity[BODY_ZONE_CHEST])
		var/local_fraction = (structural_zone == BODY_ZONE_HEAD || structural_zone == BODY_ZONE_PRECISE_GROIN) ? 0.7 : 0.8
		var/total = round(damage, DAMAGE_PRECISION)
		var/local_damage = min(part_integrity[structural_zone], round(total * local_fraction, DAMAGE_PRECISION))
		// Subtract only the HP the part can absorb. The hull also takes any overkill.
		damage_part(structural_zone, local_damage, damage_flag)
		damage_part(BODY_ZONE_CHEST, total - local_damage, damage_flag)
	else
		damage_part(structural_zone, damage, damage_flag)

	// Only the directly targeted module can be hit, once, at the original impact strength.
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
