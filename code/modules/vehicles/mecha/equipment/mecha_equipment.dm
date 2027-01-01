/**
 * Mecha Equipment
 * All mech equippables are currently childs of this
 */
/obj/item/mecha_parts/mecha_equipment
	name = "mecha equipment"
	icon = 'icons/obj/devices/mecha_equipment.dmi'
	abstract_type = /obj/item/mecha_parts/mecha_equipment
	icon_state = "mecha_equip"
	force = 5
	max_integrity = 300
	integrity_failure = 0.25
	/// Weapons are protected by their mounts. The item can still take normal damage when detached.
	var/takes_module_damage = TRUE
	/// Determines what "slot" this attachment will try to attach to on a mech
	var/equipment_slot = MECHA_WEAPON
	///Cooldown in ticks required between activations of the equipment
	var/equip_cooldown = 0
	///Whether you can turn this module on/off with a button
	var/can_be_toggled = FALSE
	///Whether you can trigger this module with a button (activation only)
	var/can_be_triggered = FALSE
	///Whether the module is currently active
	var/active = TRUE
	///Can we stack multiple types of the same item?
	var/unstackable = FALSE
	///Label used in the ui next to the Activate/Enable/Disable buttons
	var/active_label = "Status"
	///Chassis power cell quantity used on activation
	var/energy_drain = 0
	///Reference to mecha that this equipment is currently attached to
	var/obj/vehicle/sealed/mecha/chassis
	///Bitflag. Determines the range of the equipment.
	var/range = MECHA_MELEE
	/// Bitflag. Used by exosuit fabricator to assign sub-categories based on which exosuits can equip this.
	var/mech_flags = ALL
	///boolean: FALSE if this equipment can not be removed/salvaged
	var/detachable = TRUE
	///Boolean: whether a pacifist can use this equipment
	var/harmful = FALSE
	///Sound file: Sound to play when this equipment is destroyed while still attached to the mech
	var/destroy_sound = 'sound/vehicles/mecha/critdestr.ogg'
	///The action type to use for this equipment. Override for custom action buttons.
	var/action_type = /datum/action/vehicle/sealed/mecha/equipment

/obj/item/mecha_parts/mecha_equipment/Destroy()
	if(chassis)
		if(LAZYLEN(chassis.occupants))
			to_chat(chassis.occupants, "[icon2html(src, chassis.occupants)][span_danger("[src] is destroyed!")]")
			playsound(chassis, destroy_sound, 50)
		detach(get_turf(src))
		log_message("[src] is destroyed.", LOG_MECHA)
		chassis = null
	return ..()

/obj/item/mecha_parts/mecha_equipment/try_attach_part(mob/user, obj/vehicle/sealed/mecha/M, attach_right = FALSE)
	if(can_attach(M, attach_right, user))
		if(!user.temporarilyRemoveItemFromInventory(src))
			return ITEM_INTERACT_BLOCKING
		if(special_attaching_interaction(attach_right, M, user))
			return ITEM_INTERACT_SUCCESS //The rest is handled in the special interactions proc
		attach(M, attach_right)
		user.visible_message(span_notice("[user] attaches [src] to [M]."), span_notice("You attach [src] to [M]."))
		return ITEM_INTERACT_SUCCESS
	return ITEM_INTERACT_BLOCKING

/obj/item/mecha_parts/mecha_equipment/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(is_inoperable() && action != "detach" && action != "repair" && action != "eject")
		balloon_alert(usr, "оборудование неисправно!")
		return TRUE
	switch(action)
		if("detach")
			if(detachable)
				chassis.ui_selected_module_index = null
				detach(get_turf(src))
			. = TRUE
		if("toggle")
			if(can_be_toggled)
				set_active(!active)
			. = TRUE
		if("repair")
			if(!takes_module_damage || !chassis || !(usr in chassis.occupants) || get_integrity() >= max_integrity)
				return FALSE
			ui.close()
			return repair_from_cabin(usr)
	var/result = handle_ui_act(action,params,ui,state)
	if(result) //if handle_ui_act returned anything at all lets just return that instead
		. = result

