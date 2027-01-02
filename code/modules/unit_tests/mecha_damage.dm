/**
 * Unit test to ensure that mechs take the correct amount of damage
 * based on armor, and that arm hits damage the mount without harming the weapon.
 */
/datum/unit_test/mecha_damage

/datum/unit_test/mecha_damage/Run()
	// "Loaded Mauler" was chosen deliberately here.
	// We need a mech that starts with arm equipment and has fair enough armor.
	var/obj/vehicle/sealed/mecha/demo_mech = allocate(/obj/vehicle/sealed/mecha/marauder/mauler/loaded)
	// We need to face our guy explicitly, because mechs have directional armor
	demo_mech.setDir(EAST)

	var/expected_melee_armor = demo_mech.get_armor_rating(MELEE)
	var/expected_laser_armor = demo_mech.get_armor_rating(LASER)
	var/expected_bullet_armor = demo_mech.get_armor_rating(BULLET)

	var/mob/living/carbon/human/dummy = allocate(/mob/living/carbon/human/consistent)
	dummy.forceMove(locate(run_loc_floor_bottom_left.x + 1, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z))
	// The dummy needs to be targeting an arm. Left is chosen here arbitrarily.
	dummy.zone_selected = BODY_ZONE_L_ARM
	// Not strictly necessary, but you never know
	dummy.face_atom(demo_mech)

	// Get a sample "melee" weapon.
	// The energy axe is chosen here due to having a high base force, to make sure we get over the equipment DT.
	var/obj/item/dummy_melee = allocate(/obj/item/melee/energy/axe)
	dummy_melee.force = 150
	var/expected_melee_damage = round(dummy_melee.force * (1 - expected_melee_armor / 100) * dummy_melee.get_demolition_modifier(demo_mech) * demo_mech.facing_modifiers[MECHA_FRONT_ARMOUR], DAMAGE_PRECISION)

	// Get a sample laser weapon.
	// The captain's laser gun here is chosen primarily because it deals more damage than normal lasers.
	var/obj/item/gun/energy/laser/dummy_laser = allocate(/obj/item/gun/energy/laser/captain)
	var/obj/item/ammo_casing/laser_ammo = dummy_laser.ammo_type[1]
	var/obj/projectile/beam/laser_fired = initial(laser_ammo.projectile_type)
	var/expected_laser_damage = round(dummy_laser.projectile_damage_multiplier * initial(laser_fired.damage) * (1 - expected_laser_armor / 100), DAMAGE_PRECISION)

	// Get a sample ballistic weapon.
	// The syndicate .357 here is chosen because it does a lot of damage.
	var/obj/item/gun/ballistic/dummy_gun = allocate(/obj/item/gun/ballistic/revolver)
	var/obj/item/ammo_casing/ballistic_ammo = dummy_gun.magazine.ammo_type
	var/obj/projectile/bullet_fired = initial(ballistic_ammo.projectile_type)
	var/expected_bullet_damage = round(dummy_gun.projectile_damage_multiplier * initial(bullet_fired.damage) * (1 - expected_bullet_armor / 100), DAMAGE_PRECISION)

	var/obj/item/mecha_parts/mecha_equipment/left_arm_equipment = demo_mech.equip_by_category[MECHA_L_ARM]
	TEST_ASSERT_NOTNULL(left_arm_equipment, "[demo_mech] spawned without any equipment in their left arm slot.")

	// Now it's time to actually beat the heck out of the mech to see if it takes damage correctly.
	TEST_ASSERT_EQUAL(demo_mech.get_integrity(), demo_mech.max_integrity, "[demo_mech] was spawned at not its maximum integrity.")
	TEST_ASSERT_EQUAL(left_arm_equipment.get_integrity(), left_arm_equipment.max_integrity, "[left_arm_equipment] ([demo_mech]'s left arm) spawned at not its maximum integrity.")

	// SMACK IT
	var/pre_melee_integrity = demo_mech.get_integrity()
	var/pre_melee_arm_integrity = demo_mech.part_integrity[BODY_ZONE_L_ARM]
	demo_mech.attacked_by(dummy_melee, dummy)

	check_integrity(demo_mech, pre_melee_integrity, expected_melee_damage, "hit with a melee item")
	check_mount(demo_mech, left_arm_equipment, pre_melee_arm_integrity, expected_melee_damage, "hit with a melee item")

	// BLAST IT
	demo_mech.repair_damage(demo_mech.max_integrity)
	var/pre_laser_integrity = demo_mech.get_integrity()
	var/pre_laser_arm_integrity = demo_mech.part_integrity[BODY_ZONE_L_ARM]
	dummy_laser.fire_gun(demo_mech, dummy, FALSE)

	check_integrity(demo_mech, pre_laser_integrity, expected_laser_damage, "shot with a laser")
	check_mount(demo_mech, left_arm_equipment, pre_laser_arm_integrity, expected_laser_damage, "shot with a laser")

	// SHOOT IT
	demo_mech.repair_damage(demo_mech.max_integrity)
	var/pre_bullet_integrity = demo_mech.get_integrity()
	var/pre_bullet_arm_integrity = demo_mech.part_integrity[BODY_ZONE_L_ARM]
	dummy_gun.fire_gun(demo_mech, dummy, FALSE)

	check_integrity(demo_mech, pre_bullet_integrity, expected_bullet_damage, "shot with a bullet")
	check_mount(demo_mech, left_arm_equipment, pre_bullet_arm_integrity, expected_bullet_damage, "shot with a bullet")

	// Additional check: The right arm of the mech should have taken no damage by this point.
	var/obj/item/mecha_parts/mecha_equipment/right_arm_equipment = demo_mech.equip_by_category[MECHA_R_ARM]
	TEST_ASSERT_NOTNULL(right_arm_equipment, "[demo_mech] spawned without any equipment in their right arm slot.")
	TEST_ASSERT_EQUAL(right_arm_equipment.get_integrity(), right_arm_equipment.max_integrity, "[demo_mech] somehow took damage to its right arm, despite not being targeted.")

/// The arm takes its share after armor and facing, without damaging the weapon.
/datum/unit_test/mecha_damage/proc/check_mount(obj/vehicle/sealed/mecha/mech, obj/item/mecha_parts/mecha_equipment/weapon, previous, damage, hit_by_phrase)
	var/expected = max(0, round(previous - round(damage * 0.8, DAMAGE_PRECISION), DAMAGE_PRECISION))
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_L_ARM], expected, "Incorrect mount damage when [hit_by_phrase]")
	TEST_ASSERT_EQUAL(mech.part_percent(BODY_ZONE_R_ARM), 100, "Untargeted mount damaged when [hit_by_phrase]")
	TEST_ASSERT_EQUAL(weapon.get_integrity(), weapon.max_integrity, "Mounted weapon damaged when [hit_by_phrase]")

/// Simple helper to check if the integrity of an atom involved has taken damage, and if they took the amount of damage it should have.
/datum/unit_test/mecha_damage/proc/check_integrity(atom/checking, pre_integrity, expected_damage, hit_by_phrase)
	var/post_hit_health = checking.get_integrity()
	TEST_ASSERT(post_hit_health < pre_integrity, "[checking] was [hit_by_phrase], but didn't take any damage.")

	var/damage_taken = round(pre_integrity - post_hit_health, DAMAGE_PRECISION)
	TEST_ASSERT_EQUAL(damage_taken, expected_damage, "[checking] didn't take the expected amount of damage when [hit_by_phrase]. (Expected damage: [expected_damage], received damage: [damage_taken])")

