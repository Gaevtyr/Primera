/datum/armor/mecha_golden_gardren_half
	melee = 80
	bullet = 70
	laser = 70
	energy = 40
	bomb = 60
	fire = 95
	acid = 95
	bio = 10
	wound = 10
	consume = 10

/obj/vehicle/sealed/mecha/golden_gardren_base
	abstract_type = /obj/vehicle/sealed/mecha/golden_gardren_base
	SET_BASE_PIXEL(-4, 0)
	max_integrity = 500
	armor_type = /datum/armor/mecha_golden_gardren_half
	mecha_flags = CAN_STRAFE | IS_ENCLOSED | HAS_LIGHTS | BEACON_TRACKABLE
	mech_type = EXOSUIT_MODULE_SAVANNAH
	max_temperature = 30000
	destruction_sleep_duration = 40
	exit_delay = 40
	equip_by_category = list(
		MECHA_L_ARM = /obj/item/mecha_parts/mecha_equipment/weapon/energy/laser,
		MECHA_R_ARM = /obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg,
		MECHA_UTILITY = list(/obj/item/mecha_parts/mecha_equipment/thrusters/ion, /obj/item/mecha_parts/mecha_equipment/repair_droid),
		MECHA_POWER = list(),
		MECHA_ARMOR = list(/obj/item/mecha_parts/mecha_equipment/armor/antiproj_armor_booster),
	)
	max_equip_by_category = list(
		MECHA_L_ARM = 1,
		MECHA_R_ARM = 1,
		MECHA_UTILITY = 3,
		MECHA_POWER = 1,
		MECHA_ARMOR = 1,
	)
	factory_cell_type = /obj/item/stock_parts/power_store/cell/infinite/abductor
	removable_cell = FALSE
	var/heavy_emergency_smoke = FALSE
	var/datum/golden_gardren_pai/pai_link
	var/summon_jets_active = FALSE
	COOLDOWN_DECLARE(transformation_cooldown)

// Golden carries the shield and targeting systems. Gardren carries the combat manipulators.
/obj/vehicle/sealed/mecha/golden/initialize_parts()
	set_part_capacities(hull = 130, targeting = 60, power = 80, arm = 60, leg = 55)

/obj/vehicle/sealed/mecha/gardren/initialize_parts()
	set_part_capacities(hull = 130, targeting = 40, power = 50, arm = 80, leg = 60)

/obj/vehicle/sealed/mecha/golden_gardren/initialize_parts()
	set_part_capacities(hull = 260, targeting = 100, power = 130, arm = 140, leg = 115)

/obj/vehicle/sealed/mecha/golden_gardren_base/Initialize(mapload, built_manually)
	. = ..()
	AddComponent(/datum/component/golden_gardren_ejection, heavy_emergency_smoke)
	RegisterSignal(src, COMSIG_CLICK_ALT_SECONDARY, PROC_REF(on_crew_eject_pai))
	RegisterSignal(src, COMSIG_MOUSEDROPPED_ONTO, PROC_REF(on_crew_link_pai))

/obj/vehicle/sealed/mecha/golden_gardren_base/update_overlays()
	. = ..()
	if(length(occupants) && COOLDOWN_FINISHED(src, transformation_cooldown))
		. += emissive_appearance(icon, "[base_icon_state]-glow", src, alpha = src.alpha)
	if(summon_jets_active)
		var/mutable_appearance/jets = mutable_appearance('modular_bandastation/golden_gardren/icons/summon_jets.dmi', base_icon_state)
		var/mutable_appearance/light = emissive_appearance(jets.icon, "[base_icon_state]-light", src)
		// Centre the 80 px exhaust frame on the tile, including the outboard nozzles.
		jets.pixel_x = -24 - base_pixel_x
		jets.pixel_y = -4
		light.pixel_x = jets.pixel_x
		light.pixel_y = jets.pixel_y
		. += jets
		. += light

