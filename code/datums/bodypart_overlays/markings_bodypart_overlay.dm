/// For body markings applied on the species, which need some extra code
/datum/bodypart_overlay/simple/body_marking
	layers = list("" = BODY_ADJ_LAYER)
	offset_location = ENTIRE_BODY
	/// Listen to the gendercode, if the limb is bimorphic
	var/use_gender = FALSE
	/// Which dna feature key to draw from
	var/dna_feature_key

	/// BANDASTATION ADDITION START - Species
	/// Which dna color feature use to color the markings
	var/dna_color_feature_key
	/// BANDASTATION ADDITION START - Species

	/// Which bodyparts do we apply ourselves to?
	var/list/applies_to = list(
		/obj/item/bodypart/arm/left,
		/obj/item/bodypart/arm/right,
		/obj/item/bodypart/chest,
		/obj/item/bodypart/head,
		/obj/item/bodypart/leg/left,
		/obj/item/bodypart/leg/right,
	)

/// Get the accessory list from SSaccessories. Used in species.dm to get the right sprite
/datum/bodypart_overlay/simple/body_marking/proc/get_accessory(name)
	CRASH("get_accessories() not overriden on [type] !")

/datum/bodypart_overlay/simple/body_marking/set_appearance(name, set_color)
	var/datum/sprite_accessory/accessory = get_accessory(name)
	if(isnull(accessory))
		return

	icon = accessory.icon
	icon_state = accessory.icon_state
	use_gender = accessory.gender_specific
	draw_color = accessory.color_src ? set_color : null

/datum/bodypart_overlay/simple/body_marking/icon_render_key(obj/item/bodypart/limb)
	. = ..()
	. += use_gender
	. += draw_color

/datum/bodypart_overlay/simple/body_marking/can_draw_on_bodypart(obj/item/bodypart/bodypart_owner, mob/living/carbon/owner)
	if(!..() || icon_state == SPRITE_ACCESSORY_NONE)
		return FALSE
	// The space mesh outlines markings past the edges of a fitted expedition shell.
	if(bodypart_owner.limb_id in list(SPECIES_VOX, SPECIES_RESOMI))
		if(bodypart_owner.body_zone == BODY_ZONE_CHEST)
			return !bodypart_owner.wearing_expedition_tail_cover()
		return !bodypart_owner.wearing_expedition_helmet()
	return TRUE

/datum/bodypart_overlay/simple/body_marking/get_image(obj/item/bodypart/limb, layer_index, layer_real)
	var/gender_string = (use_gender && limb.is_dimorphic) ? (limb.gender == MALE ? MALE : FEMALE + "_") : "" //we only got male and female sprites
	return mutable_appearance(icon, gender_string + icon_state + "_" + limb.body_zone, layer = layer_real)

/datum/bodypart_overlay/simple/body_marking/get_accessory(name)
	return SSaccessories.feature_list[dna_feature_key][name]

/datum/bodypart_overlay/simple/body_marking/moth
	dna_feature_key = FEATURE_MOTH_MARKINGS

/datum/bodypart_overlay/simple/body_marking/lizard
	dna_feature_key = FEATURE_LIZARD_MARKINGS
	dna_color_feature_key = FEATURE_UNATHI_BODY_COLOR
	applies_to = list(
		/obj/item/bodypart/chest,
		/obj/item/bodypart/arm/left,
		/obj/item/bodypart/arm/right,
		/obj/item/bodypart/leg/left,
		/obj/item/bodypart/leg/right,
	)

/// The same leg switches sprites when footwear compresses digitigrade feet.
/datum/bodypart_overlay/simple/body_marking/lizard/proc/marking_state(obj/item/bodypart/limb)
	if(limb.body_zone == BODY_ZONE_CHEST)
		var/prefix = limb.limb_gender == "m" ? MALE : FEMALE
		return "[prefix]_[icon_state]_chest"
	if(limb.limb_id == BODYPART_ID_DIGITIGRADE)
		return "[icon_state]_digi_[limb.body_zone]"
	return "[icon_state]_[limb.body_zone]"

/datum/bodypart_overlay/simple/body_marking/lizard/can_draw_on_bodypart(obj/item/bodypart/bodypart_owner, mob/living/carbon/owner)
	return ..() && icon_exists(icon, marking_state(bodypart_owner))