/// Damage follows the arm, not the weapon. Swapping weapons cannot repair the mount.
/datum/unit_test/mecha_local_damage/Run()
	var/obj/vehicle/sealed/mecha/marauder/mauler/loaded/mech = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/attacker = EASY_ALLOCATE()
	mech.setDir(EAST)
	var/list/diagnostics = mech.ui_static_data(attacker)
	TEST_ASSERT_EQUAL(diagnostics["chassis_model"], "mauler", "Wrong chassis profile in diagnostics")
	var/front_frame = icon2base64(icon(mech.icon, mech.icon_state, SOUTH, 1))
	TEST_ASSERT(length(front_frame) && diagnostics["chassis_sprite"] == front_frame, "Diagnostics must show the front of the current chassis")
	attacker.zone_selected = BODY_ZONE_PRECISE_L_HAND
	var/obj/item/mecha_parts/mecha_equipment/left = mech.equip_by_category[MECHA_L_ARM]
	var/obj/item/mecha_parts/mecha_equipment/right = mech.equip_by_category[MECHA_R_ARM]
	var/initial_delay = left.get_equip_cooldown()
	mech.attack_generic(attacker, mech.component_damage_threshold - 1, BRUTE, 0, FALSE)
	TEST_ASSERT(mech.part_percent(BODY_ZONE_L_ARM) < 100, "A small hit failed to reduce structural HP")
	TEST_ASSERT_EQUAL(left.get_integrity(), left.max_integrity, "Subthreshold hit damaged equipment")

	mech.attack_generic(attacker, 0.7 * mech.part_capacity[BODY_ZONE_L_ARM], BRUTE, 0, FALSE)
	TEST_ASSERT(left.get_equip_cooldown() > initial_delay, "Damaged mount did not slow down the weapon")
	TEST_ASSERT(!left.is_inoperable(), "A partly damaged mount should still function")
	mech.attack_generic(attacker, 0.2 * mech.max_integrity, BRUTE, 0, FALSE)
	TEST_ASSERT(!left.action_checks(attacker), "Weapon fired through a failed mount")
	TEST_ASSERT(!left.is_broken(), "The weapon should not have failed before the mount")
	TEST_ASSERT_EQUAL(right.get_integrity(), right.max_integrity, "Untargeted arm took damage")
	left.take_damage(300, BRUTE, BOMB, FALSE)
	TEST_ASSERT_EQUAL(left.get_integrity(), left.max_integrity, "Explosion damaged an installed weapon")
	left.detach(get_turf(mech))
	right.detach(get_turf(mech))
	right.attach(mech)
	left.attach(mech, TRUE)
	TEST_ASSERT(right.is_inoperable(), "Swapping weapons bypassed a failed mount")
	TEST_ASSERT(!left.is_inoperable(), "Failure followed the weapon to its new mount")
	TEST_ASSERT_EQUAL(left.get_equip_cooldown(), initial_delay, "Weapon kept a penalty after moving to an intact mount")

	var/before_repair = mech.get_integrity()
	TEST_ASSERT(!mech.can_service_panel(attacker), "Closed panel allowed external maintenance")
	TEST_ASSERT(!mech.repair_part("invalid"), "Unknown repair zone was accepted")
	TEST_ASSERT(mech.repair_part(BODY_ZONE_L_ARM), "Part repair failed")
	TEST_ASSERT(mech.get_integrity() > before_repair, "Repair did not restore total HP")
	TEST_ASSERT(!right.is_inoperable(), "Repaired mount remained disabled")
	TEST_ASSERT_EQUAL(left.get_integrity(), left.max_integrity, "Arm damage carried over to the weapon")

/// A utility tool in a hand slot still has its own damage and keeps it when detached.
/datum/unit_test/mecha_tool_damage/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/obj/item/mecha_parts/mecha_equipment/hydraulic_clamp/tool = EASY_ALLOCATE()
	tool.attach(mech)
	mech.try_damage_component(50, BODY_ZONE_L_ARM)
	TEST_ASSERT_EQUAL(tool.get_integrity(), tool.max_integrity - 50, "A tool got weapon immunity")
	tool.detach(get_turf(mech))
	tool.attach(mech, TRUE)
	mech.repair_part(BODY_ZONE_L_ARM)
	TEST_ASSERT_EQUAL(tool.get_integrity(), tool.max_integrity - 50, "Mount repair also fixed a tool")

/// Exercise damage distribution, reversible penalties and passive bonuses using real mounted equipment.
/datum/unit_test/mecha_system_damage/Run()
	var/obj/vehicle/sealed/mecha/marauder/mauler/loaded/mech = EASY_ALLOCATE()
	var/obj/item/mecha_parts/mecha_equipment/weapon = mech.equip_by_category[MECHA_L_ARM]
	var/base_delay = mech.damaged_move_delay()
	var/base_cost = mech.damaged_step_cost()
	var/base_cooldown = weapon.get_equip_cooldown()
	mech.try_damage_component(200, BODY_ZONE_PRECISE_L_FOOT)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_L_LEG], 0, "Foot damage did not disable the corresponding leg")
	// CI sets RUN_DELAY to zero. Compare against the configured delay for a 50% penalty.
	TEST_ASSERT_EQUAL(mech.damaged_move_delay(), modified_move_delay(mech.movedelay * 1.5), "Incorrect delay with one failed leg")
	TEST_ASSERT_EQUAL(mech.part_percent(BODY_ZONE_R_LEG), 100, "Untargeted leg took damage")
	mech.try_damage_component(200, BODY_ZONE_PRECISE_R_FOOT)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_R_LEG], 0, "Right foot damage did not disable the right leg")
	TEST_ASSERT_EQUAL(mech.damaged_move_delay(), modified_move_delay(mech.movedelay * 2), "Incorrect delay with both legs disabled")
	TEST_ASSERT_EQUAL(mech.damaged_step_cost(), base_cost, "Leg damage affected the power bus")

	var/obj/item/mecha_parts/mecha_equipment/generator/generator = EASY_ALLOCATE()
	generator.attach(mech)
	generator.set_active(TRUE)
	generator.handle_ui_act("toggle")
	mech.try_damage_component(300, BODY_ZONE_PRECISE_GROIN)
	TEST_ASSERT(mech.damaged_step_cost() > base_cost, "Damaged power bus did not raise energy use")
	TEST_ASSERT(!generator.active && generator.is_broken(), "Failed generator kept running")
	TEST_ASSERT_EQUAL(generator.get_integrity(), 1, "Excess damage destroyed the module")
	var/obj/item/mecha_parts/mecha_equipment/utility = mech.module_at_zone(BODY_ZONE_HEAD)
	mech.try_damage_component(100, BODY_ZONE_PRECISE_EYES)
	TEST_ASSERT(weapon.get_equip_cooldown() > base_cooldown, "Damaged targeting did not slow weapons")
	TEST_ASSERT_EQUAL(utility.get_integrity(), utility.max_integrity - 100, "Utility did not receive the targeted damage")

	// Earlier hits have already exhausted the hull. Restore it before testing a direct armor hit.
	mech.full_repair()
	var/obj/item/mecha_parts/mecha_equipment/armor/plate = mech.module_at_zone(BODY_ZONE_CHEST)
	var/base_armor = mech.get_armor_rating(ENERGY)
	mech.try_damage_component(250, BODY_ZONE_CHEST)
	var/damaged_armor = mech.get_armor_rating(ENERGY)
	TEST_ASSERT(damaged_armor < base_armor, "Failed plating still grants armor")
	plate.detach(get_turf(mech))
	TEST_ASSERT_EQUAL(mech.get_armor_rating(ENERGY), damaged_armor, "Detaching a broken plate removed protection twice")
	plate.attach(mech)
	TEST_ASSERT_EQUAL(mech.get_armor_rating(ENERGY), damaged_armor, "Reattaching broken plating bypassed failure")
	mech.full_repair()
	mech.full_repair()
	TEST_ASSERT_EQUAL(mech.get_armor_rating(ENERGY), base_armor, "Full repair lost or duplicated passive armor")
	TEST_ASSERT_EQUAL(mech.part_percent(BODY_ZONE_L_LEG), 100, "Full repair left the left leg damaged")
	TEST_ASSERT_EQUAL(mech.part_percent(BODY_ZONE_R_LEG), 100, "Full repair left the right leg damaged")
	TEST_ASSERT_EQUAL(mech.damaged_move_delay(), base_delay, "Full repair left the mech slowed")
	TEST_ASSERT_EQUAL(mech.damaged_step_cost(), base_cost, "Full repair left an energy penalty")
	TEST_ASSERT_EQUAL(weapon.get_equip_cooldown(), base_cooldown, "Full repair left a targeting penalty")
	TEST_ASSERT_EQUAL(generator.get_integrity(), generator.max_integrity, "Full repair skipped equipment")
	TEST_ASSERT(!generator.active, "Repair unexpectedly restarted the generator")

