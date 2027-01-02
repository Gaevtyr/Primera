#define GOLDEN_GARDREN_RETRACT_TIME (0.8 SECONDS)
#define GOLDEN_GARDREN_UNDOCK_TIME (1.4 SECONDS)

/datum/action/vehicle/sealed/mecha/golden_gardren_separate
	name = "Разделение"
	desc = "Разделиться на Голдена и Гардрена. Нужны подтверждение обоих пилотов и свободная клетка рядом."
	button_icon = 'modular_bandastation/golden_gardren/icons/actions.dmi'
	button_icon_state = "separate"

/datum/action/vehicle/sealed/mecha/golden_gardren_separate/Trigger(mob/clicker, trigger_flags)
	. = ..()
	if(. && istype(chassis, /obj/vehicle/sealed/mecha/golden_gardren) && golden_gardren_pilot_ready(chassis, owner))
		INVOKE_ASYNC(GLOBAL_PROC, GLOBAL_PROC_REF(golden_gardren_try_separate), chassis, owner)

/obj/vehicle/sealed/mecha/golden_gardren/proc/separate_blocker(ignore_busy = FALSE, check_exit = TRUE)
	if(QDELETED(docked_golden) || QDELETED(docked_gardren))
		return "этот мех нельзя разделить"
	if(!isturf(loc))
		return "здесь нельзя разделиться"
	if(get_integrity() <= 0 || completely_disabled || power_failed)
		return "мех неисправен"
	if(is_currently_ejecting || golden_gardren_is_ejecting(src) || !COOLDOWN_FINISHED(src, transformation_cooldown) || (!ignore_busy && (src in GLOB.golden_gardren_busy)))
		return "мех занят"
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/gun = get_machine_gun()
	if(gun?.firing_burst)
		return "дождитесь окончания пулемётной очереди"
	var/mob/living/pilot = seat_operator(VEHICLE_CONTROL_DRIVE)
	var/mob/living/gunner = seat_operator(VEHICLE_CONTROL_EQUIPMENT)
	if(!pilot || !gunner || pilot == gunner)
		return "для разделения нужны два оператора, способных управлять"
	if(check_exit && !golden_gardren_find_exit_turf(src, first_available = TRUE))
		return "нет места для разделения"
	return null

/proc/golden_gardren_try_separate(obj/vehicle/sealed/mecha/golden_gardren/combined, mob/living/initiator)
	if(QDELETED(combined) || !golden_gardren_pilot_ready(combined, initiator))
		return
	var/blocker = combined.separate_blocker()
	if(blocker)
		combined.balloon_alert(initiator, blocker)
		return
	var/mob/living/pilot = combined.seat_operator(VEHICLE_CONTROL_DRIVE)
	var/mob/living/gunner = combined.seat_operator(VEHICLE_CONTROL_EQUIPMENT)
	if(initiator != pilot && initiator != gunner)
		return
	var/mob/living/partner = initiator == pilot ? gunner : pilot
	var/pai_revision = combined.pai_link?.revision
	GLOB.golden_gardren_busy += combined
	var/datum/callback/recheck = CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(golden_gardren_separate_recheck), combined, pilot, gunner, pai_revision)
	var/failure = golden_gardren_confirm_pair(initiator, partner, "Разделение", recheck)
	if(!failure)
		combined.play_transformation("golden_gardren-retract", GOLDEN_GARDREN_RETRACT_TIME)
		playsound(combined, 'modular_bandastation/golden_gardren/sound/retract.ogg', 75, FALSE)
		sleep(GOLDEN_GARDREN_RETRACT_TIME)
		var/blockage = recheck.Invoke()
		if(blockage)
			failure = "Разделение сорвалось: [blockage]."
			if(!QDELETED(combined) && length(combined.occupants))
				combined.play_transformation("golden_gardren-deploy", GOLDEN_GARDREN_RETRACT_TIME)
	GLOB.golden_gardren_busy -= combined
	if(failure)
		golden_gardren_notify(list(initiator, partner), failure)
		return
	if(!combined.disassemble())
		golden_gardren_notify(list(initiator, partner), "Разделение сорвалось: нет места для Голдена.")

/proc/golden_gardren_separate_recheck(obj/vehicle/sealed/mecha/golden_gardren/combined, mob/living/pilot, mob/living/gunner, pai_revision)
	if(QDELETED(combined) || combined.seat_operator(VEHICLE_CONTROL_DRIVE) != pilot || combined.seat_operator(VEHICLE_CONTROL_EQUIPMENT) != gunner || ((ispAI(pilot) || ispAI(gunner)) && combined.pai_link?.revision != pai_revision))
		return "пилоты сменились или утратили возможность управлять"
	return combined.separate_blocker(ignore_busy = TRUE)

