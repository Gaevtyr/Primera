#define GOLDEN_GARDREN_CRITICAL_INTEGRITY 0.3

/obj/vehicle/sealed/mecha/golden_gardren
	parent_type = /obj/vehicle/sealed/mecha/golden_gardren_base
	name = "\improper Golden-Gardren"
	desc = "Громадная боевая машина: Голден сидит в люке Гардрена, как голова на плечах, и возвышается над обычными мехами. Управляется двумя пилотами."
	icon = 'modular_bandastation/golden_gardren/icons/golden_gardren.dmi'
	icon_state = "golden_gardren"
	base_icon_state = "golden_gardren"
	SET_BASE_PIXEL(-16, 0)
	movedelay = 3
	max_integrity = 1186
	armor_type = /datum/armor/mecha_golden_gardren
	force = 45
	max_occupants = 2
	equipment_action_control_flag = VEHICLE_CONTROL_EQUIPMENT
	heavy_emergency_smoke = TRUE
	wreckage = /obj/structure/mecha_wreckage/golden_gardren
	equip_by_category = list(
		MECHA_L_ARM = /obj/item/mecha_parts/mecha_equipment/weapon/energy/laser/heavy/golden_gardren,
		MECHA_R_ARM = /obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/golden_gardren,
		MECHA_UTILITY = list(/obj/item/mecha_parts/mecha_equipment/thrusters/ion, /obj/item/mecha_parts/mecha_equipment/repair_droid),
		MECHA_POWER = list(),
		MECHA_ARMOR = list(/obj/item/mecha_parts/mecha_equipment/armor/antiproj_armor_booster),
	)
	var/obj/vehicle/sealed/mecha/golden/docked_golden
	var/obj/vehicle/sealed/mecha/gardren/docked_gardren
	/// Alternate the two footfalls independently for each assembled frame.
	var/left_step = FALSE

/datum/armor/mecha_golden_gardren
	melee = 90
	bullet = 80
	laser = 80
	energy = 80
	bomb = 80
	fire = 95
	acid = 95
	bio = 10
	wound = 10
	consume = 80

/obj/vehicle/sealed/mecha/golden_gardren/Initialize(mapload, built_manually)
	. = ..()
	AddComponent(/datum/component/golden_gardren_shield, 600, 2, 16, 20)
	AddComponent(/datum/component/golden_gardren_phasing)
	AddComponent(/datum/component/golden_gardren_fist, 32)

/obj/vehicle/sealed/mecha/golden_gardren/Destroy()
	var/datum/component/golden_gardren_ejection/ejection = GetComponent(/datum/component/golden_gardren_ejection)
	ejection?.eject(use_capsules = FALSE)
	QDEL_NULL(docked_golden)
	QDEL_NULL(docked_gardren)
	return ..()

/obj/vehicle/sealed/mecha/golden_gardren/play_stepsound()
	if((mecha_flags & QUIET_STEPS) || moving_diagonally == SECOND_DIAG_STEP || !isturf(loc) || !has_gravity(loc))
		return
	left_step = !left_step
	var/footfall = left_step ? 'modular_bandastation/golden_gardren/sound/step_left.ogg' : 'modular_bandastation/golden_gardren/sound/step_right.ogg'
	playsound(src, footfall, 40, TRUE, frequency = get_rand_frequency_low_range())

/obj/vehicle/sealed/mecha/golden_gardren/generate_actions()
	. = ..()
	initialize_passenger_action_type(/datum/action/vehicle/sealed/mecha/golden_gardren_swap_seat)
	initialize_passenger_action_type(/datum/action/vehicle/sealed/mecha/golden_gardren_emergency_eject)
	initialize_passenger_action_type(/datum/action/vehicle/sealed/mecha/golden_gardren_separate)
	initialize_controller_action_type(/datum/action/vehicle/sealed/mecha/golden_gardren_phasing, VEHICLE_CONTROL_DRIVE)
	initialize_controller_action_type(/datum/action/vehicle/sealed/mecha/golden_gardren_fist, VEHICLE_CONTROL_MELEE)
	initialize_controller_action_type(/datum/action/vehicle/sealed/mecha/golden_gardren_fist_squeeze, VEHICLE_CONTROL_MELEE)
	initialize_controller_action_type(/datum/action/vehicle/sealed/mecha/mech_view_stats, VEHICLE_CONTROL_EQUIPMENT)
	initialize_controller_action_type(/datum/action/vehicle/sealed/mecha/golden_gardren_shield, VEHICLE_CONTROL_EQUIPMENT)
	initialize_controller_action_type(/datum/action/vehicle/sealed/mecha/ivanov_strike/golden_gardren, VEHICLE_CONTROL_EQUIPMENT)

/obj/vehicle/sealed/mecha/golden_gardren/auto_assign_occupant_flags(mob/new_occupant)
	if(!find_seat_occupant(VEHICLE_CONTROL_DRIVE))
		add_control_flags(new_occupant, GOLDEN_GARDREN_MAIN_SEAT)
	else
		add_control_flags(new_occupant, GOLDEN_GARDREN_WEAPONS_SEAT)