/// Durand has 140 hull HP, 50 per arm, 55 per leg, 40 targeting and 60 power.
/datum/unit_test/mecha_damage_distribution/Run()
	var/obj/vehicle/sealed/mecha/durand/mech = EASY_ALLOCATE()
	mech.try_damage_component(20, BODY_ZONE_CHEST)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_CHEST], 120, "Direct hull hit was split")
	mech.try_damage_component(20, BODY_ZONE_PRECISE_R_HAND)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_R_ARM], 34, "Hand hit did not apply 80% to its arm")
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_CHEST], 116, "Arm hit did not apply 20% to the hull")
	mech.try_damage_component(20, BODY_ZONE_PRECISE_L_FOOT)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_L_LEG], 39, "Foot hit did not apply 80% to its leg")
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_CHEST], 112, "Leg hit did not apply 20% to the hull")
	mech.try_damage_component(20, BODY_ZONE_PRECISE_EYES)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_HEAD], 26, "Targeting did not receive 70%")
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_CHEST], 106, "Targeting hit did not transfer 30%")
	mech.try_damage_component(20, BODY_ZONE_PRECISE_GROIN)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_PRECISE_GROIN], 46, "Power did not receive 70%")
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_CHEST], 100, "Power hit did not transfer 30%")
	TEST_ASSERT_EQUAL(mech.get_integrity(), 350, "Splitting a hit changed the damage budget")
	mech.full_repair()
	mech.try_damage_component(80, BODY_ZONE_L_ARM)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_L_ARM], 0, "Overkill left HP on the arm")
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_CHEST], 110, "The hull did not receive all 30 excess HP")
	TEST_ASSERT_EQUAL(mech.get_integrity(), 370, "Arm overkill was lost or duplicated")
	mech.try_damage_component(200, BODY_ZONE_L_ARM)
	TEST_ASSERT_EQUAL(mech.get_integrity(), 260, "Hull overkill spilled into unrelated parts")
	mech.try_damage_component(10, BODY_ZONE_R_LEG)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_R_LEG], 45, "An absent hull absorbed part of a leg hit")

/// A transferred hit cannot also damage a second module or bypass the equipment threshold.
/datum/unit_test/mecha_damage_transfer_modules/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/obj/item/mecha_parts/mecha_equipment/hydraulic_clamp/tool = EASY_ALLOCATE()
	var/obj/item/mecha_parts/mecha_equipment/armor/antiemp_armor_booster/plate = EASY_ALLOCATE()
	tool.attach(mech)
	plate.attach(mech)
	mech.try_damage_component(9, BODY_ZONE_L_ARM)
	TEST_ASSERT_EQUAL(tool.get_integrity(), tool.max_integrity, "Subthreshold hit damaged the clamp")
	mech.try_damage_component(10, BODY_ZONE_L_ARM)
	TEST_ASSERT_EQUAL(tool.get_integrity(), tool.max_integrity - 10, "Module threshold used only the arm share")
	mech.try_damage_component(30, BODY_ZONE_L_ARM)
	mech.try_damage_component(10, BODY_ZONE_L_ARM)
	TEST_ASSERT_EQUAL(tool.get_integrity(), tool.max_integrity - 40, "A destroyed mount passed damage to its equipment")
	TEST_ASSERT_EQUAL(plate.get_integrity(), plate.max_integrity, "Transferred damage also struck hull armor")
	TEST_ASSERT_EQUAL(mech.get_integrity(), mech.max_integrity - 59, "Module damage changed hull HP")
	mech.full_repair()
	mech.try_damage_component(7.3, null)
	TEST_ASSERT_EQUAL(mech.get_integrity(), round(mech.max_integrity - 7.3, DAMAGE_PRECISION), "Fractional ambient damage changed during distribution")

/// Structural HP is the sum of real parts. Overkill cannot bypass a surviving part once the hull is gone.
/datum/unit_test/mecha_structural_health/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/remaining = 0
	for(var/zone in mech.part_integrity)
		remaining += mech.part_integrity[zone]
	TEST_ASSERT_EQUAL(remaining, mech.max_integrity, "Part capacities do not match Ripley's maximum HP")
	for(var/zone in mech.part_integrity)
		if(zone == BODY_ZONE_R_LEG)
			continue
		remaining -= mech.part_integrity[zone]
		mech.try_damage_component(mech.max_integrity * 2, zone)
		TEST_ASSERT(!QDELETED(mech), "A hit destroyed the mech with a working part")
		TEST_ASSERT_EQUAL(mech.get_integrity(), remaining, "Overkill reduced another part's HP")
	mech.take_damage(remaining - 1, BRUTE, 0, FALSE)
	TEST_ASSERT_EQUAL(mech.get_integrity(), 1, "Last HP lost too soon")
	mech.take_damage(1, BURN, 0, FALSE)
	TEST_ASSERT(QDELETED(mech), "The last structural HP did not destroy the mech")

	var/obj/vehicle/sealed/mecha/vim/mini = EASY_ALLOCATE()
	TEST_ASSERT_EQUAL(length(mini.part_integrity), 5, "Vim has phantom arm mounts")
	mini.try_damage_component(5, BODY_ZONE_CHEST)
	TEST_ASSERT_EQUAL(mini.get_integrity(), mini.max_integrity - 5, "A chest hit did not reach an installed part")
	mini.repair_damage(3)
	TEST_ASSERT_EQUAL(mini.get_integrity(), mini.max_integrity - 2, "Welding did not restore the correct amount")
	mini.full_repair()
	TEST_ASSERT_EQUAL(mini.get_integrity(), mini.max_integrity, "Full repair did not restore the whole pool")