/obj/vehicle/sealed/mecha/golden_gardren/proc/disassemble()
	if(separate_blocker(check_exit = FALSE))
		return FALSE
	var/turf/frame_turf = get_turf(src)
	var/turf/golden_turf = golden_gardren_find_exit_turf(src)
	if(!golden_turf)
		return FALSE
	var/obj/vehicle/sealed/mecha/golden/golden = docked_golden
	var/obj/vehicle/sealed/mecha/gardren/gardren = docked_gardren
	var/mob/living/main_pilot = find_seat_occupant(VEHICLE_CONTROL_DRIVE)
	var/mob/living/gunner = find_seat_occupant(VEHICLE_CONTROL_EQUIPMENT)
	var/datum/golden_gardren_pai/link = pai_link
	var/obj/vehicle/sealed/mecha/golden_gardren_base/pai_destination
	if(link)
		var/flags = link.flags_for(src, link.pai)
		if(flags)
			pai_destination = flags & VEHICLE_CONTROL_DRIVE ? gardren : golden
		link.transferring = TRUE

	undock_component(gardren, frame_turf)
	undock_component(golden, golden_turf)
	transfer_support_parts(gardren)
	return_machine_gun_ammo(golden, gardren, frame_turf)
	store_frame_state(golden)
	gardren.copy_part_condition(src)
	golden.copy_part_condition(src)

	if(main_pilot)
		transfer_pilot(gardren, main_pilot)
	if(gunner)
		transfer_pilot(golden, gunner)
	// Divide the current mixture by cabin volume, including any loss or refill while docked.
	var/total_volume = golden.cabin_air.return_volume() + gardren.cabin_air.return_volume()
	golden.cabin_air.merge(cabin_air.remove_ratio(golden.cabin_air.return_volume() / total_volume))
	gardren.cabin_air.merge(cabin_air.remove_ratio(1))
	for(var/obj/vehicle/sealed/mecha/component as anything in list(golden, gardren))
		component.cabin_sealed = cabin_sealed
		var/obj/item/mecha_parts/mecha_equipment/air_tank/tank = locate() in component.equip_by_category[MECHA_UTILITY]
		component.update_cabin_seal_buttons(tank?.active)
	link?.split_from_frame(pai_destination)
	for(var/mob/living/leftover as anything in occupants?.Copy())
		mob_exit(leftover, silent = TRUE)

	gardren.setDir(dir)
	golden.setDir(dir)
	// Match the last retraction frame, then clear the collar before jumping to the selected turf.
	var/offset_x = (frame_turf.x - golden_turf.x) * ICON_SIZE_X
	var/offset_y = (frame_turf.y - golden_turf.y) * ICON_SIZE_Y
	var/original_layer = golden.layer
	golden.layer = gardren.layer - 0.01
	golden.pixel_x = golden.base_pixel_x + offset_x
	golden.pixel_y = golden.base_pixel_y + offset_y + 6
	golden.play_transformation("golden-undock", GOLDEN_GARDREN_UNDOCK_TIME)
	gardren.play_transformation("gardren-undock", GOLDEN_GARDREN_UNDOCK_TIME)
	animate(golden, time = 0.1 SECONDS)
	animate(pixel_y = golden.base_pixel_y + offset_y + 32, time = 0.3 SECONDS, easing = SINE_EASING)
	animate(pixel_x = golden.base_pixel_x + offset_x * 0.6, pixel_y = golden.base_pixel_y + max(offset_y, offset_y / 2) + 40, layer = original_layer, time = 0.3 SECONDS, easing = QUAD_EASING | EASE_OUT)
	animate(pixel_x = golden.base_pixel_x, pixel_y = golden.base_pixel_y, time = 0.4 SECONDS, easing = QUAD_EASING | EASE_IN)
	gardren.visible_message(span_notice("[golden.declent_ru(NOMINATIVE)] спрыгивает с плеч [gardren.declent_ru(GENITIVE)]!"))
	playsound(golden, 'modular_bandastation/golden_gardren/sound/undock.ogg', 75, FALSE)
	log_message("Separated into [golden] and [gardren].", LOG_MECHA)
	qdel(src)
	return TRUE

/obj/vehicle/sealed/mecha/golden_gardren/proc/return_machine_gun_ammo(obj/vehicle/sealed/mecha/golden/golden, obj/vehicle/sealed/mecha/gardren/gardren, turf/drop_turf)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/golden_gun = golden.get_machine_gun()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/gardren_gun = gardren.get_machine_gun()
	// A full pair carries more than the combined gun can hold. Include the reserve left behind.
	var/remaining = 0
	for(var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/gun in list(get_machine_gun(), golden_gun, gardren_gun))
		remaining += gun.projectiles + gun.projectiles_cache
		gun.projectiles = 0
		gun.projectiles_cache = 0

	var/gardren_capacity = gardren_gun ? initial(gardren_gun.projectiles) + gardren_gun.projectiles_cache_max : 0
	var/golden_share = max(CEILING(remaining / 2, 1), remaining - gardren_capacity)
	for(var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg/gun in list(golden_gun, gardren_gun))
		var/share = gun == golden_gun ? golden_share : remaining
		gun.projectiles = min(share, initial(gun.projectiles))
		gun.projectiles_cache = min(share - gun.projectiles, gun.projectiles_cache_max)
		remaining -= gun.projectiles + gun.projectiles_cache

	if(remaining > 0)
		var/obj/item/mecha_ammo/lmg/ammo_box = new(drop_turf)
		ammo_box.rounds = remaining
		ammo_box.qdel_on_empty = TRUE
		ammo_box.set_custom_materials(null)

/obj/vehicle/sealed/mecha/golden_gardren/proc/undock_component(obj/vehicle/sealed/mecha/component, turf/destination)
	UnregisterSignal(component, COMSIG_QDELETING)
	if(component == docked_golden)
		docked_golden = null
	else if(component == docked_gardren)
		docked_gardren = null
	component.forceMove(destination)
	component.completely_disabled = FALSE
	for(var/obj/item/mecha_parts/mecha_equipment/air_tank/tank in component.flat_equipment)
		START_PROCESSING(SSobj, tank)
	GLOB.mechas_list |= component
	START_PROCESSING(SSobj, component)

#undef GOLDEN_GARDREN_RETRACT_TIME
#undef GOLDEN_GARDREN_UNDOCK_TIME