/// Hands render above sleeves. Keep the arm pattern under clothing and the hand pattern under gloves.
/datum/bodypart_overlay/simple/body_marking/lizard/get_all_overlays(obj/item/bodypart/limb)
	. = ..()
	if(limb.aux_zone && icon_exists(icon, "[icon_state]_[limb.aux_zone]"))
		. += get_overlay(limb, limb.aux_zone, -HAND_MARKINGS_LAYER)

/datum/bodypart_overlay/simple/body_marking/lizard/get_image(obj/item/bodypart/limb, layer_index, layer_real)
	var/state = layer_index ? "[icon_state]_[layer_index]" : marking_state(limb)
	return mutable_appearance(icon, state, layer = layer_real)

/datum/bodypart_overlay/simple/body_marking/lizard/color_image(image/overlay, obj/item/bodypart/limb, layer_index)
	overlay.color = draw_color || limb.draw_color

/// Crest details follow the parent style and keep their own dye on a severed head.
/datum/bodypart_overlay/simple/body_marking/unathi
	applies_to = list(/obj/item/bodypart/head)
	offset_location = UPPER_BODY
	/// Only beads and webbed styles have a second mask.
	var/is_detail = FALSE
	/// Snout markings remain visible under hair-covering caps.
	var/hide_flags = HIDEHAIR

/datum/bodypart_overlay/simple/body_marking/unathi/set_appearance(name, set_color)
	..()
	if(!is_detail || icon_state == SPRITE_ACCESSORY_NONE)
		return
	icon_state = icon_exists(icon, "[icon_state]_detail_head") ? "[icon_state]_detail" : SPRITE_ACCESSORY_NONE

/datum/bodypart_overlay/simple/body_marking/unathi/can_draw_on_bodypart(obj/item/bodypart/bodypart_owner, mob/living/carbon/owner)
	return ..() && !(owner?.obscured_slots & hide_flags) && !bodypart_owner.wearing_expedition_helmet(SPECIES_UNATHI)

/datum/bodypart_overlay/simple/body_marking/unathi/crest
	dna_feature_key = FEATURE_UNATHI_CREST
	dna_color_feature_key = FEATURE_UNATHI_CREST_COLOR

/datum/bodypart_overlay/simple/body_marking/unathi/crest/detail
	is_detail = TRUE
	dna_color_feature_key = FEATURE_UNATHI_CREST_DETAIL_COLOR

/datum/bodypart_overlay/simple/body_marking/unathi/markings
	dna_feature_key = FEATURE_UNATHI_MARKINGS
	dna_color_feature_key = FEATURE_UNATHI_MARKINGS_COLOR
	hide_flags = HIDESNOUT
	/// Resolved when the accessory changes; only some markings need to inspect the snout.
	var/round_marking_state
	var/sharp_marking_state

/datum/bodypart_overlay/simple/body_marking/unathi/markings/set_appearance(name, set_color)
	var/previous_icon = icon
	var/previous_state = icon_state
	..()
	if(icon == previous_icon && icon_state == previous_state)
		return
	round_marking_state = "[icon_state]_head"
	sharp_marking_state = null
	if(icon_state != SPRITE_ACCESSORY_NONE && icon_exists(icon, "[icon_state]_sharp_head"))
		sharp_marking_state = "[icon_state]_sharp_head"

/// Select the matching Paradise mask from the actual snout, including after an organ change.
/datum/bodypart_overlay/simple/body_marking/unathi/markings/proc/marking_state(obj/item/bodypart/limb)
	if(sharp_marking_state)
		var/datum/bodypart_overlay/mutant/snout/snout = locate() in limb.bodypart_overlays
		var/datum/sprite_accessory/snouts/snout_accessory = snout?.sprite_datum
		if(istype(snout_accessory) && snout_accessory.is_sharp)
			return sharp_marking_state
	return round_marking_state

/datum/bodypart_overlay/simple/body_marking/unathi/markings/get_image(obj/item/bodypart/limb, layer_index, layer_real)
	return mutable_appearance(icon, marking_state(limb), layer = layer_real)

/datum/bodypart_overlay/simple/body_marking/unathi/markings/icon_render_key(obj/item/bodypart/limb)
	. = ..()
	. += marking_state(limb)