/// called after ui_act, for custom ui act handling
/obj/item/mecha_parts/mecha_equipment/proc/handle_ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	SHOULD_CALL_PARENT(FALSE)


/// Also protect mounted weapons when explosions are forwarded to the contents of a chassis.
/obj/item/mecha_parts/mecha_equipment/take_damage(damage_amount, damage_type = BRUTE, damage_flag = "", sound_effect = TRUE, attack_dir, armour_penetration = 0)
	if(chassis && !takes_module_damage)
		return 0
	return ..()

/// Local hits stop before destruction. Even a badly damaged module can be detached and repaired.
/obj/item/mecha_parts/mecha_equipment/proc/is_broken()
	return takes_module_damage && get_integrity() <= max_integrity * integrity_failure

/// A replacement weapon inherits the condition of the arm, never the old weapon's damage.
/obj/item/mecha_parts/mecha_equipment/proc/mount_severity()
	if(!chassis || equipment_slot != MECHA_WEAPON)
		return 0
	if(chassis.equip_by_category[MECHA_L_ARM] == src)
		return chassis.part_severity(BODY_ZONE_L_ARM)
	if(chassis.equip_by_category[MECHA_R_ARM] == src)
		return chassis.part_severity(BODY_ZONE_R_ARM)
	return 0

/obj/item/mecha_parts/mecha_equipment/proc/is_inoperable()
	return is_broken() || mount_severity() == 2

/obj/item/mecha_parts/mecha_equipment/atom_break(damage_flag)
	. = ..()
	if(!chassis || get_integrity() <= 0)
		return
	if(can_be_toggled && active)
		set_active(FALSE)
		handle_ui_act("toggle")
	to_chat(chassis.occupants, span_danger("Отказ модуля: [src]."))
	playsound(chassis, destroy_sound, 50)
	log_message("Module offline.", LOG_MECHA, color = "red")

/// Do not carry an interrupted repair over to a different chassis or operator.
/obj/item/mecha_parts/mecha_equipment/proc/repair_from_cabin(mob/user)
	var/obj/vehicle/sealed/mecha/original_chassis = chassis
	if(!chassis || !(user in chassis.occupants) || DOING_INTERACTION(user, chassis))
		return FALSE
	while(get_integrity() < max_integrity)
		if(!do_after(user, 1 SECONDS, original_chassis))
			return FALSE
		if(QDELETED(src) || QDELETED(original_chassis) || chassis != original_chassis || !(user in chassis.occupants) || !(src in chassis.flat_equipment))
			return FALSE
		repair_damage(30)
	balloon_alert(user, "модуль восстановлен")
	return TRUE

/obj/item/mecha_parts/mecha_equipment/proc/get_equip_cooldown(atom/target)
	var/multiplier = 1
	if(chassis && equipment_slot == MECHA_WEAPON)
		multiplier += 0.25 * chassis.part_severity(BODY_ZONE_HEAD) + 0.5 * mount_severity()
	if(takes_module_damage && get_integrity() <= max_integrity * 0.5)
		multiplier += 0.5
	return equip_cooldown * multiplier

/**
 * Checks whether this mecha equipment can be active
 * Returns a bool
 * Arguments:
 * * target: atom we are activating/clicked on
 */
/obj/item/mecha_parts/mecha_equipment/proc/action_checks(atom/target)
	if(!target)
		return FALSE
	if(!chassis)
		return FALSE
	if(!active)
		return FALSE
	if(energy_drain && !chassis?.has_charge(energy_drain))
		return FALSE
	if(chassis.is_currently_ejecting)
		return FALSE
	if(chassis.equipment_disabled)
		to_chat(chassis.occupants, span_warning("Error -- Equipment control unit is unresponsive."))
		return FALSE
	if(is_inoperable())
		to_chat(chassis.occupants, span_warning("Модуль или его крепление неисправны."))
		return FALSE
	if(TIMER_COOLDOWN_RUNNING(chassis, COOLDOWN_MECHA_EQUIPMENT(type)))
		return FALSE
	return TRUE

