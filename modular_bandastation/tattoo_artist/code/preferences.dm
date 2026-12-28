/// Owns at most one drawing window for the selected character.
/datum/preference_middleware/tattoos
	action_delegations = list(
		"open_tattoo_editor" = PROC_REF(open_editor),
		"delete_tattoo" = PROC_REF(delete_tattoo),
		"clear_tattoos" = PROC_REF(clear_tattoos),
	)
	/// The draft must not follow the player to another character.
	var/datum/tattoo_session/character/editor

/datum/preference_middleware/tattoos/Destroy()
	QDEL_NULL(editor)
	return ..()

/datum/preference_middleware/tattoos/on_new_character(mob/user)
	QDEL_NULL(editor)
	preferences.tattoo_revision++

/datum/preference_middleware/tattoos/get_ui_data(mob/user)
	var/list/profile = preferences.get_tattoo_slot(preferences.default_slot)
	var/list/records = profile?["drawn_tattoos"]
	var/list/entries = list()
	if(islist(records) && length(records))
		for(var/zone in GLOB.all_body_zones)
			for(var/side in GLOB.cardinals)
				var/id = "[zone]:[side]"
				var/list/record = records[id]
				if(!islist(record))
					continue
				var/label = "[ru_parse_zone(zone, declent = NOMINATIVE)] · [tattoo_side_label(side, record["all_views"] == TRUE)]"
				entries += list(list("id" = id, "label" = label))
	return list(
		"tattoo_count" = profile ? length(records) : null,
		"saved_tattoos" = entries,
		"tattoo_revision" = preferences.tattoo_revision,
	)

/// Resolve the slot through the open preferences menu, never through the player's current body.
/datum/preference_middleware/tattoos/proc/current_profile(mob/user, slot)
	if(QDELETED(user) || QDELETED(preferences) || QDELETED(preferences.character_preview_view))
		return null
	var/client/player = GET_CLIENT(user)
	if(!player || player != preferences.parent || player.prefs != preferences || player.mob != user || slot != preferences.default_slot)
		return null
	return preferences.get_tattoo_slot(slot)

/// Only resolve a menu selection from the current list, never from a client-supplied reference.
/datum/preference_middleware/tattoos/proc/selected_record(list/profile, list/params)
	var/list/records = profile?["drawn_tattoos"]
	var/id = params["id"]
	if(!islist(records) || params["revision"] != preferences.tattoo_revision || !istext(id) || !islist(records[id]))
		return null
	return records[id]

/datum/preference_middleware/tattoos/proc/open_editor(list/params, mob/user)
	var/list/profile = current_profile(user, params["slot"])
	if(!profile)
		return FALSE
	var/list/original
	if("id" in params)
		original = selected_record(profile, params)
		if(!original)
			return FALSE
	if(!QDELETED(editor) && editor.can_continue())
		if(editor.original != original)
			to_chat(user, span_warning("Сначала сохраните или отмените открытый эскиз."))
		editor.ui_interact(user)
		return FALSE
	QDEL_NULL(editor)
	// The normal job preview can be dressed or even show a silicon.
	var/mob/living/carbon/human/dummy/mannequin = new
	preferences.apply_prefs_to(mannequin)
	mannequin.restore_saved_tattoos(preferences, preferences.default_slot, original)
	editor = new(src, user, mannequin, profile, original)
	if(!editor.limb)
		to_chat(user, span_warning(original ? "Рисунок не подходит текущему телу персонажа." : "Нет свободных участков кожи для татуировки."))
		QDEL_NULL(editor)
		return FALSE
	editor.ui_interact(user)
	return FALSE

/datum/preference_middleware/tattoos/proc/delete_tattoo(list/params, mob/user)
	var/list/profile = current_profile(user, params["slot"])
	var/list/record = selected_record(profile, params)
	if(!record)
		return FALSE
	if(editor?.original == record)
		QDEL_NULL(editor)
	var/list/records = profile["drawn_tattoos"]
	records -= params["id"]
	if(!length(records))
		profile -= "drawn_tattoos"
	preferences.save_tattoo_changes(preferences.default_slot)
	return FALSE // save_tattoo_changes refreshes the menu.

/datum/preference_middleware/tattoos/proc/clear_tattoos(list/params, mob/user)
	var/list/profile = current_profile(user, params["slot"])
	if(!profile || params["revision"] != preferences.tattoo_revision || !length(profile["drawn_tattoos"]))
		return FALSE
	QDEL_NULL(editor)
	// Include drawings hidden by a change of species or missing limb. Stencils belong to the account.
	profile -= "drawn_tattoos"
	preferences.save_tattoo_changes(preferences.default_slot)
	return FALSE

/// Reuses the studio's drawing and review protocol on a disposable, unequipped preview.
/datum/tattoo_session/character
	/// The preferences menu that opened this editor.
	var/datum/preference_middleware/tattoos/menu
	/// Identity of the original save tree, including when a slot number is reused.
	var/list/profile
	/// A saved drawing stays intact until the player approves its replacement.
	var/list/original
	/// Character slot selected at the time of opening.
	var/slot
	/// Available body zones with localized labels.
	var/list/zones = list()