/obj/vehicle/sealed/mecha/golden_gardren/proc/assign_seat(mob/occupant, main_seat)
	var/seat_flags = main_seat ? GOLDEN_GARDREN_MAIN_SEAT : GOLDEN_GARDREN_WEAPONS_SEAT
	if(!is_occupant(occupant) || occupants[occupant] == seat_flags)
		return
	remove_control_flags(occupant, ALL)
	remove_all_equipment_actions(occupant)
	add_control_flags(occupant, seat_flags)
	generate_equipment_actions(occupant)
	pai_link?.refresh()
	drop_unmanned_systems()
	update_appearance()

/obj/vehicle/sealed/mecha/golden_gardren/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	var/mob/user = ui?.user
	if(user && is_occupant(user))
		var/static/list/weapons_seat_actions = list("select_module", "equip_act", "toggle_safety")
		if(occupants[user] & VEHICLE_CONTROL_SETTINGS)
			if(action == "equip_act")
				return FALSE
		else if(!(action in weapons_seat_actions))
			return FALSE
	return ..()

/obj/vehicle/sealed/mecha/golden_gardren/take_damage(damage_amount, damage_type = BRUTE, damage_flag = "", sound_effect = TRUE, attack_dir, armour_penetration = 0)
	var/critical_integrity = max_integrity * GOLDEN_GARDREN_CRITICAL_INTEGRITY
	var/was_above_critical = get_integrity() > critical_integrity
	. = ..()
	if(was_above_critical && !QDELETED(src) && get_integrity() > 0 && get_integrity() <= critical_integrity)
		log_message("Integrity critical.", LOG_MECHA)
		to_chat(occupants, span_userdanger("КРИТИЧЕСКИЕ ПОВРЕЖДЕНИЯ! Корпус вот-вот разрушится — готовьтесь к аварийному катапультированию."))
		playsound(src, 'sound/machines/warning-buzzer.ogg', 75, FALSE)

/obj/vehicle/sealed/mecha/golden_gardren/proc/assemble(obj/vehicle/sealed/mecha/golden/golden, obj/vehicle/sealed/mecha/gardren/gardren, mob/living/golden_pilot, mob/living/gardren_pilot)
	if(golden_pilot == gardren_pilot || !golden_gardren_pilot_ready(golden, golden_pilot) || !golden_gardren_pilot_ready(gardren, gardren_pilot) || golden_gardren_pairing_blocker(golden, gardren))
		return FALSE
	var/datum/golden_gardren_pai/link = golden.pai_link || gardren.pai_link
	var/mob/living/gardren_crew = gardren.find_seat_occupant(VEHICLE_CONTROL_DRIVE)
	var/mob/living/golden_crew = golden.find_seat_occupant(VEHICLE_CONTROL_DRIVE)
	if(link)
		link.transferring = TRUE
	var/gardren_transferred = !gardren_crew || gardren.transfer_pilot(src, gardren_crew)
	if(!gardren_transferred || (golden_crew && !golden.transfer_pilot(src, golden_crew)))
		if(gardren_transferred && gardren_crew)
			transfer_pilot(gardren, gardren_crew)
		link?.finish_transfer()
		return FALSE
	var/remaining = COOLDOWN_TIMELEFT(golden, frame_strike_cooldown)
	if(remaining > 0)
		S_TIMER_COOLDOWN_START(src, COOLDOWN_MECHA_MISSILE_STRIKE, remaining)
	var/datum/component/golden_gardren_shield/shield = GetComponent(/datum/component/golden_gardren_shield)
	shield.restore_frame_charge(golden)
	assign_seat(gardren_crew, main_seat = TRUE)
	assign_seat(golden_crew, main_seat = FALSE)

	// Both cabins remain in use. Calling set_cabin_seal here would draw air from outside.
	cabin_volume = golden.cabin_air.return_volume() + gardren.cabin_air.return_volume()
	cabin_air.volume = cabin_volume
	cabin_sealed = golden.cabin_sealed
	cabin_air.merge(golden.cabin_air.remove_ratio(1))
	cabin_air.merge(gardren.cabin_air.remove_ratio(1))
	update_cabin_seal_buttons(FALSE)

	if(!cell)
		cell = new factory_cell_type(src)
	gardren.transfer_support_parts(src)
	for(var/obj/item/mecha_parts/mecha_equipment/equipment as anything in flat_equipment)
		equipment.detachable = FALSE
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/gun = get_machine_gun()
	if(gun)
		gun.projectiles = 0
		gun.projectiles_cache = 0
		golden_gardren_transfer_ammo(golden.get_machine_gun(), gun)
		golden_gardren_transfer_ammo(gardren.get_machine_gun(), gun)

	max_integrity = golden.max_integrity + gardren.max_integrity
	for(var/zone in part_integrity)
		part_capacity[zone] = golden.part_capacity[zone] + gardren.part_capacity[zone]
		part_integrity[zone] = golden.part_integrity[zone] + gardren.part_integrity[zone]
	sync_part_integrity()

	dock_component(golden)
	dock_component(gardren)
	docked_golden = golden
	docked_gardren = gardren
	link?.merge_into(src, golden, gardren, golden_pilot, gardren_pilot)
	if(remaining > 0)
		golden_gardren_update_buttons(src, /datum/action/vehicle/sealed/mecha/ivanov_strike/golden_gardren)
	diag_hud_set_mechhealth()
	update_appearance()
	log_message("Combined from [golden] ([key_name(golden_pilot)]) and [gardren] ([key_name(gardren_pilot)]).", LOG_MECHA)
	return TRUE