/// A single EMP pulse hits the power bus and each vulnerable module once, never the pilot or limbs.
/datum/unit_test/mecha_emp_damage/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/obj/item/mecha_parts/mecha_equipment/generator/generator = EASY_ALLOCATE()
	var/obj/item/mecha_parts/mecha_equipment/repair_droid/droid = EASY_ALLOCATE()
	var/obj/item/mecha_parts/mecha_equipment/weapon/energy/laser/laser = EASY_ALLOCATE()
	generator.attach(mech)
	droid.attach(mech)
	laser.attach(mech)
	var/charge = mech.cell.charge
	mech.emp_act(EMP_LIGHT)
	var/pulse = generator.max_integrity - generator.get_integrity()
	TEST_ASSERT(pulse > 0, "EMP missed the generator")
	TEST_ASSERT_EQUAL(droid.max_integrity - droid.get_integrity(), pulse, "EMP hit a module twice or skipped it")
	TEST_ASSERT_EQUAL(laser.get_integrity(), laser.max_integrity, "EMP damaged a mounted weapon")
	TEST_ASSERT_EQUAL(mech.cargo_hold.get_integrity(), mech.cargo_hold.max_integrity, "EMP damaged protected cargo space")
	TEST_ASSERT(mech.cell.charge < charge, "EMP no longer drains the cell")
	TEST_ASSERT(mech.equipment_disabled, "EMP no longer interrupts the controller")
	for(var/zone in mech.part_capacity)
		if(zone == BODY_ZONE_PRECISE_GROIN)
			TEST_ASSERT(mech.part_percent(zone) < 100, "EMP did not damage the power bus")
		else
			TEST_ASSERT_EQUAL(mech.part_percent(zone), 100, "EMP hit [zone]")
	for(var/i in 1 to 5)
		mech.emp_act(EMP_HEAVY)
	TEST_ASSERT(mech.power_failed && !QDELETED(mech), "EMP must disable but not destroy the frame")
	TEST_ASSERT(generator.is_broken() && droid.is_broken(), "Repeated EMPs should disable both modules")
	TEST_ASSERT(generator.get_integrity() > 0 && droid.get_integrity() > 0, "EMP destroyed repairable modules")
	TEST_ASSERT_EQUAL(laser.get_integrity(), laser.max_integrity, "Repeated EMPs damaged the weapon")
	mech.restore_equipment()
	TEST_ASSERT(laser.is_inoperable(), "Temporary reboot bypassed a failed power bus")
	mech.repair_part(BODY_ZONE_PRECISE_GROIN)
	TEST_ASSERT(!laser.is_inoperable() && generator.is_broken(), "Bus repair should restore the mount, not repair the generator")

/// EMP insulation protects the wiring, while full protection also preserves the battery and equipment.
/datum/unit_test/mecha_emp_protection/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/obj/item/mecha_parts/mecha_equipment/armor/antiemp_armor_booster/insulation = EASY_ALLOCATE()
	insulation.attach(mech)
	mech.emp_act(EMP_HEAVY)
	TEST_ASSERT_EQUAL(mech.part_percent(BODY_ZONE_PRECISE_GROIN), 100, "EMP ignored protected wiring")
	TEST_ASSERT(insulation.get_integrity() < insulation.max_integrity, "Wiring protection also shielded the module")
	var/obj/vehicle/sealed/mecha/ripley/protected_mech = EASY_ALLOCATE()
	var/obj/item/mecha_parts/mecha_equipment/generator/generator = EASY_ALLOCATE()
	generator.attach(protected_mech)
	protected_mech.AddElement(/datum/element/empprotection, EMP_PROTECT_ALL)
	var/charge = protected_mech.cell.charge
	protected_mech.emp_act(EMP_HEAVY)
	TEST_ASSERT_EQUAL(protected_mech.cell.charge, charge, "EMP drained a protected cell")
	TEST_ASSERT_EQUAL(generator.get_integrity(), generator.max_integrity, "EMP damaged a protected module")
	TEST_ASSERT_EQUAL(protected_mech.get_integrity(), protected_mech.max_integrity, "EMP damaged protected chassis")
	TEST_ASSERT(!protected_mech.equipment_disabled, "EMP disabled protected equipment")

/// Power loss from direct damage must also disable zero-cost actions without trapping the pilot.
/datum/unit_test/mecha_power_failure/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/pilot = EASY_ALLOCATE()
	pilot.forceMove(mech)
	mech.add_occupant(pilot, FULL_MECHA_CONTROL, TRUE)
	var/obj/item/mecha_parts/mecha_equipment/repair_droid/droid = EASY_ALLOCATE()
	droid.attach(mech)
	droid.set_active(TRUE)
	droid.handle_ui_act("toggle")
	var/obj/item/mecha_parts/mecha_equipment/weapon/energy/laser/laser = EASY_ALLOCATE()
	laser.attach(mech)
	laser.energy_drain = 0
	mech.step_energy_drain = 0
	mech.toggle_lights(user = pilot)
	var/charge = mech.cell.charge
	mech.damage_part(BODY_ZONE_PRECISE_GROIN, mech.part_capacity[BODY_ZONE_PRECISE_GROIN] - 1)
	TEST_ASSERT(!mech.power_failed && mech.has_charge(1), "A damaged but functional bus cut power")
	mech.damage_part(BODY_ZONE_PRECISE_GROIN, 1)
	TEST_ASSERT(mech.power_failed && mech.get_integrity() > 0, "Bus failure must leave a repairable chassis")
	TEST_ASSERT(!mech.can_move(NORTH) && !mech.can_interact_with(mech, pilot, list()), "Unpowered mech could move or attack")
	TEST_ASSERT(!laser.action_checks(mech), "Zero-cost weapon bypassed power failure")
	TEST_ASSERT(!mech.has_charge(0) && !mech.use_energy(1), "A failed bus supplied power")
	TEST_ASSERT_EQUAL(mech.cell.charge, charge, "Power failure destroyed stored energy")
	TEST_ASSERT(!droid.active && !(mech.mecha_flags & LIGHTS_ON), "Powered systems remained active")
	droid.process(2)
	TEST_ASSERT_EQUAL(mech.part_percent(BODY_ZONE_PRECISE_GROIN), 0, "Repair drone restarted a dead bus")
	var/datum/action/vehicle/sealed/mecha/mech_eject/eject = locate() in pilot.actions
	var/datum/action/vehicle/sealed/mecha/mech_toggle_lights/lights = locate() in pilot.actions
	TEST_ASSERT(eject?.IsAvailable() && !lights?.IsAvailable(), "Power failure must allow exit but disable powered controls")
	TEST_ASSERT(mech.repair_part(BODY_ZONE_PRECISE_GROIN), "External repair failed on unpowered mech")
	TEST_ASSERT(!mech.power_failed && mech.can_move(NORTH) && mech.use_energy(1), "Power did not return after bus repair")
	TEST_ASSERT(laser.action_checks(mech) && lights?.IsAvailable(), "Controls stayed disabled after repair")
	TEST_ASSERT(!droid.active, "Repair restarted the drone automatically")
	mech.damage_part(BODY_ZONE_PRECISE_GROIN, mech.max_integrity)
	mech.full_repair()
	TEST_ASSERT(!mech.power_failed && mech.get_charge(), "Full repair left the power bus disabled")

/// Neither an intact power bus nor a working generator can keep the last mount alive.
/datum/unit_test/mecha_nonstructural_power/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/obj/item/mecha_parts/mecha_equipment/generator/generator = EASY_ALLOCATE()
	generator.attach(mech)
	for(var/zone in mech.part_integrity)
		if(zone == BODY_ZONE_PRECISE_GROIN || zone == BODY_ZONE_R_ARM)
			continue
		mech.try_damage_component(mech.max_integrity, zone)
	mech.try_damage_component(mech.part_capacity[BODY_ZONE_R_ARM] - 1, BODY_ZONE_R_ARM)
	TEST_ASSERT(!QDELETED(mech), "The last arm still has one HP")
	TEST_ASSERT_EQUAL(mech.get_integrity(), mech.part_capacity[BODY_ZONE_PRECISE_GROIN] + 1, "Power HP missing on a surviving chassis")
	TEST_ASSERT_EQUAL(mech.module_at_zone(BODY_ZONE_PRECISE_GROIN), generator, "Expected an intact mounted generator")
	mech.try_damage_component(1, BODY_ZONE_R_ARM)
	TEST_ASSERT(QDELETED(mech), "Intact power or equipment prevented chassis destruction")

