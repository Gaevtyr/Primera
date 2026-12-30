// CI starts without ROUNDSTART_RACES. Include forbidden targets so the scanner must reject them itself.
/datum/unit_test/dna_console_genotype
	var/list/original_roundstart_races
	var/list/added_races

/datum/unit_test/dna_console_genotype/proc/configure_transformation_races()
	var/list/configured = CONFIG_GET(keyed_list/roundstart_races)
	original_roundstart_races = GLOB.roundstart_races
	GLOB.roundstart_races = list(
		SPECIES_HUMAN, SPECIES_UNATHI, SPECIES_MOTH, SPECIES_PLASMAMAN, SPECIES_VOX,
		SPECIES_FELINE, SPECIES_IPC, SPECIES_ANDROID, SPECIES_DRASK, SPECIES_RESOMI,
	)
	added_races = GLOB.roundstart_races - configured
	for(var/species_id in added_races)
		configured[species_id] = TRUE

/datum/unit_test/dna_console_genotype/Destroy()
	if(added_races)
		var/list/configured = CONFIG_GET(keyed_list/roundstart_races)
		configured -= added_races
		GLOB.roundstart_races = original_roundstart_races
	return ..()

/// An extracted brain is a read-only source, not a way to edit a patient's DNA or copy their identity.
/datum/unit_test/dna_console_genotype/Run()
	var/mob/living/carbon/human/operator = allocate(/mob/living/carbon/human/consistent)
	var/obj/machinery/dna_scannernew/scanner = allocate(/obj/machinery/dna_scannernew, run_loc_floor_bottom_left)
	var/obj/machinery/computer/dna_console/console = allocate(/obj/machinery/computer/dna_console, run_loc_floor_top_right)
	console.set_connected_scanner(scanner)
	scanner.set_is_operational(TRUE)
	console.set_is_operational(TRUE)
	var/datum/tgui/editor = allocate(/datum/tgui, operator, console, "DnaConsole")
	editor.status = UI_INTERACTIVE
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent)
	patient.set_haircolor("#aa2211", update = FALSE)
	patient.dna.update_dna_identity()
	var/initial_identity = patient.dna.unique_identity
	var/initial_features = patient.dna.unique_features
	patient.set_haircolor("#1144aa", update = FALSE)
	patient.dna.update_dna_identity()
	TEST_ASSERT_NOTEQUAL(initial_identity, patient.dna.unique_identity, "The patient's current DNA must have changed.")
	scanner.open_machine()
	scanner.close_machine(patient)
	var/list/data = console.ui_data(operator)
	TEST_ASSERT_EQUAL(data["originalAppearance"]["UI"], initial_identity, "The console must read the pre-mutation identity.")
	scanner.open_machine()
	var/obj/item/organ/brain/brain = patient.get_organ_slot(ORGAN_SLOT_BRAIN)
	brain.Remove(patient, special = TRUE)
	operator.dna.update_dna_identity()
	var/host_identity = operator.dna.unique_identity
	brain.Insert(operator, special = TRUE, movement_flags = DELETE_IF_REPLACED)
	brain.Remove(operator, special = TRUE)
	TEST_ASSERT_EQUAL(operator.original_appearance["UI"], host_identity, "Implantation must not change the host's original profile.")
	TEST_ASSERT(operator.put_in_hands(brain), "Failed to pick up the extracted brain.")
	TEST_ASSERT_EQUAL(scanner.item_interaction(operator, brain), ITEM_INTERACT_SUCCESS, "The scanner should accept a brain from a hand.")
	data = console.ui_data(operator)
	TEST_ASSERT(data["isBrain"] && !data["isViableSubject"], "Brains must not be editable.")
	TEST_ASSERT_EQUAL(data["originalAppearance"]["UI"], initial_identity, "A transplanted brain must retain its donor's original identity.")
	var/list/save = list("index" = "1", "subject_ref" = REF(brain))
	TEST_ASSERT(console.ui_act("save_original_appearance", save, editor), "A donor brain should provide an appearance sample.")
	var/list/sample = console.genetic_makeup_buffer[1]
	TEST_ASSERT_EQUAL(sample["UF"], initial_features, "The original species DNA should be saved.")
	TEST_ASSERT_NULL(sample["UE"], "An appearance sample must not copy identity enzymes.")
	scanner.open_machine()
	var/obj/item/organ/brain/empty = allocate(/obj/item/organ/brain)
	scanner.close_machine(empty)
	TEST_ASSERT_NULL(console.get_original_appearance(), "Empty organs have no donor data.")
	TEST_ASSERT(!console.ui_act("save_original_appearance", save, editor), "A previous donor must not be saved after removal.")