/// Preserve expiring state across frame recreation and drop player-installed parts before deletion.
/obj/vehicle/sealed/mecha/golden_gardren/proc/store_frame_state(obj/vehicle/sealed/mecha/golden/golden)
	var/remaining = S_TIMER_COOLDOWN_TIMELEFT(src, COOLDOWN_MECHA_MISSILE_STRIKE)
	if(remaining > 0)
		COOLDOWN_START(golden, frame_strike_cooldown, remaining)
		var/strike_timer = TIMER_COOLDOWN_RUNNING(src, COOLDOWN_MECHA_MISSILE_STRIKE)
		S_TIMER_COOLDOWN_RESET(src, COOLDOWN_MECHA_MISSILE_STRIKE)
		deltimer(strike_timer)
	var/datum/component/golden_gardren_shield/shield = GetComponent(/datum/component/golden_gardren_shield)
	shield.set_active(FALSE)
	golden.frame_shield_charge = shield.charge
	golden.frame_shield_recharge_at = max(world.time, shield.recharge_cooldown)
	golden.frame_shield_toggle_at = shield.toggle_cooldown

	var/turf/drop_turf = get_turf(src)
	for(var/obj/item/mecha_parts/mecha_equipment/equipment as anything in flat_equipment?.Copy())
		if(equipment.detachable)
			equipment.detach(drop_turf)
	for(var/obj/item/mecha_parts/mecha_tracking/tracker as anything in trackers)
		tracker.chassis = null
		tracker.forceMove(drop_turf)
	trackers.Cut()

/obj/vehicle/sealed/mecha/golden_gardren/proc/dock_component(obj/vehicle/sealed/mecha/component)
	golden_gardren_release_fist(component)
	var/datum/component/golden_gardren_shield/shield = component.GetComponent(/datum/component/golden_gardren_shield)
	shield?.set_active(FALSE)
	// These modules process independently of their chassis.
	for(var/obj/item/mecha_parts/mecha_equipment/equipment as anything in component.flat_equipment)
		if(istype(equipment, /obj/item/mecha_parts/mecha_equipment/air_tank))
			var/obj/item/mecha_parts/mecha_equipment/air_tank/tank = equipment
			tank.disconnect_air()
			STOP_PROCESSING(SSobj, tank)
		else if(equipment.active && (istype(equipment, /obj/item/mecha_parts/mecha_equipment/repair_droid) || istype(equipment, /obj/item/mecha_parts/mecha_equipment/generator)))
			equipment.set_active(FALSE)
			equipment.handle_ui_act("toggle")
	var/datum/component/golden_gardren_phasing/phasing = component.GetComponent(/datum/component/golden_gardren_phasing)
	phasing?.set_active(FALSE)
	if(component.mecha_flags & LIGHTS_ON)
		component.toggle_lights()
	component.forceMove(src)
	component.completely_disabled = TRUE
	GLOB.mechas_list -= component
	STOP_PROCESSING(SSobj, component)
	RegisterSignal(component, COMSIG_QDELETING, PROC_REF(on_docked_component_deleted))

/obj/vehicle/sealed/mecha/golden_gardren/proc/on_docked_component_deleted(datum/source)
	SIGNAL_HANDLER
	if(source == docked_golden)
		docked_golden = null
	else if(source == docked_gardren)
		docked_gardren = null

/obj/structure/mecha_wreckage/golden_gardren
	name = "\improper Golden-Gardren wreckage"
	desc = "Груда искорёженного золочёного металла — всё, что осталось от Голден-Гардрена. Восстановить невозможно, но что-то ещё можно снять."
	icon = 'modular_bandastation/golden_gardren/icons/golden_gardren.dmi'
	icon_state = "golden_gardren-broken"
	SET_BASE_PIXEL(-16, 0)
	welder_salvage = list(/obj/item/stack/sheet/mineral/gold, /obj/item/stack/sheet/plasteel, /obj/item/stack/sheet/iron, /obj/item/stack/rods)
	salvage_num = 8

#undef GOLDEN_GARDREN_CRITICAL_INTEGRITY
