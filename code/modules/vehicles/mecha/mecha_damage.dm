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

/// tries to repair any internal damage and plays fluff for it
/obj/vehicle/sealed/mecha/proc/try_repair_int_damage(mob/user, flag_to_heal)
	balloon_alert(user, get_int_repair_fluff_start(flag_to_heal))
	log_message("[key_name(user)] starting internal damage repair for flag [flag_to_heal]", LOG_MECHA)
	if(!do_after(user, 10 SECONDS, src))
		balloon_alert(user, get_int_repair_fluff_fail(flag_to_heal))
		log_message("Internal damage repair for flag [flag_to_heal] failed.", LOG_MECHA, color="red")
		return
	clear_internal_damage(flag_to_heal)
	balloon_alert(user, get_int_repair_fluff_end(flag_to_heal))
	log_message("Finished internal damage repair for flag [flag_to_heal]", LOG_MECHA)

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

/// Remaining structural health, in percent. Equipment keeps its own integrity when moved between mounts.
/obj/vehicle/sealed/mecha
	var/list/part_integrity = list(
		BODY_ZONE_HEAD = 100,
		BODY_ZONE_PRECISE_GROIN = 100,
		BODY_ZONE_L_ARM = 100,
		BODY_ZONE_R_ARM = 100,
		BODY_ZONE_L_LEG = 100,
		BODY_ZONE_R_LEG = 100,
	)

/// The groin is the power distribution compartment, separate from chest plating.
/obj/vehicle/sealed/mecha/proc/part_zone(zone)
	return zone == BODY_ZONE_PRECISE_GROIN ? zone : deprecise_zone(zone)

/obj/vehicle/sealed/mecha/proc/part_name(zone)
	switch(zone)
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
	if(isnull(remaining) || remaining > 50)
		return 0
	return remaining > 0 ? 1 : 2

/// Movement penalties apply to the current speed, including terrain and overclocking.
/obj/vehicle/sealed/mecha/proc/damaged_move_delay()
	var/leg_penalty = (part_severity(BODY_ZONE_L_LEG) + part_severity(BODY_ZONE_R_LEG)) * 0.25
	return modified_move_delay(movedelay * (1 + leg_penalty))

/obj/vehicle/sealed/mecha/proc/damaged_step_cost()
	return step_energy_drain * (1 + 0.5 * part_severity(BODY_ZONE_PRECISE_GROIN))

/// Only warn on a threshold crossing, even if a hit takes the part straight to zero.
/obj/vehicle/sealed/mecha/proc/damage_part(zone, damage)
	if(!part_integrity[zone])
		return
	var/old_severity = part_severity(zone)
	var/capacity = max(40, max_integrity * 0.35)
	part_integrity[zone] = max(0, round(part_integrity[zone] - 100 * damage / capacity, 0.1))
	var/severity = part_severity(zone)
	if(severity == old_severity)
		return
	var/message = "[part_name(zone)] — [severity == 2 ? "отказ" : "повреждение"]."
	to_chat(occupants, span_warning(message))
	log_message(message, LOG_MECHA, color = "red")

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
		if(!module.detachable && !istype(module, /obj/item/mecha_parts/mecha_equipment/thrusters))
			continue
		if(!module.is_broken())
			return module
	return null

/// Called once per targeted hit, with actual damage after shields, armour and facing.
/obj/vehicle/sealed/mecha/proc/try_damage_component(damage, def_zone)
	if(QDELETED(src) || !def_zone || damage < component_damage_threshold)
		return
	var/zone = part_zone(def_zone)
	damage_part(zone, damage)
	var/obj/item/mecha_parts/mecha_equipment/module = module_at_zone(zone)
	if(!module || !module.takes_module_damage || module.is_broken())
		return
	// Leave the module installed and repairable, even after a very large hit.
	module.take_damage(min(module.get_integrity() - 1, damage))

/// A field repair restores only the selected mount. It cannot fix the attached item.
/obj/vehicle/sealed/mecha/proc/repair_part(zone)
	if(!(zone in part_integrity) || part_integrity[zone] >= 100)
		return FALSE
	part_integrity[zone] = min(100, part_integrity[zone] + 20)
	return TRUE

/// Revalidate both the operator and the target after each interruptible repair step.
/obj/vehicle/sealed/mecha/proc/repair_part_from_cabin(mob/user, zone)
	if(!istext(zone) || !(zone in part_integrity) || !(user in occupants) || DOING_INTERACTION(user, src))
		return FALSE
	while(part_integrity[zone] < 100)
		if(!do_after(user, 1 SECONDS, src) || QDELETED(src) || !(user in occupants) || !repair_part(zone))
			return FALSE
	balloon_alert(user, "узел восстановлен")
	return TRUE