/// Only later hits on the broken hull pass through until it is repaired.
/datum/unit_test/mecha_exposed_pilot/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/pilot = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/attacker = EASY_ALLOCATE()
	pilot.forceMove(mech)
	mech.add_occupant(pilot, VEHICLE_CONTROL_DRIVE, TRUE)
	attacker.zone_selected = BODY_ZONE_L_ARM
	mech.attack_generic(attacker, 50, BRUTE, 0, FALSE)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_L_ARM], 0, "Arm did not break")
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_CHEST], 28, "Arm overkill did not reach the hull")
	mech.attack_generic(attacker, 8, BRUTE, 0, FALSE)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_CHEST], 20, "Broken arm did not transfer the entire hit")
	mech.attack_generic(attacker, 30, BRUTE, 0, FALSE)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_CHEST], 0, "Transferred damage did not break the hull")
	mech.attack_generic(attacker, 8, BRUTE, 0, FALSE)
	TEST_ASSERT_EQUAL(pilot.get_brute_loss(), 0, "Indirect damage reached the driver through a broken arm")
	attacker.zone_selected = BODY_ZONE_CHEST
	var/before = mech.get_integrity()
	mech.attack_generic(attacker, 8, BRUTE, 0, FALSE)
	TEST_ASSERT(pilot.get_brute_loss() > 0, "Exposed pilot was not hit")
	TEST_ASSERT_EQUAL(mech.get_integrity(), before, "Pilot hit also damaged the mech")
	mech.attack_generic(attacker, 8, BURN, 0, FALSE)
	TEST_ASSERT(pilot.get_fire_loss() > 0, "Burn damage lost its type")
	var/pilot_damage = pilot.get_brute_loss()
	mech.repair_part(BODY_ZONE_CHEST)
	mech.attack_generic(attacker, 2, BRUTE, 0, FALSE)
	TEST_ASSERT_EQUAL(pilot.get_brute_loss(), pilot_damage, "A repaired hull did not protect the pilot")

/// Even a penetrating projectile must first destroy the hull. The next shot only hits the driver.
/datum/unit_test/mecha_hull_projectile/Run()
	var/obj/vehicle/sealed/mecha/savannah_ivanov/mech = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/pilot = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/gunner = EASY_ALLOCATE()
	pilot.forceMove(mech)
	mech.add_occupant(pilot, VEHICLE_CONTROL_DRIVE, TRUE)
	gunner.forceMove(mech)
	mech.add_occupant(gunner, VEHICLE_CONTROL_EQUIPMENT, TRUE)
	var/obj/projectile/bullet/c357/breaker = EASY_ALLOCATE()
	breaker.armour_penetration = 100
	breaker.damage = mech.max_integrity
	mech.projectile_hit(breaker, BODY_ZONE_CHEST)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_CHEST], 0, "Bullet missed the hull")
	TEST_ASSERT_EQUAL(pilot.get_brute_loss(), 0, "First shot penetrated an intact hull")
	var/obj/projectile/bullet/c357/followup = EASY_ALLOCATE()
	followup.damage = 15
	mech.projectile_hit(followup, BODY_ZONE_CHEST)
	TEST_ASSERT(pilot.get_brute_loss() > 0, "Follow-up shot missed the exposed driver")
	TEST_ASSERT_EQUAL(gunner.get_brute_loss(), 0, "The gunner took the driver's hit")
	TEST_ASSERT_EQUAL(mech.get_integrity(), mech.max_integrity - mech.part_capacity[BODY_ZONE_CHEST], "Hull overkill damaged other parts")

/// A pilot in Golden gets an ejection countdown only when all structural HP has gone.
/datum/unit_test/mecha_last_part_ejection/Run()
	var/obj/vehicle/sealed/mecha/golden/mech = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/pilot = EASY_ALLOCATE()
	pilot.forceMove(mech)
	mech.add_occupant(pilot, VEHICLE_CONTROL_DRIVE, TRUE)
	var/datum/component/golden_gardren_ejection/ejection = mech.GetComponent(/datum/component/golden_gardren_ejection)
	mech.try_damage_component(mech.max_integrity, BODY_ZONE_CHEST)
	TEST_ASSERT(!ejection.dying, "Emergency ejection started with intact parts")
	for(var/zone in mech.part_integrity)
		if(zone != BODY_ZONE_PRECISE_GROIN)
			mech.try_damage_component(mech.max_integrity, zone)
	TEST_ASSERT(ejection.dying, "Last part did not trigger emergency ejection")
	TEST_ASSERT_EQUAL(mech.get_integrity(), 0, "Ejection countdown added fictitious HP")
	TEST_ASSERT_EQUAL(mech.part_percent(BODY_ZONE_PRECISE_GROIN), 100, "Destruction damaged the power bus")
	TEST_ASSERT(!mech.repair_part(BODY_ZONE_CHEST), "Repair revived a destroyed mech")

/// Structural and module repairs require access from outside the cabin.
/datum/unit_test/mecha_repair_access/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/pilot = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/mechanic = EASY_ALLOCATE()
	pilot.forceMove(mech)
	mech.add_occupant(pilot, VEHICLE_CONTROL_DRIVE, TRUE)
	mech.mecha_flags |= PANEL_OPEN
	TEST_ASSERT(!mech.can_service_panel(pilot), "Pilot could work through the panel from inside")
	TEST_ASSERT(mech.can_service_panel(mechanic), "An adjacent mechanic could not access an open panel")
	mech.damage_part(BODY_ZONE_CHEST, 10)
	var/before = mech.get_integrity()
	mech.welder_act(pilot, null)
	TEST_ASSERT_EQUAL(mech.get_integrity(), before, "Pilot welded from the cabin")
	mech.remove_occupant(pilot)

/// An impaired hull loses temperature control, then containment. Repair removes each effect separately.
/datum/unit_test/mecha_hull_effects/Run()
	var/obj/vehicle/sealed/mecha/durand/mech = EASY_ALLOCATE()
	mech.cabin_sealed = TRUE
	mech.cabin_air.set_gas(/datum/gas/oxygen, 20)
	mech.cabin_air.temperature = T20C + 30
	var/start_moles = mech.cabin_air.total_moles()
	var/start_temp = mech.cabin_air.temperature
	mech.damage_part(BODY_ZONE_CHEST, 70)
	mech.process_cabin_air(1)
	TEST_ASSERT_EQUAL(mech.cabin_air.temperature, start_temp, "Regulator kept working at half hull HP")
	TEST_ASSERT_EQUAL(mech.cabin_air.total_moles(), start_moles, "Half HP hull leaked too soon")
	TEST_ASSERT(!mech.has_power_short() && !mech.has_power_fire(), "Hull damage caused an unrelated electrical fault")
	mech.damage_part(BODY_ZONE_CHEST, 35)
	TEST_ASSERT(mech.has_cabin_breach(), "Quarter HP hull did not breach")
	mech.process_cabin_air(1)
	var/after_leak = mech.cabin_air.total_moles()
	TEST_ASSERT(after_leak < start_moles, "A breached cabin retained all gas")
	mech.repair_part(BODY_ZONE_CHEST)
	mech.process_cabin_air(1)
	TEST_ASSERT_EQUAL(mech.cabin_air.total_moles(), after_leak, "Hull repair did not stop the leak")
	TEST_ASSERT_EQUAL(mech.cabin_air.temperature, start_temp, "Partial repair restored temperature control too early")
	mech.repair_part(BODY_ZONE_CHEST)
	mech.process_cabin_air(1)
	TEST_ASSERT(mech.cabin_air.temperature < start_temp, "Repaired regulator did not cool the cabin")
	var/obj/vehicle/sealed/mecha/ripley/open_mech = EASY_ALLOCATE()
	open_mech.damage_part(BODY_ZONE_CHEST, open_mech.max_integrity)
	TEST_ASSERT(!open_mech.has_cabin_breach(), "An open cockpit acquired a pressure fault")

