/datum/sprite_accessory/snouts
	icon = 'icons/mob/human/species/lizard/lizard_misc.dmi'
	em_block = TRUE
	/// Whether head markings should use the sharp snout mask, when available.
	var/is_sharp = FALSE

/datum/sprite_accessory/snouts/sharp
	name = "Sharp"
	icon_state = "sharp"
	is_sharp = TRUE

/datum/sprite_accessory/snouts/round
	name = "Round"
	icon_state = "round"

/datum/sprite_accessory/snouts/sharplight
	name = "Sharp + Light"
	icon_state = "sharplight"
	is_sharp = TRUE

/datum/sprite_accessory/snouts/roundlight
	name = "Round + Light"
	icon_state = "roundlight"