/// The visor moves during the flick, so hide its stationary emissive overlay until the last frame.
/obj/vehicle/sealed/mecha/golden_gardren_base/proc/play_transformation(animation_state, duration)
	COOLDOWN_START(src, transformation_cooldown, duration)
	update_appearance(UPDATE_OVERLAYS)
	flick(animation_state, src)
	addtimer(CALLBACK(src, TYPE_PROC_REF(/atom, update_appearance), UPDATE_OVERLAYS), duration)

/obj/vehicle/sealed/mecha/golden_gardren_base/remove_occupant(mob/driver)
	. = ..()
	UnregisterSignal(driver, list(SIGNAL_ADDTRAIT(TRAIT_KNOCKEDOUT), SIGNAL_REMOVETRAIT(TRAIT_KNOCKEDOUT)))
	pai_link?.refresh()
	var/datum/component/golden_gardren_ejection/ejection = GetComponent(/datum/component/golden_gardren_ejection)
	ejection?.clear_landing_choice(driver)
	drop_unmanned_systems()

/obj/vehicle/sealed/mecha/golden_gardren_base/proc/drop_unmanned_systems()
	var/datum/component/golden_gardren_shield/shield = GetComponent(/datum/component/golden_gardren_shield)
	shield?.drop_if_unmanned()
	if(!return_amount_of_controllers_with_flag(VEHICLE_CONTROL_MELEE))
		golden_gardren_release_fist(src)

/obj/vehicle/sealed/mecha/golden_gardren_base/on_power_failure()
	. = ..()
	var/datum/component/golden_gardren_shield/shield = GetComponent(/datum/component/golden_gardren_shield)
	shield?.set_active(FALSE)
	golden_gardren_release_fist(src)

/obj/vehicle/sealed/mecha/golden_gardren_base/on_last_part_destroyed(damage_flag)
	var/datum/component/golden_gardren_ejection/ejection = GetComponent(/datum/component/golden_gardren_ejection)
	if(ejection && length(occupants))
		ejection.start_dying()
		return
	return ..()

/obj/vehicle/sealed/mecha/golden_gardren_base/take_damage(damage_amount, damage_type = BRUTE, damage_flag = "", sound_effect = TRUE, attack_dir, armour_penetration = 0)
	var/datum/component/golden_gardren_shield/shield = GetComponent(/datum/component/golden_gardren_shield)
	if(shield?.active && damage_amount > 0)
		damage_amount = shield.absorb(damage_amount, damage_type)
		if(damage_amount <= 0)
			return 0
	return ..()

/obj/vehicle/sealed/mecha/golden_gardren_base/user_unbuckle_mob(mob/living/buckled_mob, mob/user)
	if(golden_gardren_fist_intercept_unbuckle(src, buckled_mob, user))
		return null
	return ..()

/obj/vehicle/sealed/mecha/golden_gardren_base/on_mouseclick(mob/user, atom/target, list/modifiers)
	if(pai_link && IS_UNCONSCIOUS(user))
		return COMSIG_MOB_CANCEL_CLICKON
	if(ispAI(user))
		var/required_flags = LAZYACCESS(modifiers, MIDDLE_CLICK) ? VEHICLE_CONTROL_EQUIPMENT : (VEHICLE_CONTROL_MELEE | VEHICLE_CONTROL_EQUIPMENT)
		if(!(mecha_control_flags(user) & required_flags))
			return COMSIG_MOB_CANCEL_CLICKON
	var/datum/component/golden_gardren_ejection/ejection = GetComponent(/datum/component/golden_gardren_ejection)
	if(ejection?.handle_click(user, target))
		return COMSIG_MOB_CANCEL_CLICKON
	return ..()

/obj/vehicle/sealed/mecha/golden_gardren_base/atom_destruction()
	if(pai_link?.host == src)
		pai_link.eject_card()
	var/datum/component/golden_gardren_ejection/ejection = GetComponent(/datum/component/golden_gardren_ejection)
	ejection?.eject(destroying = TRUE)
	return ..()