/// Exercise both outcomes on the actual console and scanner, including a second cycle after power loss.
/datum/unit_test/dna_console_genotype/transformation/Run()
	configure_transformation_races()
	var/mob/living/carbon/human/operator = allocate(/mob/living/carbon/human/consistent)
	var/obj/machinery/dna_scannernew/scanner = allocate(/obj/machinery/dna_scannernew, run_loc_floor_bottom_left)
	var/obj/machinery/computer/dna_console/console = allocate(/obj/machinery/computer/dna_console, run_loc_floor_top_right)
	console.set_connected_scanner(scanner)
	scanner.set_is_operational(TRUE)
	console.set_is_operational(TRUE)
	var/datum/tgui/editor = allocate(/datum/tgui, operator, console, "DnaConsole")
	editor.status = UI_INTERACTIVE
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent)
	patient.dna.update_dna_identity()
	var/initial_identity = patient.dna.unique_identity
	var/obj/item/organ/brain/brain = patient.get_organ_slot(ORGAN_SLOT_BRAIN)
	var/obj/item/organ/heart/cybernetic/heart = allocate(/obj/item/organ/heart/cybernetic)
	heart.Insert(patient, special = TRUE, movement_flags = DELETE_IF_REPLACED)
	scanner.open_machine()
	scanner.close_machine(patient)
	var/list/start = list("subject_ref" = REF(patient))
	for(var/blocked in list(SPECIES_IPC, SPECIES_ANDROID, SPECIES_FELINE, SPECIES_DRASK, SPECIES_RESOMI, SPECIES_HUMAN, "unknown"))
		start["species"] = blocked
		TEST_ASSERT(!console.ui_act("start_transformation", start, editor), "Server accepted forbidden target [blocked].")
	var/base_time = scanner.get_transformation_duration()
	scanner.precision_coeff++
	TEST_ASSERT(scanner.get_transformation_duration() < base_time, "An upgraded part must shorten the cycle.")
	start["species"] = SPECIES_UNATHI
	TEST_ASSERT(console.ui_act("start_transformation", start, editor), "The scanner must accept a standard target.")
	TEST_ASSERT(scanner.locked, "The cycle must lock the door.")
	TEST_ASSERT(!console.ui_act("toggle_lock", list(), editor), "Ordinary controls cannot bypass the lock.")
	scanner.transformation_end = world.time + scanner.transformation_duration / 2
	scanner.set_is_operational(FALSE)
	TEST_ASSERT(!scanner.locked && !scanner.transformation_target, "Power loss must release the lock and cancel the cycle.")
	TEST_ASSERT_EQUAL(patient.dna.species.type, /datum/species/human, "An interrupted change must not complete.")
	TEST_ASSERT_EQUAL(patient.get_organ_slot(ORGAN_SLOT_BRAIN), brain, "Partial conversion must spare the brain.")
	var/datum/species/unathi = GLOB.species_prototypes[/datum/species/unathi]
	var/changed_limbs = 0
	for(var/zone in GLOB.limb_zones)
		if(patient.get_bodypart(zone).type == unathi.bodypart_overrides[zone])
			changed_limbs++
	TEST_ASSERT(changed_limbs > 0 && changed_limbs < 4, "The patient must have limbs of both species.")
	var/changed_organs = 0
	for(var/slot in list(ORGAN_SLOT_EYES, ORGAN_SLOT_LIVER, ORGAN_SLOT_TONGUE))
		var/obj/item/organ/organ = patient.get_organ_slot(slot)
		if(organ?.type == unathi.get_mutant_organ_type_for_slot(slot))
			changed_organs++
	TEST_ASSERT(changed_organs > 0 && changed_organs < 3, "The patient must have internal organs of both species.")
	scanner.set_is_operational(TRUE)
	start["species"] = SPECIES_MOTH
	TEST_ASSERT(console.ui_act("start_transformation", start, editor), "A second cycle should be possible after the power returns.")
	scanner.transformation_end = world.time
	scanner.process(1)
	TEST_ASSERT_EQUAL(patient.dna.species.type, /datum/species/moth, "The completed cycle must change species.")
	TEST_ASSERT_EQUAL(patient.get_organ_slot(ORGAN_SLOT_HEART), heart, "The operation must preserve prosthetics.")
	for(var/slot in list(ORGAN_SLOT_EYES, ORGAN_SLOT_LIVER, ORGAN_SLOT_TONGUE))
		var/obj/item/organ/organ = patient.get_organ_slot(slot)
		TEST_ASSERT_EQUAL(organ?.type, patient.dna.species.get_mutant_organ_type_for_slot(slot), "A completed cycle must repair the partial change in [slot].")
	brain = patient.get_organ_slot(ORGAN_SLOT_BRAIN)
	TEST_ASSERT_EQUAL(brain.original_appearance["UI"], initial_identity, "Changing species must preserve the brain's original profile.")
	TEST_ASSERT(!scanner.locked && !scanner.transformation_target, "Successful completion must release the lock.")
	start["species"] = SPECIES_HUMAN
	TEST_ASSERT(console.ui_act("start_transformation", start, editor), "The original species should now be available.")
	var/list/data = console.ui_data(operator)
	TEST_ASSERT_EQUAL(data["activeTransformation"]["subject_ref"], REF(patient), "Progress must refer to the current patient.")
	var/list/stop = list("subject_ref" = REF(operator), "cycle_id" = data["activeTransformation"]["cycle_id"])
	TEST_ASSERT(!console.ui_act("stop_transformation", stop, editor), "A different patient's stop request must be refused.")
	stop["subject_ref"] = REF(patient)
	TEST_ASSERT(console.ui_act("stop_transformation", stop, editor), "The emergency control must interrupt the cycle.")
	TEST_ASSERT(!scanner.locked && !scanner.transformation_target, "An emergency stop must release the patient.")
	TEST_ASSERT(console.ui_act("start_transformation", start, editor), "The same patient must be able to retry.")
	TEST_ASSERT(!console.ui_act("stop_transformation", stop, editor), "A late stop from the previous cycle must not interrupt a retry.")
	TEST_ASSERT(scanner.locked && scanner.transformation_target, "The new cycle must still be running.")
	data = console.ui_data(operator)
	stop["cycle_id"] = data["activeTransformation"]["cycle_id"]
	TEST_ASSERT(console.ui_act("stop_transformation", stop, editor), "The current cycle must still respond to an emergency stop.")

