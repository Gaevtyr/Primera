/datum/language/draconic
	name = "Синта'унати"
	desc = "Общий язык унатхов, состоящий из шипящих и дребезжащих звуков."
	key = "o"
	flags = LANGUAGE_TONGUELESS_SPEECH
	space_chance = 12
	sentence_chance = 0
	between_word_sentence_chance = 10
	between_word_space_chance = 75
	additional_syllable_low = 0
	additional_syllable_high = 3
	syllables = list(
		"за", "аз", "зэ", "эз", "зи", "из", "зо", "оз", "зу", "уз", "зс", "сз",
		"ха", "ах", "хэ", "эх", "хи", "их", "хо", "ох", "ху", "ух", "хс", "ш",
		"ла", "ал", "лэ", "эл", "ли", "ил", "ло", "ол", "лу", "ул", "лс", "сл",
		"ка", "ак", "кэ", "эк", "ки", "ик", "ко", "ок", "ку", "ук", "кс", "ск",
		"са", "ас", "сэ", "эс", "си", "ис", "со", "ос", "су", "ус", "сс", "сс",
		"ра", "ар", "рэ", "эр", "ри", "ир", "ро", "ор", "ру", "ур", "рс", "ср",
		"а",  "а",  "э",  "э",  "и",  "и",  "о",  "о",  "у",  "у",  "с",  "с"
	)
	special_characters = list("-")
	icon_state = "lizard"
	default_priority = 90

/datum/language/draconic/get_random_name(
	gender = NEUTER,
	name_count = default_name_count,
	syllable_min = default_name_syllable_min,
	syllable_max = default_name_syllable_max,
	force_use_syllables = FALSE,
)
	// Sinta'unati names use a separate phonetic pool so speech scrambling stays unchanged.
	var/static/list/name_syllables = list(
		"за", "зэ", "зи", "зо", "зу", "са", "сэ", "си", "со", "су",
		"сса", "сси", "ссо", "ссу", "ша", "ши", "шо", "шу", "ща", "щи", "щу",
		"ха", "хэ", "хи", "хо", "ху", "ка", "кэ", "ки", "ко", "ку",
		"кха", "кхи", "кху", "ска", "ске", "ски", "ско", "ску",
		"ла", "ли", "ло", "лу", "ра", "рэ", "ри", "ро", "ру",
		"аз", "из", "оз", "уз", "ас", "ис", "ос", "ус", "ах", "их", "ух",
		"ак", "ик", "ук", "ар", "ир", "ур", "ал", "ил", "ул", "кас", "ссар",
	)
	var/static/list/name_endings = list(
		"за", "зи", "зо", "са", "си", "су", "ши", "шу", "щи", "ха", "хи", "хо",
		"ка", "ки", "ло", "лу", "ра", "ри", "ру", "ски", "скел", "скек",
		"ас", "ис", "ус", "ах", "их", "ух", "ар", "ир", "ур", "ал", "ил", "ул",
		"х", "ш", "с", "сс", "к", "р", "л",
	)
	var/list/full_name = list()
	for(var/part in 1 to name_count)
		var/syllable_count = rand(syllable_min, syllable_max)
		var/new_name = pick(name_syllables)
		for(var/syllable = 2; syllable < syllable_count; syllable++)
			new_name += pick(name_syllables)
		if(syllable_count > 1)
			new_name += pick(name_endings)
		// Like Paradise, avoid runs of three or more consecutive "с" letters.
		while(findtextEx(new_name, "ссс"))
			new_name = replacetext(new_name, "ссс", "сс")
		full_name += capitalize(new_name)
	return jointext(full_name, random_name_spacer)