/// A live short drains charge, critical damage heats a sealed cabin, and a dead bus is isolated.
/datum/unit_test/mecha_power_effects/Run()
	var/obj/vehicle/sealed/mecha/durand/mech = EASY_ALLOCATE()
	mech.cabin_sealed = TRUE
	mech.cabin_air.set_gas(/datum/gas/oxygen, 20)
	mech.cabin_air.temperature = T20C
	var/initial_charge = mech.cell.charge
	mech.damage_part(BODY_ZONE_PRECISE_GROIN, 30)
	TEST_ASSERT(mech.has_power_short() && !mech.has_power_fire(), "Incorrect electrical effects at half HP")
	mech.process(1)
	TEST_ASSERT(mech.cell.charge < initial_charge, "A short did not draw charge")
	mech.damage_part(BODY_ZONE_PRECISE_GROIN, 15)
	TEST_ASSERT(mech.has_power_fire(), "Critical bus did not ignite")
	mech.process(1)
	TEST_ASSERT(mech.cabin_air.temperature > T20C, "Fire did not heat the cabin")
	TEST_ASSERT_EQUAL(mech.part_percent(BODY_ZONE_CHEST), 100, "Fire hit an unrelated part")
	mech.repair_part(BODY_ZONE_PRECISE_GROIN)
	TEST_ASSERT(mech.has_power_short() && !mech.has_power_fire(), "Bus repair skipped a threshold")
	mech.repair_part(BODY_ZONE_PRECISE_GROIN)
	TEST_ASSERT(!mech.has_power_short(), "Repaired bus kept shorting")
	mech.wires.cut(WIRE_ZAP)
	TEST_ASSERT(mech.has_power_short(), "Cut wires did not short the live bus")
	mech.wires.cut(WIRE_ZAP)
	TEST_ASSERT(!mech.has_power_short(), "Mended wire still shorted the bus")
	mech.damage_part(BODY_ZONE_PRECISE_GROIN, mech.max_integrity)
	TEST_ASSERT(mech.power_failed && !mech.has_power_short() && !mech.has_power_fire(), "Dead bus kept drawing power")

/// Failures are derived from the fitted parts, including those restored by a droid.
/datum/unit_test/mecha_control_effects/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	mech.damage_part(BODY_ZONE_HEAD, mech.max_integrity)
	TEST_ASSERT(mech.has_part_warning() && !mech.steering_lost(), "Targeting failure affected steering")
	mech.damage_part(BODY_ZONE_L_LEG, mech.max_integrity)
	TEST_ASSERT(!mech.steering_lost(), "One serviceable leg must preserve steering")
	mech.damage_part(BODY_ZONE_R_LEG, mech.max_integrity)
	TEST_ASSERT(mech.steering_lost(), "Loss of both legs did not affect steering")
	mech.repair_part(BODY_ZONE_L_LEG)
	TEST_ASSERT(!mech.steering_lost(), "One repaired leg did not restore steering")
	mech.full_repair()
	TEST_ASSERT(!mech.has_part_warning(), "A full repair left a warning behind")
	var/obj/item/mecha_parts/mecha_equipment/repair_droid/droid = EASY_ALLOCATE()
	droid.attach(mech)
	droid.set_active(TRUE)
	droid.handle_ui_act("toggle")
	mech.damage_part(BODY_ZONE_PRECISE_GROIN, mech.part_capacity[BODY_ZONE_PRECISE_GROIN] / 2)
	droid.process(2)
	TEST_ASSERT(!mech.has_power_short(), "Droid did not clear the short by restoring bus HP")

/// Re-evaluate priority at every tick and reserve energy before restoring structural HP.
/datum/unit_test/mecha_repair_priority/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/obj/item/mecha_parts/mecha_equipment/repair_droid/droid = EASY_ALLOCATE()
	droid.attach(mech)
	droid.set_active(TRUE)
	droid.handle_ui_act("toggle")
	mech.damage_part(BODY_ZONE_CHEST, 5)
	mech.damage_part(BODY_ZONE_R_ARM, mech.max_integrity)
	var/chest_before = mech.part_integrity[BODY_ZONE_CHEST]
	var/total_before = mech.get_integrity()
	droid.process(2)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_R_ARM], 1, "Droid skipped a failed arm")
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_CHEST], chest_before, "Droid used list order")
	TEST_ASSERT_EQUAL(mech.get_integrity(), total_before + 1, "Droid changed its repair budget")
	mech.damage_part(BODY_ZONE_L_LEG, mech.max_integrity)
	droid.process(2)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_L_LEG], 1, "Droid failed to switch to newly destroyed leg")
	mech.full_repair()
	mech.damage_part(BODY_ZONE_CHEST, mech.part_capacity[BODY_ZONE_CHEST] - 10)
	mech.damage_part(BODY_ZONE_R_ARM, mech.part_capacity[BODY_ZONE_R_ARM] - 10)
	TEST_ASSERT_EQUAL(mech.most_damaged_part(), BODY_ZONE_CHEST, "Equal remaining HP should favour the lower percentage")
	mech.cell.charge = 0
	total_before = mech.get_integrity()
	droid.process(2)
	TEST_ASSERT_EQUAL(mech.get_integrity(), total_before, "Droid repaired for free")
	TEST_ASSERT(!droid.active, "Droid stayed active on an empty cell")

/// Verify installed zones, paired mounts and the actual HP budget for every playable chassis.
/datum/unit_test/mecha_part_capacities/Run()
	var/list/chassis_types = subtypesof(/obj/vehicle/sealed/mecha)
	for(var/obj/vehicle/sealed/mecha/chassis_type as anything in chassis_types)
		if(chassis_type::abstract_type == chassis_type)
			continue
		var/obj/vehicle/sealed/mecha/mech = allocate(chassis_type)
		var/capacity = 0
		var/current = 0
		for(var/zone in mech.part_capacity)
			var/limit = mech.part_capacity[zone]
			TEST_ASSERT(limit > 0 && limit == round(limit), "[chassis_type] has invalid capacity for [zone]")
			TEST_ASSERT(mech.part_integrity[zone] >= 0 && mech.part_integrity[zone] <= limit, "[chassis_type] spawned outside its HP limits")
			capacity += limit
			current += mech.part_integrity[zone]
		TEST_ASSERT_EQUAL(capacity, mech.max_integrity, "[chassis_type] lost HP when distributing its capacity")
		TEST_ASSERT_EQUAL(round(current, DAMAGE_PRECISION), mech.get_integrity(), "[chassis_type] spawned with inconsistent HP")
		TEST_ASSERT_EQUAL(mech.part_capacity[BODY_ZONE_L_LEG], mech.part_capacity[BODY_ZONE_R_LEG], "[chassis_type] has asymmetric legs")
		TEST_ASSERT_EQUAL(mech.part_capacity[BODY_ZONE_L_ARM], mech.part_capacity[BODY_ZONE_R_ARM], "[chassis_type] has asymmetric arms")
		TEST_ASSERT(mech.part_capacity[BODY_ZONE_CHEST] > mech.part_capacity[BODY_ZONE_HEAD], "[chassis_type] has insufficient hull protection")
		if(chassis_type == /obj/vehicle/sealed/mecha/ripley/mining)
			TEST_ASSERT_EQUAL(mech.get_integrity(), 75, "Old mining Ripley lost its starting wear")
		if(chassis_type == /obj/vehicle/sealed/mecha/ripley/cargo)
			TEST_ASSERT_EQUAL(mech.get_integrity(), mech.max_integrity / 2, "Big Bess must start at half HP")