/obj/vehicle/sealed/mecha/golden_gardren_base/add_occupant(mob/driver, control_flags, forced)
	. = ..()
	if(!.)
		return
	RegisterSignals(driver, list(SIGNAL_ADDTRAIT(TRAIT_KNOCKEDOUT), SIGNAL_REMOVETRAIT(TRAIT_KNOCKEDOUT)), PROC_REF(on_pai_seat_changed))
	pai_link?.refresh()

/obj/vehicle/sealed/mecha/golden_gardren_base/proc/on_pai_seat_changed()
	SIGNAL_HANDLER
	pai_link?.refresh()

/obj/vehicle/sealed/mecha/golden_gardren_base/auto_assign_occupant_flags(mob/occupant)
	if(occupant_amount() <= max_drivers)
		add_control_flags(occupant, FULL_MECHA_CONTROL)

/obj/vehicle/sealed/mecha/golden_gardren_base/proc/find_seat_occupant(control_flag)
	for(var/mob/occupant as anything in occupants)
		if(occupants[occupant] & control_flag)
			return occupant
	return null

/obj/vehicle/sealed/mecha/golden_gardren_base/proc/seat_operator(flags)
	var/mob/living/occupant = find_seat_occupant(flags)
	if(golden_gardren_pilot_ready(src, occupant))
		return occupant
	if(pai_link?.flags_for(src, pai_link.pai) & flags)
		return pai_link.pai
	return null

/obj/vehicle/sealed/mecha/golden_gardren_base/mecha_control_flags(mob/user)
	if(ispAI(user))
		return pai_link?.flags_for(src, user) || NONE
	if(pai_link && IS_UNCONSCIOUS(user))
		return NONE
	return ..()

/obj/vehicle/sealed/mecha/golden_gardren_base/is_driver(mob/user)
	return !!(mecha_control_flags(user) & VEHICLE_CONTROL_DRIVE)

/obj/vehicle/sealed/mecha/golden_gardren_base/return_controllers_with_flag(flag)
	if(!pai_link)
		return ..()
	. = list()
	for(var/mob/user as anything in occupants)
		if(mecha_control_flags(user) & flag)
			. += user
	if(pai_link.flags_for(src, pai_link.pai) & flag)
		. += pai_link.pai

/obj/vehicle/sealed/mecha/golden_gardren_base/return_amount_of_controllers_with_flag(flag)
	return pai_link ? length(return_controllers_with_flag(flag)) : ..()

/obj/vehicle/sealed/mecha/golden_gardren_base/proc/can_access_pai_port(mob/living/user)
	if(is_occupant(user))
		// The cockpit itself blocks hands and UI. Other restrictions still apply.
		return golden_gardren_pilot_ready(src, user) && !HAS_TRAIT_NOT_FROM(user, TRAIT_HANDS_BLOCKED, VEHICLE_TRAIT) && !HAS_TRAIT_NOT_FROM(user, TRAIT_UI_BLOCKED, TRAIT_HANDS_BLOCKED)
	if((mecha_flags & ID_LOCK_ON) && !allowed(user))
		return FALSE
	if(!dna_lock)
		return TRUE
	var/mob/living/carbon/carbon_user = user
	return istype(carbon_user) && carbon_user.dna?.unique_enzymes == dna_lock

/obj/vehicle/sealed/mecha/golden_gardren_base/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!istype(tool, /obj/item/pai_card))
		return ..()
	var/obj/item/pai_card/card = tool
	if(pai_link || !isturf(loc) || completely_disabled || get_integrity() <= 0 || golden_gardren_is_ejecting(src) || !can_access_pai_port(user))
		balloon_alert(user, "слот пИИ недоступен")
		return ITEM_INTERACT_BLOCKING
	if(!card.pai?.client || card.pai.stat != STABLE || card.pai.incapacitated || card.pai.holoform || card.pai.loc != card || card.pai.remote_control)
		balloon_alert(user, "нужен подключённый пИИ в кубе")
		return ITEM_INTERACT_BLOCKING
	if(!user.transferItemToLoc(card, src))
		return ITEM_INTERACT_BLOCKING
	new /datum/golden_gardren_pai(src, card)
	balloon_alert(user, "куб пИИ установлен")
	return ITEM_INTERACT_SUCCESS