/datum/tattoo_session/character/New(datum/preference_middleware/tattoos/menu, mob/artist, mob/living/carbon/human/dummy/customer, list/profile, list/original)
	src.menu = menu
	src.profile = profile
	src.original = original
	slot = menu.preferences.default_slot
	palette = list()
	for(var/obj/item/tattoo_ink/ink as anything in typesof(/obj/item/tattoo_ink))
		palette |= initial(ink.pigment_color)
	. = ..(null, artist, customer, null)
	RegisterSignal(menu.preferences.character_preview_view, COMSIG_QDELETING, PROC_REF(end_session))
	if(original)
		load_drawing()
		return
	for(var/zone in GLOB.all_body_zones)
		var/obj/item/bodypart/part = customer.get_bodypart(zone)
		if(!part?.tattoo_skin_key())
			continue
		zones += list(list("id" = zone, "name" = ru_parse_zone(zone, declent = NOMINATIVE)))
		if(!limb)
			select_zone(zone)

/// Use the saved side and remap the artist's ink indices onto the full character palette.
/datum/tattoo_session/character/proc/load_drawing()
	var/list/records = profile["drawn_tattoos"]
	for(var/zone in GLOB.all_body_zones)
		for(var/direction in GLOB.cardinals)
			if(records["[zone]:[direction]"] != original)
				continue
			limb = customer.get_bodypart(zone)
			all_views = original["all_views"] == TRUE
			if(!limb || limb.tattoo_skin_key() != original["skin"] || !set_view(direction) || apply_stencil(original))
				limb = null
			return

/datum/tattoo_session/character/Destroy()
	if(menu?.editor == src)
		menu.editor = null
	menu = null
	profile = null
	original = null
	var/mob/living/carbon/human/dummy/mannequin = customer
	. = ..()
	qdel(mannequin)

/datum/tattoo_session/character/can_continue()
	return !QDELETED(src) && menu?.editor == src && menu.current_profile(artist, slot) == profile \
		&& !QDELETED(customer) && !QDELETED(limb) && limb.owner == customer

/datum/tattoo_session/character/is_occupied(direction)
	return saved_tattoo_occupies(profile["drawn_tattoos"], limb.body_zone, direction, original)

/// Switch only on a blank canvas. A failed selection keeps the previous mask and direction.
/datum/tattoo_session/character/proc/select_zone(zone)
	if(!(zone in GLOB.all_body_zones) || phase != "draft" || bitmap != empty_bitmap)
		return FALSE
	var/obj/item/bodypart/part = customer.get_bodypart(zone)
	if(!part?.tattoo_skin_key())
		return FALSE
	var/obj/item/bodypart/previous = limb
	var/previous_all_views = all_views
	limb = part
	all_views = FALSE
	for(var/direction in list(SOUTH, NORTH, EAST, WEST))
		if(set_view(direction))
			stencil_error = null
			return TRUE
	limb = previous
	all_views = previous_all_views
	return FALSE

/datum/tattoo_session/character/ui_data(mob/user)
	. = ..()
	.["mode"] = "preferences"
	.["editing"] = !isnull(original)
	.["zones"] = zones
	.["zoneId"] = limb.body_zone
	.["targetName"] = customer.real_name

/datum/tattoo_session/character/handle_action(mob/user, action, list/params)
	if(user != artist || !can_continue())
		return FALSE
	if(original && (action == "zone" || action == "direction"))
		return FALSE
	switch(action)
		if("zone")
			if(params["revision"] != revision)
				return FALSE
			if(!select_zone(params["zone"]))
				report_error(user, "на этом участке нет свободных ракурсов")
			return TRUE
		if("approve")
			if(phase != "review" || !reviewed || params["revision"] != revision)
				return FALSE
			// Leave the draft available as a stencil if the player removed the original in-game.
			var/list/records = profile["drawn_tattoos"]
			if(original && records?["[limb.body_zone]:[side]"] != original)
				report_error(user, "исходная татуировка изменилась. Можно вернуться к эскизу и сохранить его как трафарет")
				return FALSE
			// Species and prosthetics can change in the other window without a slot switch.
			var/mob/living/carbon/human/dummy/current = new
			menu.preferences.apply_prefs_to(current)
			var/current_skin = current.get_bodypart(limb.body_zone)?.tattoo_skin_key()
			qdel(current)
			if(current_skin != reviewed.skin_key || is_occupied(all_views ? null : side) || !limb.apply_drawn_tattoo(reviewed, restoring = TRUE))
				report_error(user, "участок изменился, откройте редактор заново")
				return FALSE
			var/datum/tattoo_design/design = reviewed
			reviewed = null // The preview limb owns the finished drawing.
			if(menu.preferences.set_saved_tattoo(slot, limb, design, TRUE, original))
				to_chat(user, span_notice("Татуировка сохранена для следующего появления персонажа."))
			else
				report_error(user, "не удалось сохранить рисунок")
			qdel(src)
			return FALSE
	return ..()