/// Both the merged and solo frames must use the same total for each individual zone.
/datum/unit_test/mecha_part_roles/Run()
	var/obj/vehicle/sealed/mecha/golden/golden = EASY_ALLOCATE()
	var/obj/vehicle/sealed/mecha/gardren/gardren = EASY_ALLOCATE()
	var/obj/vehicle/sealed/mecha/golden_gardren/combined = EASY_ALLOCATE()
	for(var/zone in combined.part_capacity)
		TEST_ASSERT_EQUAL(combined.part_capacity[zone], golden.part_capacity[zone] + gardren.part_capacity[zone], "Combined capacity mismatch for [zone]")

	// At 260 HP, the last tenth of hull HP falls below 0.05%.
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	combined.mecha_flags |= PANEL_OPEN
	combined.damage_part(BODY_ZONE_CHEST, combined.part_capacity[BODY_ZONE_CHEST] - DAMAGE_PRECISION)
	TEST_ASSERT_EQUAL(combined.part_severity(BODY_ZONE_CHEST), 1, "Last fraction of HP counted as destroyed")
	var/list/data = combined.ui_data(user)
	var/list/hull
	for(var/list/part as anything in data["parts"])
		if(part["zone"] == BODY_ZONE_CHEST)
			hull = part
			break
	TEST_ASSERT_NOTNULL(hull, "Expected hull diagnostics")
	TEST_ASSERT(hull["integrity"] > 0 && hull["integrity"] < 1, "Diagnostics rounded a live hull to zero")
	TEST_ASSERT_EQUAL(hull["hp"], DAMAGE_PRECISION, "Diagnostics changed the remaining HP")
	TEST_ASSERT(findtext(jointext(combined.examine(user), " "), "Корпус: &lt;1%"), "Examine did not distinguish fractional HP")
	combined.damage_part(BODY_ZONE_CHEST, DAMAGE_PRECISION)
	TEST_ASSERT_EQUAL(combined.part_percent_text(BODY_ZONE_CHEST), "0%", "Destroyed hull must show zero")
	TEST_ASSERT_EQUAL(combined.part_severity(BODY_ZONE_CHEST), 2, "Destroyed hull did not expose pilot")

	var/obj/vehicle/sealed/mecha/durand/durand = EASY_ALLOCATE()
	TEST_ASSERT_EQUAL(durand.max_integrity, 450, "Unexpected Durand HP")
	TEST_ASSERT_EQUAL(durand.part_capacity[BODY_ZONE_CHEST], 140, "Unexpected Durand hull capacity")
	TEST_ASSERT_EQUAL(durand.part_capacity[BODY_ZONE_HEAD], 40, "Unexpected targeting HP")
	TEST_ASSERT_EQUAL(durand.part_capacity[BODY_ZONE_PRECISE_GROIN], 60, "Unexpected power system HP")
	TEST_ASSERT_EQUAL(durand.part_capacity[BODY_ZONE_L_ARM], 50, "Unexpected arm HP")
	TEST_ASSERT_EQUAL(durand.part_capacity[BODY_ZONE_L_LEG], 55, "Unexpected leg HP")
	durand.damage_part(BODY_ZONE_CHEST, 70)
	TEST_ASSERT_EQUAL(durand.part_percent(BODY_ZONE_CHEST), 50, "Durand hull condition used the wrong denominator")
	TEST_ASSERT_EQUAL(durand.get_integrity(), 380, "Durand hull hit applied incorrectly")
	var/obj/vehicle/sealed/mecha/ripley/loader = EASY_ALLOCATE()
	var/obj/vehicle/sealed/mecha/ripley/mk2/upgraded = EASY_ALLOCATE()
	loader.damage_part(BODY_ZONE_L_ARM, loader.part_capacity[BODY_ZONE_L_ARM] / 2)
	loader.damage_part(BODY_ZONE_R_LEG, 100)
	upgraded.copy_part_condition(loader)
	TEST_ASSERT_EQUAL(upgraded.part_percent(BODY_ZONE_L_ARM), 50, "Upgrading changed the damaged arm percentage")
	TEST_ASSERT_EQUAL(upgraded.part_integrity[BODY_ZONE_R_LEG], 0, "Upgrade revived a failed leg")

/// High penetration used to trigger a second, independent melee chain on a passenger.
/datum/unit_test/mecha_hull_attackby/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/pilot = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/attacker = EASY_ALLOCATE()
	var/obj/item/crowbar/weapon = EASY_ALLOCATE()
	pilot.forceMove(mech)
	mech.add_occupant(pilot, VEHICLE_CONTROL_DRIVE, TRUE)
	attacker.put_in_active_hand(weapon)
	weapon.armour_penetration = 200
	weapon.force = 10
	attacker.zone_selected = BODY_ZONE_CHEST
	mech.attackby(weapon, attacker, list(), list())
	var/hit = mech.max_integrity - mech.get_integrity()
	TEST_ASSERT(hit > 0 && mech.part_integrity[BODY_ZONE_CHEST] > 0, "Expected a nonlethal hull hit")
	TEST_ASSERT_EQUAL(pilot.get_brute_loss(), 0, "Intact hull let a weapon through")
	mech.damage_part(BODY_ZONE_CHEST, mech.part_integrity[BODY_ZONE_CHEST] - 1)
	mech.attackby(weapon, attacker, list(), list())
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_CHEST], 0, "Weapon did not break the hull")
	TEST_ASSERT_EQUAL(pilot.get_brute_loss(), 0, "Breaking hit also struck the pilot")
	attacker.zone_selected = BODY_ZONE_L_ARM
	mech.damage_part(BODY_ZONE_L_ARM, mech.max_integrity)
	mech.attackby(weapon, attacker, list(), list())
	TEST_ASSERT_EQUAL(pilot.get_brute_loss(), 0, "Aimed arm hit reached the pilot")
	attacker.zone_selected = BODY_ZONE_CHEST
	mech.attackby(weapon, attacker, list(), list())
	TEST_ASSERT_EQUAL(round(pilot.get_brute_loss(), DAMAGE_PRECISION), round(hit, DAMAGE_PRECISION), "Expected one exposed pilot hit")

/datum/unit_test/mecha_animal_damage/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/mob/living/simple_animal/hostile/ooze/animal = EASY_ALLOCATE()
	animal.environment_smash = ENVIRONMENT_SMASH_WALLS
	animal.obj_damage = 40
	mech.damage_part(BODY_ZONE_CHEST, mech.max_integrity)
	for(var/i in 1 to 30)
		var/before = mech.get_integrity()
		mech.attack_animal(animal, list())
		if(QDELETED(mech) || !mech.get_integrity())
			return
		TEST_ASSERT(mech.get_integrity() < before, "Animal kept hitting the empty cabin")
	TEST_FAIL("Animal could not destroy the empty mech")

/datum/unit_test/mecha_scanner/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	mech.mecha_flags |= PANEL_OPEN
	mech.damage_part(BODY_ZONE_CHEST, 10)
	var/obj/item/stock_parts/scanning_module/scanner = mech.scanmod
	user.put_in_active_hand(scanner)
	mech.locate_parts()
	var/list/data = mech.ui_data(user)
	TEST_ASSERT(!data["scanmod_rating"] && !length(data["parts"]), "Removed scanner still supplied diagnostics")
	scanner.melee_attack_chain(user, mech, list())
	data = mech.ui_data(user)
	TEST_ASSERT(data["scanmod_rating"] && length(data["parts"]) == length(mech.part_integrity), "Reinstalling scanner did not restore diagnostics")

/datum/unit_test/mecha_cable_repair
	var/obj/vehicle/sealed/mecha/repair_target