/// Plasmamen need a heart on becoming human. Deliberately removed organs must still be missing.
/datum/unit_test/dna_console_genotype/plasmaman/Run()
	configure_transformation_races()
	var/mob/living/carbon/human/operator = allocate(/mob/living/carbon/human/consistent)
	var/obj/machinery/dna_scannernew/scanner = allocate(/obj/machinery/dna_scannernew, run_loc_floor_bottom_left)
	var/obj/machinery/computer/dna_console/console = allocate(/obj/machinery/computer/dna_console, run_loc_floor_top_right)
	console.set_connected_scanner(scanner)
	scanner.set_is_operational(TRUE)
	console.set_is_operational(TRUE)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent)
	patient.set_species(/datum/species/plasmaman)
	var/obj/item/organ/ears/ears = patient.get_organ_slot(ORGAN_SLOT_EARS)
	ears.Remove(patient, special = TRUE)
	qdel(ears)
	scanner.open_machine()
	scanner.close_machine(patient)
	TEST_ASSERT(scanner.start_transformation(SPECIES_HUMAN, operator), "Plasmamen should be eligible even without a tier 3 scanner.")
	scanner.transformation_end = world.time
	scanner.process(1)
	TEST_ASSERT_NOTNULL(patient.get_organ_slot(ORGAN_SLOT_HEART), "A new body must have its naturally required organs.")
	TEST_ASSERT_NULL(patient.get_organ_slot(ORGAN_SLOT_EARS), "Surgically removed ears should not regrow.")
	TEST_ASSERT(scanner.start_transformation(SPECIES_VOX, operator), "A new cycle should be possible.")
	patient.forceMove(run_loc_floor_top_right)
	TEST_ASSERT(!scanner.locked && !scanner.transformation_target, "Removing the subject must cancel pending work.")
	TEST_ASSERT_EQUAL(patient.dna.species.type, /datum/species/human, "An ejected patient must not transform.")