/// Handle the cockpit control before the generic Alt-click mobility check.
/obj/vehicle/sealed/mecha/golden_gardren_base/proc/on_crew_eject_pai(datum/source, mob/user)
	SIGNAL_HANDLER
	if(pai_link?.host != src || !is_occupant(user))
		return NONE
	click_alt_secondary(user)
	return COMPONENT_CANCEL_CLICK_ALT_SECONDARY

/obj/vehicle/sealed/mecha/golden_gardren_base/click_alt_secondary(mob/user)
	if(pai_link?.host != src)
		return ..()
	if(!isliving(user) || user.incapacitated || (!is_occupant(user) && !Adjacent(user)) || !can_access_pai_port(user))
		return NONE
	pai_link.eject_card()
	balloon_alert(user, "куб пИИ извлечён")
	return CLICK_ACTION_SUCCESS

/obj/vehicle/sealed/mecha/golden_gardren_base/examine(mob/user)
	. = ..()
	if(pai_link?.host == src)
		. += span_notice("В разъёме установлен куб пИИ. Alt + ПКМ извлечёт куб.")
		if(!pai_link.combined && (!pai_link.golden || !pai_link.gardren))
			. += span_notice("Перетащите свободный соседний мех другой модели на этот, чтобы связать пару.")

/// Only an occupant pairing another chassis may use the cockpit instead of free hands.
/obj/vehicle/sealed/mecha/golden_gardren_base/proc/on_crew_link_pai(datum/source, obj/vehicle/sealed/mecha/golden_gardren_base/neighbor, mob/living/user)
	SIGNAL_HANDLER
	if(!istype(neighbor) || pai_link?.host != src || pai_link.combined || !is_occupant(user))
		return NONE
	try_link_pai(neighbor, user)
	return COMPONENT_CANCEL_MOUSEDROPPED_ONTO

/obj/vehicle/sealed/mecha/golden_gardren_base/mouse_drop_receive(atom/dropping, mob/living/user, params)
	if(!istype(dropping, /obj/vehicle/sealed/mecha/golden_gardren_base) || pai_link?.host != src || pai_link.combined)
		return ..()
	try_link_pai(dropping, user)

/// Both cockpit and external pairing require an adjacent, empty chassis accessible to the operator.
/obj/vehicle/sealed/mecha/golden_gardren_base/proc/try_link_pai(obj/vehicle/sealed/mecha/golden_gardren_base/neighbor, mob/living/user)
	if(!istype(user) || user.incapacitated || neighbor == src || !isturf(loc) || !isturf(neighbor.loc) || completely_disabled || neighbor.completely_disabled || !Adjacent(neighbor))
		return
	if(!can_access_pai_port(user) || (!is_occupant(user) && (!Adjacent(user) || !neighbor.Adjacent(user))))
		return
	if(!neighbor.can_access_pai_port(user) || neighbor.occupant_amount())
		balloon_alert(user, "для привязки нужен доступ к пустому меху")
		return
	var/obj/vehicle/sealed/mecha/golden/golden = istype(src, /obj/vehicle/sealed/mecha/golden) ? src : neighbor
	var/obj/vehicle/sealed/mecha/gardren/gardren = istype(src, /obj/vehicle/sealed/mecha/gardren) ? src : neighbor
	if(!istype(golden) || !istype(gardren) || !pai_link.connect_pair(golden, gardren))
		balloon_alert(user, "нужен свободный мех другой модели")
		return
	balloon_alert(user, "мехи связаны")