/obj/item/mecha_parts/mecha_equipment/proc/action(mob/source, atom/target, list/modifiers)
	TIMER_COOLDOWN_START(chassis, COOLDOWN_MECHA_EQUIPMENT(type), get_equip_cooldown(target))//Cooldown is on the MECH so people dont bypass it by switching equipment
	SEND_SIGNAL(source, COMSIG_MOB_USED_MECH_EQUIPMENT, chassis)
	chassis.use_energy(energy_drain)
	return TRUE

/**
 * Cooldown proc variant for using do_afters between activations instead of timers
 * Example of usage is mech drills, rcds
 * arguments:
 * * target: targeted atom for action activation
 * * user: occupant to display do after for
 * * interaction_key: interaction key to pass to [/proc/do_after]
 * * flags: bitfield for different checks on do_after_checks
 */
/obj/item/mecha_parts/mecha_equipment/proc/do_after_cooldown(atom/target, mob/user, interaction_key, flags)
	if(!chassis)
		return FALSE
	chassis.use_energy(energy_drain)
	return do_after(user, get_equip_cooldown(target), target, extra_checks = CALLBACK(src, PROC_REF(do_after_checks), target, flags), interaction_key = interaction_key)

///Do after wrapper for mecha equipment
/obj/item/mecha_parts/mecha_equipment/proc/do_after_mecha(atom/target, mob/user, delay, flags)
	return do_after(user, delay, target, extra_checks = CALLBACK(src, PROC_REF(do_after_checks), target, flags))

/// do after checks for the mecha equipment do afters
/obj/item/mecha_parts/mecha_equipment/proc/do_after_checks(atom/target, flags = MECH_DO_AFTER_DIR_CHANGE_FLAG)
	. = TRUE

	if(!chassis || is_inoperable())
		return FALSE

	if(flags & MECH_DO_AFTER_DIR_CHANGE_FLAG && !(get_dir(chassis, target) & chassis.dir))
		return FALSE

	if(flags & MECH_DO_AFTER_ADJACENCY_FLAG && !(chassis.Adjacent(target)))
		return FALSE

/obj/item/mecha_parts/mecha_equipment/proc/can_attach(obj/vehicle/sealed/mecha/mech, attach_right = FALSE, mob/user)
	return default_can_attach(mech, attach_right, user)

/obj/item/mecha_parts/mecha_equipment/proc/default_can_attach(obj/vehicle/sealed/mecha/mech, attach_right = FALSE, mob/user)
	if(!(mech_flags & mech.mech_type))
		to_chat(user, span_warning("\The [src] is incompatible with [mech]!"))
		return FALSE
	if(equipment_slot == MECHA_WEAPON)
		if(attach_right)
			// We need to check for length in case a mech doesn't support any arm attachments at all
			if((!isnull(mech.equip_by_category[MECHA_R_ARM]) || !mech.max_equip_by_category[MECHA_R_ARM]) && (!special_attaching_interaction(attach_right, mech, user, checkonly = TRUE)))
				to_chat(user, span_warning("\The [mech]'s right arm is full![mech.equip_by_category[MECHA_L_ARM] || !mech.max_equip_by_category[MECHA_L_ARM] ? "" : " Try left arm!"]"))
				return FALSE
		else
			if((!isnull(mech.equip_by_category[MECHA_L_ARM]) || !mech.max_equip_by_category[MECHA_L_ARM]) && (!special_attaching_interaction(attach_right, mech, user, checkonly = TRUE)))
				to_chat(user, span_warning("\The [mech]'s left arm is full![mech.equip_by_category[MECHA_R_ARM] || !mech.max_equip_by_category[MECHA_R_ARM] ? "" : " Try right arm!"]"))
				return FALSE
		return TRUE
	if(unstackable)
		var/list/obj/item/mecha_parts/mecha_equipment/contents = mech.equip_by_category[equipment_slot]
		for(var/obj/equipment as anything in contents)
			if(src.type == equipment.type)
				to_chat(user, span_warning("You can't stack more of this item ontop itself!"))
				return FALSE

	if(length(mech.equip_by_category[equipment_slot]) == mech.max_equip_by_category[equipment_slot])
		to_chat(user, span_warning("This equipment slot is already full!"))
		return FALSE
	return TRUE