/datum/unit_test/mecha_cable_repair/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/slow/user = EASY_ALLOCATE()
	var/obj/item/mecha_parts/mecha_equipment/hydraulic_clamp/module = EASY_ALLOCATE()
	module.attach(mech)
	var/obj/item/stack/cable_coil/cable = EASY_ALLOCATE()
	user.put_in_active_hand(cable)
	var/start = cable.get_amount()
	mech.mecha_flags |= PANEL_OPEN
	cable.melee_attack_chain(user, mech, list())
	TEST_ASSERT_EQUAL(cable.get_amount(), start, "Undamaged module consumed cable")
	module.take_damage(50, BRUTE, 0, FALSE)
	var/before = module.get_integrity()
	mech.mecha_flags &= ~PANEL_OPEN
	cable.melee_attack_chain(user, mech, list())
	TEST_ASSERT_EQUAL(module.get_integrity(), before, "Repaired through closed panel")
	mech.mecha_flags |= PANEL_OPEN
	// Close after the initial panel check, independently of the test mob's action speed.
	repair_target = mech
	RegisterSignal(user, COMSIG_DO_AFTER_BEGAN, PROC_REF(close_panel))
	cable.melee_attack_chain(user, mech, list())
	UnregisterSignal(user, COMSIG_DO_AFTER_BEGAN)
	repair_target = null
	TEST_ASSERT(!(mech.mecha_flags & PANEL_OPEN), "Repair never started with an open panel")
	TEST_ASSERT_EQUAL(cable.get_amount(), start, "Interrupted repair consumed cable")
	TEST_ASSERT_EQUAL(module.get_integrity(), before, "Interrupted repair restored HP")
	mech.mecha_flags |= PANEL_OPEN
	mech.wires.cut(WIRE_IDSCAN)
	cable.melee_attack_chain(user, mech, list())
	TEST_ASSERT_EQUAL(module.get_integrity(), module.max_integrity, "Cable did not repair module")
	TEST_ASSERT_EQUAL(cable.get_amount(), start - 2, "50 HP should cost two units of cable")
	TEST_ASSERT(mech.wires.is_cut(WIRE_IDSCAN), "Module repair mended a cut wire")
	module.take_damage(50, BRUTE, 0, FALSE)
	before = module.get_integrity()
	cable.use(cable.get_amount() - 1)
	cable.melee_attack_chain(user, mech, list())
	TEST_ASSERT_EQUAL(module.get_integrity(), before + 30, "Last cable unit should restore exactly 30 HP")
	TEST_ASSERT(QDELETED(cable), "Last cable unit was not consumed")

/datum/unit_test/mecha_cable_repair/proc/close_panel(mob/source)
	SIGNAL_HANDLER
	repair_target.mecha_flags &= ~PANEL_OPEN

/datum/unit_test/mecha_wire_lights/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/pilot = EASY_ALLOCATE()
	pilot.forceMove(mech)
	mech.add_occupant(pilot, FULL_MECHA_CONTROL, TRUE)
	var/datum/action/vehicle/sealed/mecha/mech_toggle_lights/lights = locate() in pilot.actions
	mech.wires.pulse(WIRE_LIGHT, pilot)
	TEST_ASSERT(mech.light_on && (mech.mecha_flags & LIGHTS_ON), "Wire pulse bypassed the light toggle")
	TEST_ASSERT_EQUAL(lights?.button_icon_state, "mech_lights_on", "Wire pulse left the button off")
	var/charge = mech.cell.charge
	mech.process_constant_power_usage(2)
	TEST_ASSERT(mech.cell.charge < charge, "Wired lights consumed no energy")
	mech.wires.cut(WIRE_LIGHT)
	TEST_ASSERT(mech.light_on && (mech.mecha_flags & LIGHTS_ON), "Cut toggled an already lit lamp off")
	mech.wires.cut(WIRE_LIGHT)
	TEST_ASSERT(!mech.light_on && !(mech.mecha_flags & LIGHTS_ON), "Mending left lights on")
	mech.wires.pulse(WIRE_LIGHT, pilot)
	mech.damage_part(BODY_ZONE_PRECISE_GROIN, mech.max_integrity)
	TEST_ASSERT(!mech.light_on && !(mech.mecha_flags & LIGHTS_ON), "Power failure left wired lights on")
	TEST_ASSERT_EQUAL(lights.button_icon_state, "mech_lights_off", "Light button remained on")
	mech.wires.cut(WIRE_LIGHT)
	TEST_ASSERT(!mech.light_on && !(mech.mecha_flags & LIGHTS_ON), "Wire cut bypassed power failure")
	mech.repair_part(BODY_ZONE_PRECISE_GROIN)
	TEST_ASSERT(!mech.light_on && !(mech.mecha_flags & LIGHTS_ON), "Repair restarted lights")
	charge = mech.cell.charge
	mech.process_constant_power_usage(2)
	TEST_ASSERT_EQUAL(mech.cell.charge, charge, "Disabled lights still consumed energy")
	mech.wires.cut(WIRE_LIGHT)
	mech.wires.cut(WIRE_LIGHT)
	TEST_ASSERT(mech.light_on && (mech.mecha_flags & LIGHTS_ON), "Powered wire cut failed to light lamps")
	mech.cell.use(mech.cell.charge)
	mech.process_constant_power_usage(2)
	TEST_ASSERT(!mech.light_on && !(mech.mecha_flags & LIGHTS_ON), "Empty cell left lamps enabled")

/datum/unit_test/mecha_special_power/Run()
	var/obj/vehicle/sealed/mecha/phazon/phazon = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/pilot = EASY_ALLOCATE()
	pilot.forceMove(phazon)
	phazon.add_occupant(pilot, FULL_MECHA_CONTROL, TRUE)
	var/datum/action/vehicle/sealed/mecha/mech_toggle_phasing/phase = locate() in pilot.actions
	TEST_ASSERT(phase?.Trigger(pilot) && phazon.phasing, "Phasing could not be enabled")
	phazon.damage_part(BODY_ZONE_PRECISE_GROIN, phazon.max_integrity)
	TEST_ASSERT(!phazon.phasing && !phase.IsAvailable(), "Power failure left phasing active")
	TEST_ASSERT_EQUAL(phase.button_icon_state, "mech_phasing_off", "Phasing button remained on")
	phazon.repair_part(BODY_ZONE_PRECISE_GROIN)
	TEST_ASSERT(!phazon.phasing && phase.IsAvailable(), "Repair failed to restore manual phasing control")
	TEST_ASSERT(phase.Trigger(pilot) && phazon.phasing, "Manual restart of phasing failed")

	var/obj/vehicle/sealed/mecha/marauder/marauder = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/driver = EASY_ALLOCATE()
	driver.forceMove(marauder)
	marauder.add_occupant(driver, FULL_MECHA_CONTROL, TRUE)
	var/datum/action/vehicle/sealed/mecha/mech_zoom/zoom = locate() in driver.actions
	// Test mobs have no client. Exercise the same mode change as the zoom action.
	marauder.set_zoom_mode(TRUE)
	TEST_ASSERT(marauder.zoom_mode && zoom?.button_icon_state == "mech_zoom_on", "Zoom did not engage")
	marauder.damage_part(BODY_ZONE_PRECISE_GROIN, marauder.max_integrity)
	TEST_ASSERT(!marauder.zoom_mode && !zoom.IsAvailable(), "Power failure left zoom active")
	TEST_ASSERT_EQUAL(zoom.button_icon_state, "mech_zoom_off", "Zoom button remained on")
	marauder.repair_part(BODY_ZONE_PRECISE_GROIN)
	TEST_ASSERT(!marauder.zoom_mode && zoom.IsAvailable() && marauder.can_move(NORTH), "Repair restarted zoom or left controls locked")