/obj/vehicle/sealed/mecha/golden_gardren_base/ui_status(mob/user, datum/ui_state/state)
	if(ispAI(user) && !mecha_control_flags(user))
		return UI_CLOSE
	if(pai_link && IS_UNCONSCIOUS(user))
		return UI_CLOSE
	return ..()

/obj/vehicle/sealed/mecha/golden_gardren_base/ui_data(mob/user)
	. = ..()
	if(ispAI(user) && mecha_control_flags(user))
		.["isoperator"] = TRUE

/obj/vehicle/sealed/mecha/golden_gardren_base/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	if(pai_link && ui?.user && IS_UNCONSCIOUS(ui.user))
		return FALSE
	if(ispAI(ui?.user))
		var/flags = mecha_control_flags(ui.user)
		if(!flags)
			return FALSE
		switch(action)
			if("select_module")
				return ..()
			if("toggle_safety", "equip_act")
				if(!(flags & VEHICLE_CONTROL_EQUIPMENT))
					return FALSE
				// Use equipment in place; maintenance and detachment require a physical operator.
				if(action == "equip_act" && !(params["gear_action"] in list("toggle", "reload")))
					return FALSE
			if("toggle_lights")
				if(!(flags & VEHICLE_CONTROL_DRIVE))
					return FALSE
			else
				return FALSE
	return ..()

/obj/vehicle/sealed/mecha/golden_gardren_base/proc/transfer_support_parts(obj/vehicle/sealed/mecha/golden_gardren_base/destination)
	for(var/obj/item/stock_parts/part in list(scanmod, capacitor, servo))
		part.forceMove(destination)
	locate_parts()
	destination.locate_parts()

/obj/vehicle/sealed/mecha/golden_gardren_base/proc/transfer_pilot(obj/vehicle/sealed/mecha/golden_gardren_base/destination, mob/living/pilot)
	if(!is_occupant(pilot) || pilot.loc != src)
		return FALSE
	SStgui.close_user_uis(pilot, src)
	if(!destination.mob_enter(pilot, silent = TRUE))
		return FALSE
	if(isAI(pilot))
		var/mob/living/silicon/ai/ai_pilot = pilot
		ai_pilot.eyeobj?.UnregisterSignal(src, COMSIG_MOVABLE_MOVED)
		mecha_flags &= ~SILICON_PILOT
		destination.mecha_flags |= SILICON_PILOT
		destination.bind_ai_controls(ai_pilot)
	pilot.update_mouse_pointer()
	destination.set_mouse_pointer()
	return TRUE

/obj/vehicle/sealed/mecha/golden_gardren_base/proc/get_machine_gun()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/gun = equip_by_category[MECHA_R_ARM]
	return istype(gun) ? gun : null

/// Fill the assembled gun, leaving excess rounds in the docked half until separation.
/proc/golden_gardren_transfer_ammo(obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/source, obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/destination)
	if(!source || !destination)
		return
	var/loaded = max(0, source.projectiles)
	var/magazine_space = max(0, initial(destination.projectiles) - destination.projectiles)
	var/reserve_space = max(0, destination.projectiles_cache_max - destination.projectiles_cache)
	var/transferred = min(loaded + source.projectiles_cache, magazine_space + reserve_space)
	if(transferred <= 0)
		return
	var/from_magazine = min(transferred, loaded)
	var/to_magazine = min(transferred, magazine_space)
	source.projectiles -= from_magazine
	source.projectiles_cache -= transferred - from_magazine
	destination.projectiles += to_magazine
	destination.projectiles_cache += transferred - to_magazine

/obj/item/mecha_parts/mecha_equipment/weapon/energy/laser/heavy/golden_gardren
	equip_cooldown = 1 SECONDS

/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/golden_gardren
	projectiles_cache = 900
	projectiles_cache_max = 1800
