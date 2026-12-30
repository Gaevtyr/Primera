/// Read-only identity for in-world observation. Gameplay, character setup and admin tools retain the actual species.
/datum/species/proc/get_public_species() as /datum/species
	return src

/datum/species/human/replicant/get_public_species()
	return GLOB.species_prototypes[/datum/species/human]

/// Mirrors, random bodies and public records have no player profile to supply a replicant's identity.
/proc/get_public_roundstart_species()
	var/list/species_ids = get_selectable_species() - SPECIES_REPLICANT
	return length(species_ids) ? species_ids : list(SPECIES_HUMAN)

/// Use for public human classification. Body transformations still use ishumanbasic().
/proc/appears_human(mob/living/carbon/human/subject)
	return istype(subject) && subject.dna?.species?.get_public_species()?.type == /datum/species/human

/// Returns the species' evil laugh sound
/datum/species/proc/get_evil_laugh_sound(mob/living/carbon/human/user)
	return

/datum/species/human/get_evil_laugh_sound(mob/living/carbon/human/user)
	if(user.physique == FEMALE)
		return pick(HUMAN_EVIL_LAUGH_SOUNDS_FEMALE)
	return pick(HUMAN_EVIL_LAUGH_SOUNDS_MALE)

/datum/species/jelly/get_evil_laugh_sound(mob/living/carbon/human/user)
	if(user.physique == FEMALE)
		return pick(HUMAN_EVIL_LAUGH_SOUNDS_FEMALE)
	return pick(HUMAN_EVIL_LAUGH_SOUNDS_MALE)

/datum/species/pod/get_evil_laugh_sound(mob/living/carbon/human/user)
	if(user.physique == FEMALE)
		return pick(HUMAN_EVIL_LAUGH_SOUNDS_FEMALE)
	return pick(HUMAN_EVIL_LAUGH_SOUNDS_MALE)

/datum/species/skrell/get_evil_laugh_sound(mob/living/carbon/human/user)
	if(user.physique == FEMALE)
		return pick(HUMAN_EVIL_LAUGH_SOUNDS_FEMALE)
	return pick(HUMAN_EVIL_LAUGH_SOUNDS_MALE)

/datum/species/tajaran/get_evil_laugh_sound(mob/living/carbon/human/user)
	if(user.physique == FEMALE)
		return pick(HUMAN_EVIL_LAUGH_SOUNDS_FEMALE)
	return pick(HUMAN_EVIL_LAUGH_SOUNDS_MALE)

/datum/species/vulpkanin/get_evil_laugh_sound(mob/living/carbon/human/user)
	if(user.physique == FEMALE)
		return pick(HUMAN_EVIL_LAUGH_SOUNDS_FEMALE)
	return pick(HUMAN_EVIL_LAUGH_SOUNDS_MALE)

/datum/species/moth/get_evil_laugh_sound(mob/living/carbon/human/user)
	return 'sound/mobs/humanoids/moth/moth_laugh1.ogg'