/**
 * Special Attaching Interaction, used to bypass normal attachment procs.
 *
 * If an equipment needs to bypass the regular chain of events, this proc can be used to allow for that. If used, it
 * must handle actually calling attach(), as well as any feedback to the user.
 * Args:
 * * attach_right: True if attaching the the right-hand equipment slot, false otherwise.
 * * mech: ref to the mecha that we're attaching onto.
 * * user: ref to the mob doing the attaching
 * * checkonly: check if we are able to handle the attach procedure ourselves, but don't actually do it yet.
 */
/obj/item/mecha_parts/mecha_equipment/proc/special_attaching_interaction(attach_right = FALSE, obj/vehicle/sealed/mecha/mech, mob/user, checkonly = FALSE)
	return FALSE

/obj/item/mecha_parts/mecha_equipment/proc/attach(obj/vehicle/sealed/mecha/new_mecha, attach_right = FALSE)
	LAZYADD(new_mecha.flat_equipment, src)
	var/to_equip_slot = equipment_slot
	if(equipment_slot == MECHA_WEAPON)
		if(attach_right)
			to_equip_slot = MECHA_R_ARM
		else
			to_equip_slot = MECHA_L_ARM
	if(islist(new_mecha.equip_by_category[to_equip_slot]))
		new_mecha.equip_by_category[to_equip_slot] += src
	else
		new_mecha.equip_by_category[to_equip_slot] = src
	chassis = new_mecha
	SEND_SIGNAL(src, COMSIG_MECHA_EQUIPMENT_ATTACHED)
	forceMove(new_mecha)
	log_message("[src] initialized.", LOG_MECHA)
	chassis.on_equipment_attach(src)

/**
 * called to detach this equipment
 * Args:
 * * moveto: optional target to move this equipment to
 */
/obj/item/mecha_parts/mecha_equipment/proc/detach(atom/moveto)
	chassis.on_equipment_detach(src)
	moveto = moveto || get_turf(chassis)
	forceMove(moveto)
	playsound(chassis, 'sound/items/weapons/tap.ogg', 50, TRUE)
	LAZYREMOVE(chassis.flat_equipment, src)
	var/to_unequip_slot = equipment_slot
	if(equipment_slot == MECHA_WEAPON)
		if(chassis.equip_by_category[MECHA_R_ARM] == src)
			to_unequip_slot = MECHA_R_ARM
		else
			to_unequip_slot = MECHA_L_ARM
	if(islist(chassis.equip_by_category[to_unequip_slot]))
		chassis.equip_by_category[to_unequip_slot] -= src
	else
		chassis.equip_by_category[to_unequip_slot] = null
	SEND_SIGNAL(src, COMSIG_MECHA_EQUIPMENT_DETACHED)
	log_message("[src] removed from equipment.", LOG_MECHA)
	chassis = null

/obj/item/mecha_parts/mecha_equipment/proc/set_active(active)
	src.active = active

/obj/item/mecha_parts/mecha_equipment/log_message(message, message_type=LOG_GAME, color=null, log_globally, list/data)
	if(chassis)
		return chassis.log_message("ATTACHMENT: [src] [message]", message_type, color)
	return ..()

/**
 * ## get_snowflake_data
 * handles the returning of snowflake data required by the UI of the mecha
 * not the prettiest of procs honeslty
 * returns:
 * * an assoc list
 * * must include an list("snowflake_id" = snowflake_id)
 */
/obj/item/mecha_parts/mecha_equipment/proc/get_snowflake_data()
	return list()

/**
 * Proc for reloading weapons from HTML UI or by AI
 * note that this is old and likely broken code
 */
/obj/item/mecha_parts/mecha_equipment/proc/rearm()
	return FALSE

/// AI mech pilot: returns TRUE if the Ai should try to reload the mecha
/obj/item/mecha_parts/mecha_equipment/proc/needs_rearm()
	return FALSE

