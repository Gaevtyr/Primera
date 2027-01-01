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
	var/pre_laser_integrity = demo_mech.get_integrity()
	var/pre_laser_arm_integrity = demo_mech.part_integrity[BODY_ZONE_L_ARM]
	dummy_laser.fire_gun(demo_mech, dummy, FALSE)

	check_integrity(demo_mech, pre_laser_integrity, expected_laser_damage, "shot with a laser")
	check_mount(demo_mech, left_arm_equipment, pre_laser_arm_integrity, expected_laser_damage, "shot with a laser")

	// SHOOT IT
	var/pre_bullet_integrity = demo_mech.get_integrity()
	var/pre_bullet_arm_integrity = demo_mech.part_integrity[BODY_ZONE_L_ARM]
	dummy_gun.fire_gun(demo_mech, dummy, FALSE)

	check_integrity(demo_mech, pre_bullet_integrity, expected_bullet_damage, "shot with a bullet")
	check_mount(demo_mech, left_arm_equipment, pre_bullet_arm_integrity, expected_bullet_damage, "shot with a bullet")

	// Additional check: The right arm of the mech should have taken no damage by this point.
	var/obj/item/mecha_parts/mecha_equipment/right_arm_equipment = demo_mech.equip_by_category[MECHA_R_ARM]
	TEST_ASSERT_NOTNULL(right_arm_equipment, "[demo_mech] spawned without any equipment in their right arm slot.")
	TEST_ASSERT_EQUAL(right_arm_equipment.get_integrity(), right_arm_equipment.max_integrity, "[demo_mech] somehow took damage to its right arm, despite not being targeted.")

/// Each hit must apply post-armor damage to the selected mount exactly once.
/datum/unit_test/mecha_damage/proc/check_mount(obj/vehicle/sealed/mecha/mech, obj/item/mecha_parts/mecha_equipment/weapon, previous, damage, hit_by_phrase)
	var/expected = round(previous - damage * 100 / (mech.max_integrity * 0.35), 0.1)
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_L_ARM], expected, "Incorrect mount damage when [hit_by_phrase]")
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_R_ARM], 100, "Untargeted mount damaged when [hit_by_phrase]")
	TEST_ASSERT_EQUAL(weapon.get_integrity(), weapon.max_integrity, "Mounted weapon damaged when [hit_by_phrase]")

/// Simple helper to check if the integrity of an atom involved has taken damage, and if they took the amount of damage it should have.
/datum/unit_test/mecha_damage/proc/check_integrity(atom/checking, pre_integrity, expected_damage, hit_by_phrase)
	var/post_hit_health = checking.get_integrity()
	TEST_ASSERT(post_hit_health < pre_integrity, "[checking] was [hit_by_phrase], but didn't take any damage.")

	var/damage_taken = round(pre_integrity - post_hit_health, DAMAGE_PRECISION)
	TEST_ASSERT_EQUAL(damage_taken, expected_damage, "[checking] didn't take the expected amount of damage when [hit_by_phrase]. (Expected damage: [expected_damage], received damage: [damage_taken])")

/// Damage follows the arm, not the weapon. Neither swapping weapons nor welding the hull fixes a mount.
/datum/unit_test/mecha_local_damage/Run()
	var/obj/vehicle/sealed/mecha/marauder/mauler/loaded/mech = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/attacker = EASY_ALLOCATE()
	mech.internal_damage_probability = 0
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
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_L_ARM], 100, "Subthreshold hit damaged mount")
	TEST_ASSERT_EQUAL(left.get_integrity(), left.max_integrity, "Subthreshold hit damaged equipment")

	mech.attack_generic(attacker, 0.2 * mech.max_integrity, BRUTE, 0, FALSE)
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

	mech.repair_damage(mech.max_integrity)
	TEST_ASSERT(right.is_inoperable(), "Hull repair also repaired the arm")
	TEST_ASSERT(!mech.repair_part_from_cabin(attacker, BODY_ZONE_L_ARM), "An outsider started an internal repair")
	TEST_ASSERT(!mech.repair_part("invalid"), "Unknown repair zone was accepted")
	TEST_ASSERT(mech.repair_part(BODY_ZONE_L_ARM), "Part repair failed")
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
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_R_LEG], 100, "Untargeted leg took damage")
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
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_L_LEG], 100, "Full repair left the left leg damaged")
	TEST_ASSERT_EQUAL(mech.part_integrity[BODY_ZONE_R_LEG], 100, "Full repair left the right leg damaged")
	TEST_ASSERT_EQUAL(mech.damaged_move_delay(), base_delay, "Full repair left the mech slowed")
	TEST_ASSERT_EQUAL(mech.damaged_step_cost(), base_cost, "Full repair left an energy penalty")
	TEST_ASSERT_EQUAL(weapon.get_equip_cooldown(), base_cooldown, "Full repair left a targeting penalty")
	TEST_ASSERT_EQUAL(generator.get_integrity(), generator.max_integrity, "Full repair skipped equipment")
	TEST_ASSERT(!generator.active, "Repair unexpectedly restarted the generator")
