-- Status HUD: meters for the criminal profile and the relationship, with a menu to edit and lock both.
-- Version 1.0 (20-12-2026). https://github.com/nilszh/status-hud - MIT license
--
-- The menu key (F12, see CONFIG) opens the menu: Up / Down (arrows, D-pad, Page Up / Down) pick a line,
-- Left / Right change it (hold to run), Enter steps forward, Backspace / Esc / the menu key close. While it is
-- open only the menu's own keys are taken from the game. Also VISE Menu > Lua mods > Status HUD.
-- All menu choices are remembered. Tested with GTA VI 1.0.2.1.
--
-- Game functions (as documented by HUD Meters' docs/SCORES.md and Honor Editor):
--   criminal profile (per story character, ids joaat("jason") / joaat("lucia")):
--     0xDBC5FD94E329B1B7 get score (u32 -> f32, -100 .. 10, higher is better)
--     0x4FA3A918D3A62600 set score (u32, f32)
--     0x6FD083FFCF8D1155 get level (u32 -> i32: 2 Psychopathic, 4 Ruthless, 5 Hardened, 7 Professional)
--     0x8E7E5529D775CC9F get breaking points (u32 -> i32: 0, 1 and 2 warnings, 3 Irredeemable)
--     0xB99BA0E3611EFFBB set breaking points (u32, i32)
--     0x726FFB7950D1EB82 current story character (-> u32)
--   relationship: PLAYER::_GET_RELATIONSHIP_VALUE (-> f32, 0 .. 100),
--     _GET_RELATIONSHIP_STATE (-> i32, 0 .. 3), _SET_RELATIONSHIP_VALUE (i32 score, u32 reason 0),
--     _SET_RELATIONSHIP_STATE (i32), _SET / _CLEAR_RELATIONSHIP_VALUE_LOWER / UPPER_BOUND,
--     _IS_PROTAGONIST_RELATIONSHIP_LEVEL_LOCKED / _SUPPRESSED (-> b: the story holds it).
-- The profile functions read through the player manager without a null test, so they are
-- only called while a player ped exists and the current character is Jason or Lucia.
--
-- Some helpers come from Honor Editor (MIT, Copyright (c) 2026 noburu), see Status-HUD-THIRD_PARTY_NOTICES.md.
-- Icons: the default icons of HUD Meters by bwcon (GPL-3.0). Font: Noto Sans (SIL Open Font License 1.1).

-- ===========================================================================
-- CONFIG: change these to taste. Values marked "default" only apply until the player
-- picks something else in the menu (the menu choice is then remembered).

local CONFIG = {
	-- Key that opens and closes the menu: A-Z, 0-9, F1-F12, INSERT, DELETE, HOME or END.
	-- Can also be changed in the menu; changing it here replaces a key chosen there.
	menu_key = "F12",

	-- Default language: "auto" (the game's language if the script has it, else English), "en", "de" or "ru".
	language = "auto",

	-- The short message: its centre as a share of the screen, and its text size at 1080p (grows with the resolution).
	notice_x = 0.5,
	notice_y = 0.09,
	notice_size = 26,

	-- Default display of each meter: "always", "on_change" or "off".
	show_profile = "always",
	show_relationship = "always",
	-- Default: also show the other character's profile.
	show_partner = false,
	-- Seconds a meter stays on screen after a change ("on_change").
	on_change_seconds = 6,

	-- Default HUD position: "bottom_right", "bottom_left", "top_right", "top_left" or "top_center".
	position = "bottom_right",
	-- Default sizes: "small", "medium" or "large".
	hud_size = "medium",
	menu_size = "small",
	-- Scale per size (at 1080p; both grow with the resolution).
	hud_scale = { small = 0.85, medium = 1.0, large = 1.2 },
	menu_scale = { small = 1.0, medium = 1.2, large = 1.4 },

	-- Holding Left / Right on a value: first repeat after, then every, faster after, then every (s).
	hold_delay = 0.35,
	hold_repeat = 0.08,
	hold_fast_after = 1.5,
	hold_fast_repeat = 0.03,

	-- How often the game values are read and the locks are checked (seconds).
	read_interval = 0.5,
	-- A locked profile the game keeps changing back is left alone after this many failed writes.
	lock_retries = 30,

	-- Colours (r, g, b from 0 to 1): menu accent, menu titles, relationship bar.
	accent = { 1.0, 0.42, 0.66 },
	title = { 1.0, 0.55, 0.75 },
	relationship_bar = { 1.0, 0.42, 0.66 },

	-- Files under scripts/. A font that cannot be loaded falls back to the default font.
	font_regular = "status-hud/NotoSans-Regular.ttf",
	font_bold = "status-hud/NotoSans-Bold.ttf",
	icon_dir = "status-hud/",
	-- Module with the letters the font loader leaves out (Cyrillic); see tools/make-glyphs.ps1 in the repository.
	-- (a module in scripts/lib: VISE's require only looks there).
	glyph_module = "status_hud_glyphs",

	-- Take the game actions bound to the menu keys away from the game while the menu is open
	-- (see KEY_BLOCK below), so arrows and Enter do not also steer or select in the game.
	-- The D-pad's game actions (blinkers, radio ...) are always taken while the menu uses it.
	block_menu_keys = true,

	-- Write timing to vise.log every 5 s.
	perf_log = false,
}

-- ===========================================================================
-- Texts. English is the base: a text missing in another language is shown in English.
-- To add a language, copy the "en" table, translate it and add its code to LANGUAGES.

local LANGUAGES = { "auto", "en", "de", "ru" }
local LANGUAGE_NAMES = { auto = "Auto", en = "English", de = "Deutsch", ru = "Русский" }

local STRINGS: { [string]: { [string]: string } } = {
	en = {
		menu_title = "STATUS HUD",
		lvl_professional = "Professional",
		lvl_hardened = "Hardened",
		lvl_ruthless = "Ruthless",
		lvl_psychopathic = "Psychopathic",
		lvl_irredeemable = "Irredeemable",
		rel_0 = "Running on Empty",
		rel_1 = "Partners in Crime",
		rel_2 = "Crazy in Love",
		rel_3 = "Hot Together",
		sec_profile = "CRIMINAL PROFILE",
		sec_relationship = "RELATIONSHIP",
		sec_display = "DISPLAY",
		character = "Character",
		level = "Level",
		value = "Value",
		breaks = "Breaking points",
		lock = "Lock",
		partner = "Partner on HUD",
		display = "Display",
		game_value = "Game value",
		position = "Position",
		menu_size = "Menu size",
		hud_size = "HUD size",
		language = "Language",
		menu_key = "Menu key",
		press = "Press the new key (Esc cancels)",
		key_set = "Menu key: %s",
		key_kept = "Key not changed",
		on = "on",
		off = "off",
		active = "(active)",
		as_game = "As game (%s)",
		range = "%d  (%d to %d)",
		breaks_0 = "none",
		breaks_1 = "1 warning",
		breaks_2 = "2 warnings",
		breaks_3 = "3 (Irredeemable)",
		show_always = "always",
		show_on_change = "on change",
		show_off = "off",
		pos_bottom_right = "bottom right",
		pos_bottom_left = "bottom left",
		pos_top_right = "top right",
		pos_top_left = "top left",
		pos_top_center = "top center",
		size_small = "small",
		size_medium = "medium",
		size_large = "large",
		not_saved = "not saved yet",
		restore = "%s  (Enter: restore)",
		need_game = "Only possible in game.",
		rel_in_mission = "The relationship stays as it is during a mission.",
		rel_story_lock = "The story is holding the relationship right now.",
		no_game_value = "No game value has been saved yet.",
		not_now = "Not possible right now: %s",
		profile_restored = "%s: game value restored, lock off.",
		relationship_restored = "Relationship: game value restored, lock off.",
		note_mission = "Mission",
		note_story = "Story lock",
		help = "Up/Down: line    Left/Right: change (hold)    %s / Backspace: close",
		f4_profile = "Profile",
		f4_relationship = "Relationship",
		f4_hud = "HUD",
		f4_description = "Criminal profile and relationship: display, edit and lock. Easier with %s.",
		f4_action = "Click: next value. Fine control with %s.",
	},
	de = {
		sec_profile = "VERBRECHERPROFIL",
		lvl_professional = "Professionell",
		lvl_hardened = "Abgebrüht",
		lvl_ruthless = "Gewalttätig",
		lvl_psychopathic = "Psycho",
		lvl_irredeemable = "Unberechenbar",
		-- As the German game shows them (16-12-2026): levels 2 to 4 keep their English names.
		rel_0 = "Auf Sparflamme",
		rel_1 = "Partners in Crime",
		rel_2 = "Crazy in Love",
		rel_3 = "Hot Together",
		sec_relationship = "BEZIEHUNG",
		sec_display = "ANZEIGE",
		character = "Figur",
		level = "Stufe",
		value = "Wert",
		breaks = "Bruchpunkte",
		lock = "Sperre",
		partner = "Partner im HUD",
		display = "Anzeige",
		game_value = "Spielwert",
		position = "Position",
		menu_size = "Menügröße",
		hud_size = "HUD-Größe",
		language = "Sprache",
		menu_key = "Menütaste",
		press = "Neue Taste drücken (Esc bricht ab)",
		key_set = "Menütaste: %s",
		key_kept = "Taste nicht geändert",
		on = "an",
		off = "aus",
		active = "(aktiv)",
		as_game = "Wie Spiel (%s)",
		range = "%d  (%d bis %d)",
		breaks_0 = "keine",
		breaks_1 = "1 Warnung",
		breaks_2 = "2 Warnungen",
		breaks_3 = "3 (Unberechenbar)",
		show_always = "immer",
		show_on_change = "bei Änderung",
		show_off = "aus",
		pos_bottom_right = "unten rechts",
		pos_bottom_left = "unten links",
		pos_top_right = "oben rechts",
		pos_top_left = "oben links",
		pos_top_center = "oben mitte",
		size_small = "klein",
		size_medium = "mittel",
		size_large = "groß",
		not_saved = "noch nicht gespeichert",
		restore = "%s  (Enter: zurück)",
		need_game = "Erst im Spiel möglich.",
		rel_in_mission = "Während einer Mission bleibt die Beziehung, wie sie ist.",
		rel_story_lock = "Die Story sperrt die Beziehung gerade.",
		no_game_value = "Es ist noch kein Spielwert gespeichert.",
		not_now = "Gerade nicht möglich: %s",
		profile_restored = "%s: Spielwert zurückgesetzt, Sperre aus.",
		relationship_restored = "Beziehung: Spielwert zurückgesetzt, Sperre aus.",
		note_mission = "Mission",
		note_story = "Story-Sperre",
		help = "Hoch/Runter: Zeile    Links/Rechts: ändern (halten)    %s / Backspace: zu",
		f4_profile = "Profil",
		f4_relationship = "Beziehung",
		f4_hud = "HUD",
		f4_description = "Verbrecherprofil und Beziehung: Anzeige, bearbeiten und sperren. Bequemer mit %s.",
		f4_action = "Klick: nächster Wert. Feiner einstellen mit %s.",
	},
	ru = {
		sec_profile = "КРИМИНАЛЬНЫЙ ПРОФИЛЬ",
		lvl_professional = "Профессионал",
		lvl_hardened = "Закалённый",
		lvl_ruthless = "Безжалостный",
		lvl_psychopathic = "Психопат",
		lvl_irredeemable = "Неисправимый",
		rel_0 = "На исходе",
		rel_1 = "Сообщники",
		rel_2 = "Без ума друг от друга",
		rel_3 = "Страсть",
		sec_relationship = "ОТНОШЕНИЯ",
		sec_display = "ОТОБРАЖЕНИЕ",
		character = "Персонаж",
		level = "Уровень",
		value = "Значение",
		breaks = "Точки срыва",
		lock = "Блокировка",
		partner = "Партнёр в HUD",
		display = "Показ",
		game_value = "Значение игры",
		position = "Позиция",
		menu_size = "Размер меню",
		hud_size = "Размер HUD",
		language = "Язык",
		menu_key = "Клавиша меню",
		press = "Нажмите новую клавишу (Esc: отмена)",
		key_set = "Клавиша меню: %s",
		key_kept = "Клавиша не изменена",
		on = "вкл",
		off = "выкл",
		active = "(активен)",
		as_game = "Как в игре (%s)",
		range = "%d  (от %d до %d)",
		breaks_0 = "нет",
		breaks_1 = "1 предупреждение",
		breaks_2 = "2 предупреждения",
		breaks_3 = "3 (Неисправимый)",
		show_always = "всегда",
		show_on_change = "при изменении",
		show_off = "выкл",
		pos_bottom_right = "внизу справа",
		pos_bottom_left = "внизу слева",
		pos_top_right = "вверху справа",
		pos_top_left = "вверху слева",
		pos_top_center = "вверху по центру",
		size_small = "маленький",
		size_medium = "средний",
		size_large = "большой",
		not_saved = "ещё не сохранено",
		restore = "%s  (Enter: вернуть)",
		need_game = "Доступно только в игре.",
		rel_in_mission = "Во время миссии отношения не меняются.",
		rel_story_lock = "Сюжет сейчас блокирует отношения.",
		no_game_value = "Значение игры ещё не сохранено.",
		not_now = "Сейчас невозможно: %s",
		profile_restored = "%s: значение игры восстановлено, блокировка выкл.",
		relationship_restored = "Отношения: значение игры восстановлено, блокировка выкл.",
		note_mission = "Миссия",
		note_story = "Блокировка сюжета",
		help = "Вверх/Вниз: строка    Влево/Вправо: изменить (удерживать)    %s / Backspace: закрыть",
		f4_profile = "Профиль",
		f4_relationship = "Отношения",
		f4_hud = "HUD",
		f4_description = "Криминальный профиль и отношения: показ, изменение и блокировка. Удобнее через %s.",
		f4_action = "Клик: следующее значение. Точнее через %s.",
	},
}

local LOG = "status-hud: "

-- ---------------------------------------------------------------------------
-- Game function ids

local GET_SCORE = "0xDBC5FD94E329B1B7"
local SET_SCORE = "0x4FA3A918D3A62600"
local GET_LEVEL = "0x6FD083FFCF8D1155"
local GET_BREAKS = "0x8E7E5529D775CC9F"
local SET_BREAKS = "0xB99BA0E3611EFFBB"
local CURRENT_CHARACTER = "0x726FFB7950D1EB82"
local SCREEN_FADED_OUT = "0x20D007B80AB8D37F"
local LOADING_SCREEN = "0x6F9A64F38E2B40A7"

local REL_GET = "PLAYER::_GET_RELATIONSHIP_VALUE"
local REL_STATE = "PLAYER::_GET_RELATIONSHIP_STATE"
local REL_SET = "PLAYER::_SET_RELATIONSHIP_VALUE"
local REL_SET_STATE = "PLAYER::_SET_RELATIONSHIP_STATE"
local REL_LOCKED = "PLAYER::_IS_PROTAGONIST_RELATIONSHIP_LEVEL_LOCKED"
local REL_SUPPRESSED = "PLAYER::_IS_PROTAGONIST_RELATIONSHIP_LEVEL_SUPPRESSED"

-- ---------------------------------------------------------------------------
-- Levels (names: text keys, see STRINGS)

local SCORE_MIN, SCORE_MAX = -100, 10

-- Profile levels by the game's level number: name, icon, bar colour.
local PROFILE_LEVELS: { [number]: { name: string, icon: string, rgb: { number } } } = {
	[2] = { name = "lvl_psychopathic", icon = "profile-0", rgb = { 0.55, 0.62, 0.72 } },
	[4] = { name = "lvl_ruthless", icon = "profile-1", rgb = { 0.66, 0.45, 0.86 } },
	[5] = { name = "lvl_hardened", icon = "profile-2", rgb = { 0.95, 0.58, 0.25 } },
	[7] = { name = "lvl_professional", icon = "profile-3", rgb = { 0.98, 0.82, 0.30 } },
}

local function profile_level_of(score: number): number
	return if score >= -10 then 7 elseif score >= -40 then 5 elseif score >= -70 then 4 else 2
end

-- Profile presets (Honor Editor's scores): the "Level" line jumps to one of these.
local PROFILE_PRESETS = {
	{ name = "lvl_professional", score = 4, breaks = 0 },
	{ name = "lvl_hardened", score = -25, breaks = 0 },
	{ name = "lvl_ruthless", score = -55, breaks = 0 },
	{ name = "lvl_psychopathic", score = -85, breaks = 0 },
	{ name = "lvl_irredeemable", score = -100, breaks = 3 },
}

-- Relationship levels 0 .. 3 (they start at 21 / 61 / 86) and the score a preset sets
-- (Love Lock's scores).
local REL_LEVELS = {
	{ name = "rel_0", icon = "relationship-0", score = 15 },
	{ name = "rel_1", icon = "relationship-1", score = 45 },
	{ name = "rel_2", icon = "relationship-2", score = 75 },
	{ name = "rel_3", icon = "relationship-3", score = 100 },
}

local function rel_state_of(v: number): number
	return if v >= 86 then 3 elseif v >= 61 then 2 elseif v >= 21 then 1 else 0
end

-- ---------------------------------------------------------------------------
-- Settings (remembered)

local function stored(key: string, default: any): any
	local ok, v = pcall(vise.storage.get, key)
	if ok and v ~= nil and type(v) == type(default) then
		return v
	end
	return default
end

local function remember(key: string, value: any)
	pcall(vise.storage.set, key, value)
end

local SHOW_MODES = { "always", "on_change", "off" }
local POSITIONS = { "bottom_right", "bottom_left", "top_right", "top_left", "top_center" }
local SIZES = { "small", "medium", "large" }

local function stored_choice(key: string, default: string, choices: { string }): string
	local v = stored(key, default)
	return if table.find(choices, v) then v elseif table.find(choices, default) then default else choices[1]
end

local settings = {
	language = stored_choice("language", CONFIG.language, LANGUAGES),
	show_profile = stored_choice("show_profile", CONFIG.show_profile, SHOW_MODES),
	show_relationship = stored_choice("show_relationship", CONFIG.show_relationship, SHOW_MODES),
	position = stored_choice("position", CONFIG.position, POSITIONS),
	size = stored_choice("size", CONFIG.hud_size, SIZES),
	menu_size = stored_choice("menu_size", CONFIG.menu_size, SIZES),
	prof_lock_jason = stored("prof_lock_jason", false),
	prof_score_jason = stored("prof_score_jason", 4),
	prof_breaks_jason = stored("prof_breaks_jason", 0),
	prof_lock_lucia = stored("prof_lock_lucia", false),
	prof_score_lucia = stored("prof_score_lucia", 4),
	prof_breaks_lucia = stored("prof_breaks_lucia", 0),
	rel_lock = stored("rel_lock", false),
	show_partner = stored("show_partner", CONFIG.show_partner),
	rel_score = stored("rel_score", 75),
}

-- The game's own values before this script first changed them ("game value"), to go back to.
-- NONE marks "not saved".
local NONE = -1000
settings.backup_score_jason = stored("backup_score_jason", NONE)
settings.backup_breaks_jason = stored("backup_breaks_jason", 0)
settings.backup_score_lucia = stored("backup_score_lucia", NONE)
settings.backup_breaks_lucia = stored("backup_breaks_lucia", 0)
settings.backup_rel = stored("backup_rel", NONE)

local function set_setting(key: string, value: any)
	settings[key] = value
	remember(key, value)
end

-- Keys the menu key can be, with their Windows virtual-key codes.
local KEY_CODES: { [string]: number } = { INSERT = 0x2D, DELETE = 0x2E, HOME = 0x24, END = 0x23 }
for c in string.gmatch("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", ".") do
	KEY_CODES[c] = string.byte(c)
end
for i = 1, 12 do
	KEY_CODES["F" .. i] = 0x6F + i
end
-- A key chosen in the menu is kept until CONFIG.menu_key is changed.
local menu_key = if KEY_CODES[CONFIG.menu_key] then CONFIG.menu_key else "F12"
local saved_key = stored("menu_key", {})
if saved_key.default == CONFIG.menu_key and KEY_CODES[saved_key.key] then
	menu_key = saved_key.key
end

-- The language in use ("auto" is resolved on the first tick).
local language = if STRINGS[settings.language] then settings.language else "en"

-- Text in the chosen language (English when missing); extra arguments go through string.format.
local function T(key: string, ...: any): string
	local s = STRINGS[language][key] or STRINGS.en[key] or key
	if select("#", ...) > 0 then
		return string.format(s, ...)
	end
	return s
end

-- ---------------------------------------------------------------------------
-- Helpers

local clock = 0.0

local function log(text: string)
	vise.log(LOG .. text)
end

local warned: { [string]: boolean } = {}
local function call(name: string, sig: string, ...: any): (boolean, any)
	local ok, a = pcall(vise.native.call, name, sig, ...)
	if not ok then
		if not warned[name] then
			warned[name] = true
			log(name .. " failed: " .. tostring(a))
		end
		return false, nil
	end
	return true, a
end

-- The game returns the joaat hash of its language code.
local function resolve_language()
	language = if STRINGS[settings.language] then settings.language else "en"
	if settings.language == "auto" then
		local ok, id = call("LOCALIZATION::GET_CURRENT_LANGUAGE", "->u32")
		for code in STRINGS do
			if ok and id == vise.joaat(code) then
				language = code
			end
		end
	end
end

-- Short message, drawn by draw_notice: green dot = done, grey dot = not possible.
local notice_text, notice_good, notice_until = "", false, -1
local function notice(body: string, good: boolean?, seconds: number?)
	notice_text, notice_good, notice_until = body, good == true, clock + (seconds or 3)
end

local function step_in(list: { any }, current: any, dir: number): any
	for i, v in ipairs(list) do
		if v == current then
			return list[(i - 1 + dir) % #list + 1]
		end
	end
	return list[1]
end

local function on_off(v: boolean): string
	return if v then T("on") else T("off")
end

-- ---------------------------------------------------------------------------
-- Game state

type Meter = {
	valid: boolean,
	value: number,
	fill: number,
	name: string,
	icon: string,
	rgb: { number },
	locked: boolean,
	label: string,
	shown_until: number,
	flash: number,
	flash_until: number,
}

local function new_meter(): Meter
	return {
		valid = false, value = 0, fill = 0, name = "", icon = "", rgb = { 1, 1, 1 }, locked = false,
		label = "", shown_until = -1, flash = 0, flash_until = -1,
	}
end

local profile = new_meter()
local partner = new_meter() -- the other character's profile (optional on the HUD)
local relationship = new_meter()

local function note_change(m: Meter, old: number?, new: number)
	if old == nil or math.abs(new - old) < 0.05 then
		return
	end
	m.shown_until = clock + CONFIG.on_change_seconds
	m.flash = if new > old then 1 else -1
	m.flash_until = clock + 1.2
end

local JASON = vise.joaat("jason")
local LUCIA = vise.joaat("lucia")
local CHAR_KEY = { [JASON] = "jason", [LUCIA] = "lucia" }
local CHAR_NAME = { [JASON] = "Jason", [LUCIA] = "Lucia" }

local function screen_black(): boolean
	local ok1, faded = call(SCREEN_FADED_OUT, "->b")
	local ok2, loading = call(LOADING_SCREEN, "->b")
	return (ok1 and faded == true) or (ok2 and loading == true)
end

local function player_ready(): boolean
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or type(ped) ~= "string" or not vise.native.handle_valid(ped) then
		return false
	end
	local ok_e, exists = call("ENTITY::DOES_ENTITY_EXIST", "h->b", ped)
	return ok_e and exists == true
end

local function current_character(): number?
	local ok, c = call(CURRENT_CHARACTER, "->u32")
	if ok and (c == JASON or c == LUCIA) then
		return c
	end
	return nil
end

-- Set on the regular check; the profile and relationship natives run only while true.
local game_ready = false
local current_char: number? = nil

-- ---------------------------------------------------------------------------
-- Criminal profile: read, edit, lock

-- Last values read from the game, per character.
local prof_seen: { [number]: { score: number, breaks: number } } = {}

local function prof_key(hash: number, what: string): string
	return "prof_" .. what .. "_" .. CHAR_KEY[hash]
end

local function read_prof(hash: number): (number?, number?)
	local ok, s = call(GET_SCORE, "u32->f32", hash)
	if not ok or type(s) ~= "number" or s ~= s then
		return nil, nil
	end
	local okb, b = call(GET_BREAKS, "u32->i32", hash)
	local breaks = if okb and type(b) == "number" then b else 0
	prof_seen[hash] = { score = s, breaks = breaks }
	return s, breaks
end

local function write_prof(hash: number, score: number?, breaks: number?)
	if score ~= nil then
		call(SET_SCORE, "u32,f32->", hash, score)
	end
	if breaks ~= nil then
		call(SET_BREAKS, "u32,i32->", hash, breaks)
	end
	read_prof(hash)
end

-- Holds a locked profile: written back right after the game changes it (Honor Editor's way).
local prof_fails: { [number]: number } = {}

local function hold_profile(hash: number)
	if not settings[prof_key(hash, "lock")] or (prof_fails[hash] or 0) >= CONFIG.lock_retries then
		return
	end
	local want_s = settings[prof_key(hash, "score")]
	local want_b = settings[prof_key(hash, "breaks")]
	local s, b = read_prof(hash)
	if s == nil then
		return
	end
	if math.abs(s - want_s) > 0.001 or b ~= want_b then
		write_prof(hash, want_s, want_b)
		local after = prof_seen[hash]
		if after ~= nil and math.abs(after.score - want_s) <= 0.001 then
			prof_fails[hash] = 0
		else
			prof_fails[hash] = (prof_fails[hash] or 0) + 1
			if prof_fails[hash] >= CONFIG.lock_retries then
				log(CHAR_KEY[hash] .. ": the game does not keep the locked profile; left alone until edited")
			end
		end
	end
end

local function update_profile_meter(hash: number, m: Meter)
	local seen = prof_seen[hash]
	if seen == nil then
		m.valid = false
		return
	end
	local s, b = seen.score, seen.breaks
	local _, l = call(GET_LEVEL, "u32->i32", hash)
	local lvl = PROFILE_LEVELS[l] or PROFILE_LEVELS[profile_level_of(s)]
	note_change(m, if m.valid and m.label == CHAR_NAME[hash] then m.value else nil, s)
	m.valid = true
	m.value = s
	m.fill = math.clamp((s - SCORE_MIN) / (SCORE_MAX - SCORE_MIN), 0, 1)
	m.name = lvl.name
	m.icon = lvl.icon
	m.rgb = lvl.rgb
	if b >= 1 then
		m.icon = "profile-warning-" .. tostring(math.min(b, 3))
		if b >= 3 then
			m.name = "lvl_irredeemable"
			m.rgb = { 0.85, 0.25, 0.25 }
		end
	end
	m.locked = settings[prof_key(hash, "lock")] == true
	m.label = CHAR_NAME[hash]
end

-- ---------------------------------------------------------------------------
-- Relationship: read, edit, lock (never against the story's own lock or in a mission)

local rel_seen: number? = nil
local rel_note = "" -- "", "mission" or "story": why the relationship cannot be changed now

local function in_mission(): boolean
	local gameui = (vise :: any).gameui
	if gameui == nil or type(gameui.mission_flag) ~= "function" then
		return false
	end
	local ok, flag = pcall(gameui.mission_flag)
	return ok and flag ~= false
end

local function rel_blocked(): string
	if in_mission() then
		return "mission"
	end
	local ok1, a = call(REL_LOCKED, "->b")
	local ok2, b = call(REL_SUPPRESSED, "->b")
	if (ok1 and a == true) or (ok2 and b == true) then
		return "story"
	end
	return ""
end

local function read_rel(): number?
	local ok, v = call(REL_GET, "->f32")
	if not ok or type(v) ~= "number" or v ~= v or v < 0 or v > 100 then
		return nil
	end
	rel_seen = v
	return v
end

-- Sets the score; when the game's range stops it, relaxes only the edge in the way (Love Lock's way).
local function write_rel(score: number)
	score = math.clamp(math.round(score), 0, 100)
	call(REL_SET, "i32,u32->", score, 0)
	local after = read_rel()
	if after ~= nil and math.abs(after - score) > 0.5 then
		local side = if after > score then "LOWER_BOUND" else "UPPER_BOUND"
		call("PLAYER::_SET_RELATIONSHIP_VALUE_" .. side, "i32->", score)
		call(REL_SET, "i32,u32->", score, 0)
		call("PLAYER::_CLEAR_RELATIONSHIP_VALUE_" .. side, "->")
		after = read_rel()
	end
	if after ~= nil then
		call(REL_SET_STATE, "i32->", rel_state_of(after))
	end
end

local function hold_relationship()
	rel_note = rel_blocked()
	if not settings.rel_lock or rel_note ~= "" then
		return
	end
	local v = read_rel()
	if v == nil then
		return
	end
	local want = settings.rel_score
	local ok_s, st = call(REL_STATE, "->i32")
	if math.abs(v - want) >= 0.5 or (ok_s and st ~= rel_state_of(want)) then
		write_rel(want)
	end
end

local function update_rel_meter()
	local v = read_rel()
	if v == nil then
		relationship.valid = false
		return
	end
	local ok_s, st = call(REL_STATE, "->i32")
	local state = if ok_s and type(st) == "number" and st >= 0 and st <= 3 then st else rel_state_of(v)
	local lvl = REL_LEVELS[state + 1]
	note_change(relationship, if relationship.valid then relationship.value else nil, v)
	relationship.valid = true
	relationship.value = v
	relationship.fill = math.clamp(v / 100, 0, 1)
	relationship.name = lvl.name
	relationship.icon = lvl.icon
	relationship.rgb = CONFIG.relationship_bar
	relationship.locked = settings.rel_lock == true
end

-- ---------------------------------------------------------------------------
-- Menu model: sections with lines; change(dir) runs on the tick (natives allowed)

local edit_char: number? = nil -- the character the profile lines edit (default: current)

local function edit_target(): number
	return edit_char or current_char or JASON
end

local function need_game(): boolean
	if not game_ready then
		notice(T("need_game"))
		return false
	end
	return true
end

local function prof_now(hash: number): (number, number)
	local seen = prof_seen[hash]
	if settings[prof_key(hash, "lock")] then
		return settings[prof_key(hash, "score")], settings[prof_key(hash, "breaks")]
	end
	if seen ~= nil then
		return seen.score, seen.breaks
	end
	return 0, 0
end

local function save_prof_backup(hash: number)
	local key = "backup_score_" .. CHAR_KEY[hash]
	local seen = prof_seen[hash]
	if settings[key] == NONE and seen ~= nil then
		set_setting(key, math.round(seen.score * 10) / 10)
		set_setting("backup_breaks_" .. CHAR_KEY[hash], seen.breaks)
		log(CHAR_KEY[hash] .. ": game value saved " .. settings[key] .. "/" .. seen.breaks)
	end
end

-- Writes a new profile value (and keeps it as the locked value when locked).
local function edit_prof(hash: number, score: number?, breaks: number?)
	if not need_game() then
		return
	end
	save_prof_backup(hash)
	local cur_s, cur_b = prof_now(hash)
	local s = if score ~= nil then math.clamp(math.round(score), SCORE_MIN, SCORE_MAX) else cur_s
	local b = if breaks ~= nil then math.clamp(breaks, 0, 3) else cur_b
	if settings[prof_key(hash, "lock")] then
		set_setting(prof_key(hash, "score"), s)
		set_setting(prof_key(hash, "breaks"), b)
		prof_fails[hash] = 0
	end
	write_prof(hash, s, b)
end

local function rel_now(): number
	if settings.rel_lock then
		return settings.rel_score
	end
	return rel_seen or settings.rel_score
end

local function edit_rel(score: number)
	if not need_game() then
		return
	end
	local blocked = rel_blocked()
	if blocked ~= "" then
		notice(if blocked == "mission" then T("rel_in_mission") else T("rel_story_lock"))
		return
	end
	score = math.clamp(math.round(score), 0, 100)
	if settings.backup_rel == NONE and rel_seen ~= nil then
		set_setting("backup_rel", math.round(rel_seen))
		log("relationship: game value saved " .. settings.backup_rel)
	end
	if settings.rel_lock then
		set_setting("rel_score", score)
	end
	write_rel(score)
end

local function nearest_preset(score: number, breaks: number): number
	if breaks >= 3 then
		return 5
	end
	local lvl = profile_level_of(score)
	return if lvl == 7 then 1 elseif lvl == 5 then 2 elseif lvl == 4 then 3 else 4
end

local function break_name(b: number?): string
	if b == nil then
		return "?"
	end
	return T("breaks_" .. tostring(math.clamp(b, 0, 3)))
end

type Line = {
	id: string,
	header: string?, -- text key of a section title
	label: string?, -- text key of the line's name
	value: (() -> string)?,
	change: ((dir: number, fast: boolean) -> ())?,
	locked: (() -> boolean)?,
	repeats: boolean?,
}

local capture_from: number? = nil -- waiting for a new menu key since then

local LINES: { Line } = {
	{ id = "h_profile", header = "sec_profile" },
	{
		id = "prof_char", label = "character",
		value = function()
			local t = edit_target()
			return CHAR_NAME[t] .. (if t == current_char then " " .. T("active") else "")
		end,
		change = function()
			edit_char = if edit_target() == JASON then LUCIA else JASON
		end,
	},
	{
		id = "prof_level", label = "level",
		-- "As game" (no lock, the game decides; back to the saved game value if there is one),
		-- or a level the script then holds (the old scripts' choices).
		value = function()
			local t = edit_target()
			local s, b = prof_now(t)
			local name = T(PROFILE_PRESETS[nearest_preset(s, b)].name)
			if not settings[prof_key(t, "lock")] then
				return T("as_game", name)
			end
			return name
		end,
		change = function(dir)
			local t = edit_target()
			if not need_game() then
				return
			end
			local s, b = prof_now(t)
			local cur = if settings[prof_key(t, "lock")] then nearest_preset(s, b) else 0
			local idx = (cur + dir) % (#PROFILE_PRESETS + 1)
			if idx == 0 then
				set_setting(prof_key(t, "lock"), false)
				local k = CHAR_KEY[t]
				if settings["backup_score_" .. k] ~= NONE then
					write_prof(t, settings["backup_score_" .. k], settings["backup_breaks_" .. k])
					set_setting("backup_score_" .. k, NONE)
				end
				return
			end
			local preset = PROFILE_PRESETS[idx]
			save_prof_backup(t)
			set_setting(prof_key(t, "lock"), true)
			edit_prof(t, preset.score, preset.breaks)
		end,
	},
	{
		id = "prof_score", label = "value", repeats = true,
		value = function()
			local s = prof_now(edit_target())
			return T("range", math.round(s), SCORE_MIN, SCORE_MAX)
		end,
		change = function(dir, fast)
			local t = edit_target()
			local s = prof_now(t)
			edit_prof(t, s + dir * (if fast then 2 else 1), nil)
		end,
	},
	{
		id = "prof_breaks", label = "breaks",
		value = function()
			local _, b = prof_now(edit_target())
			return break_name(b)
		end,
		change = function(dir)
			local t = edit_target()
			local _, b = prof_now(t)
			edit_prof(t, nil, (b + dir) % 4)
		end,
	},
	{
		id = "prof_lock", label = "lock",
		value = function()
			return on_off(settings[prof_key(edit_target(), "lock")] == true)
		end,
		locked = function()
			return settings[prof_key(edit_target(), "lock")] == true
		end,
		change = function()
			local t = edit_target()
			local key = prof_key(t, "lock")
			if not settings[key] then
				if not need_game() then
					return
				end
				save_prof_backup(t)
				local s, b = prof_now(t)
				set_setting(prof_key(t, "score"), math.round(s))
				set_setting(prof_key(t, "breaks"), b)
				prof_fails[t] = 0
			end
			set_setting(key, not settings[key])
		end,
	},
	{
		id = "show_partner", label = "partner",
		value = function()
			return on_off(settings.show_partner)
		end,
		change = function()
			set_setting("show_partner", not settings.show_partner)
		end,
	},
	{
		id = "show_profile", label = "display",
		value = function()
			return T("show_" .. settings.show_profile)
		end,
		change = function(dir)
			set_setting("show_profile", step_in(SHOW_MODES, settings.show_profile, dir))
		end,
	},
	{
		id = "prof_restore", label = "game_value",
		value = function()
			local k = CHAR_KEY[edit_target()]
			local sv = settings["backup_score_" .. k]
			if sv == NONE then
				return T("not_saved")
			end
			return T("restore", string.format("%d, %s", math.round(sv), break_name(settings["backup_breaks_" .. k])))
		end,
		change = function()
			local t = edit_target()
			local k = CHAR_KEY[t]
			local sv = settings["backup_score_" .. k]
			if sv == NONE then
				notice(T("no_game_value"))
				return
			end
			if not need_game() then
				return
			end
			set_setting(prof_key(t, "lock"), false)
			write_prof(t, sv, settings["backup_breaks_" .. k])
			set_setting("backup_score_" .. k, NONE)
			log(k .. ": game value restored")
			notice(T("profile_restored", CHAR_NAME[t]), true)
		end,
	},
	{ id = "h_rel", header = "sec_relationship" },
	{
		id = "rel_level", label = "level",
		value = function()
			local v = rel_now()
			local name = string.format("%d  %s", rel_state_of(v) + 1, T(REL_LEVELS[rel_state_of(v) + 1].name))
			if not settings.rel_lock then
				return T("as_game", name)
			end
			return name
		end,
		change = function(dir)
			if not need_game() then
				return
			end
			local cur = if settings.rel_lock then rel_state_of(rel_now()) + 1 else 0
			local idx = (cur + dir) % 5
			if idx == 0 then
				set_setting("rel_lock", false)
				if settings.backup_rel ~= NONE and rel_blocked() == "" then
					write_rel(settings.backup_rel)
					set_setting("backup_rel", NONE)
				end
				return
			end
			if rel_blocked() ~= "" then
				edit_rel(REL_LEVELS[idx].score) -- only says why it is not possible
				return
			end
			if settings.backup_rel == NONE and rel_seen ~= nil then
				set_setting("backup_rel", math.round(rel_seen))
			end
			set_setting("rel_lock", true)
			edit_rel(REL_LEVELS[idx].score)
		end,
	},
	{
		id = "rel_score", label = "value", repeats = true,
		value = function()
			return T("range", math.round(rel_now()), 0, 100)
		end,
		change = function(dir, fast)
			edit_rel(rel_now() + dir * (if fast then 2 else 1))
		end,
	},
	{
		id = "rel_lock", label = "lock",
		value = function()
			return on_off(settings.rel_lock == true)
		end,
		locked = function()
			return settings.rel_lock == true
		end,
		change = function()
			if not settings.rel_lock then
				if not need_game() then
					return
				end
				if settings.backup_rel == NONE and rel_seen ~= nil then
					set_setting("backup_rel", math.round(rel_seen))
				end
				set_setting("rel_score", math.round(rel_seen or settings.rel_score))
			end
			set_setting("rel_lock", not settings.rel_lock)
		end,
	},
	{
		id = "show_relationship", label = "display",
		value = function()
			return T("show_" .. settings.show_relationship)
		end,
		change = function(dir)
			set_setting("show_relationship", step_in(SHOW_MODES, settings.show_relationship, dir))
		end,
	},
	{
		id = "rel_restore", label = "game_value",
		value = function()
			if settings.backup_rel == NONE then
				return T("not_saved")
			end
			return T("restore", tostring(settings.backup_rel))
		end,
		change = function()
			if settings.backup_rel == NONE then
				notice(T("no_game_value"))
				return
			end
			local blocked = rel_blocked()
			if not need_game() or blocked ~= "" then
				if blocked ~= "" then
					notice(T("not_now", T("note_" .. blocked)))
				end
				return
			end
			set_setting("rel_lock", false)
			write_rel(settings.backup_rel)
			set_setting("backup_rel", NONE)
			log("relationship: game value restored")
			notice(T("relationship_restored"), true)
		end,
	},
	{ id = "h_display", header = "sec_display" },
	{
		id = "position", label = "position",
		value = function()
			return T("pos_" .. settings.position)
		end,
		change = function(dir)
			set_setting("position", step_in(POSITIONS, settings.position, dir))
		end,
	},
	{
		id = "menu_size", label = "menu_size",
		value = function()
			return T("size_" .. settings.menu_size)
		end,
		change = function(dir)
			set_setting("menu_size", step_in(SIZES, settings.menu_size, dir))
		end,
	},
	{
		id = "size", label = "hud_size",
		value = function()
			return T("size_" .. settings.size)
		end,
		change = function(dir)
			set_setting("size", step_in(SIZES, settings.size, dir))
		end,
	},
	{
		id = "language", label = "language",
		value = function()
			return if settings.language == "auto" then "Auto (" .. LANGUAGE_NAMES[language] .. ")"
				else LANGUAGE_NAMES[settings.language]
		end,
		change = function(dir)
			set_setting("language", step_in(LANGUAGES, settings.language, dir))
			resolve_language()
		end,
	},
	{
		id = "menu_key", label = "menu_key",
		value = function()
			return menu_key
		end,
		change = function()
			capture_from = clock
			notice(T("press"), true, 6)
		end,
	},
}

local LINE_BY_ID: { [string]: Line } = {}
for _, line in LINES do
	LINE_BY_ID[line.id] = line
end

-- Changes queued by the menu and the F4 page, run on the tick.
local queued: { { id: string, dir: number, fast: boolean } } = {}

-- ---------------------------------------------------------------------------
-- F4 page: one entry per line; a click steps it forward

local bridge: any = nil
local page: any = nil

local function f4_label(line: Line): string
	local section = if string.sub(line.id, 1, 4) == "prof" or line.id == "show_profile" then T("f4_profile")
		elseif string.sub(line.id, 1, 3) == "rel" or line.id == "show_relationship" then T("f4_relationship")
		else T("f4_hud")
	return section .. " · " .. T(line.label or "") .. ": " .. (if line.value then line.value() else "")
end

local function refresh_f4()
	if page == nil then
		return
	end
	for _, line in LINES do
		if line.header == nil then
			pcall(page.set_label, page, line.id, f4_label(line))
		end
	end
end

local function build_f4()
	local ok, err = pcall(function()
		bridge = require("menu_bridge").new()
		page = bridge:add_menu("status_hud", "Status HUD", T("f4_description", menu_key))
		for _, line in LINES do
			if line.header == nil then
				local id = line.id
				page:add_action(id, f4_label(line), T("f4_action", menu_key), function()
					table.insert(queued, { id = id, dir = 1, fast = false })
				end)
			end
		end
		bridge:sync(true)
	end)
	if not ok then
		bridge, page = nil, nil
		log("no VISE Menu page: " .. tostring(err))
	end
end

-- ---------------------------------------------------------------------------
-- Menu input

local menu_open = false
local menu_row = 2 -- first line that is not a header

local VK = {
	UP = 0x26, DOWN = 0x28, LEFT = 0x25, RIGHT = 0x27, PAGEUP = 0x21, PAGEDOWN = 0x22,
	MENU = KEY_CODES[menu_key], ENTER = 0x0D, BACKSPACE = 0x08, ESC = 0x1B,
}
local PAD = { "DPAD_UP", "DPAD_DOWN", "DPAD_LEFT", "DPAD_RIGHT" }
local key_was: { [any]: boolean } = {}

local function is_down(key: any): boolean
	local ok, down
	if type(key) == "number" then
		ok, down = pcall(vise.input.is_key_down, key)
	else
		-- Pad buttons ("DPAD_UP" ...): the pad the game reads, through vise.input.pad_is_down.
		ok, down = pcall((vise.input :: any).pad_is_down, key)
	end
	return ok and down == true
end

local function pressed(key: any): boolean
	local down = is_down(key)
	local was = key_was[key] == true
	key_was[key] = down
	return down and not was
end

local function any_menu_key_down(): boolean
	for _, vk in VK do
		if is_down(vk) then
			return true
		end
	end
	for _, k in PAD do
		if is_down(k) then
			return true
		end
	end
	return false
end

local function move_row(dir: number)
	local row = menu_row
	repeat
		row = (row - 1 + dir) % #LINES + 1
	until LINES[row].header == nil
	menu_row = row
end

-- Hold Left / Right on a value line: repeats after CONFIG.hold_delay, faster after CONFIG.hold_fast_after.
local hold_dir = 0
local hold_s = 0.0
local hold_next = 0.0

-- Takes the next key as the new menu key; stops after 6 s or with Esc.
local function capture(since: number)
	if clock - since < 0.3 then
		return
	end
	if clock - since > 6 or is_down(VK.ESC) then
		capture_from = nil
		key_was[VK.ESC] = true
		notice(T("key_kept"))
		return
	end
	for name, code in KEY_CODES do
		if is_down(code) then
			capture_from = nil
			menu_key, VK.MENU = name, code
			key_was[code] = true
			remember("menu_key", { key = name, default = CONFIG.menu_key })
			log("menu key " .. name)
			notice(T("key_set", name), true)
			refresh_f4()
			return
		end
	end
end

local function menu_input(step: number)
	if capture_from ~= nil then
		capture(capture_from)
		return
	end
	local toggle = pressed(VK.MENU)
	local esc, back = pressed(VK.ESC), pressed(VK.BACKSPACE)
	local up = pressed(VK.UP) or pressed(VK.PAGEUP) or pressed("DPAD_UP")
	local down = pressed(VK.DOWN) or pressed(VK.PAGEDOWN) or pressed("DPAD_DOWN")
	local left = pressed(VK.LEFT) or pressed("DPAD_LEFT")
	local right = pressed(VK.RIGHT) or pressed("DPAD_RIGHT")
	local enter = pressed(VK.ENTER)
	if not menu_open then
		if toggle then
			menu_open = true
			edit_char = nil
		end
		return
	end
	if toggle or esc or back then
		menu_open = false
		hold_dir = 0
		return
	end
	if up then
		move_row(-1)
	elseif down then
		move_row(1)
	end
	local line = LINES[menu_row]
	if left or right or enter then
		local dir = if left then -1 else 1
		table.insert(queued, { id = line.id, dir = dir, fast = false })
		hold_dir, hold_s, hold_next = if enter then 0 else dir, 0, CONFIG.hold_delay
		return
	end
	-- Repeat while held.
	if hold_dir ~= 0 and line.repeats then
		local still = if hold_dir < 0 then (is_down(VK.LEFT) or is_down("DPAD_LEFT"))
			else (is_down(VK.RIGHT) or is_down("DPAD_RIGHT"))
		if not still then
			hold_dir = 0
			return
		end
		hold_s += step
		if hold_s >= hold_next then
			local fast = hold_s > CONFIG.hold_fast_after
			hold_next = hold_s + (if fast then CONFIG.hold_fast_repeat else CONFIG.hold_repeat)
			table.insert(queued, { id = line.id, dir = hold_dir, fast = fast })
		end
	end
end

local function run_queued()
	if #queued == 0 then
		return
	end
	local list = queued
	queued = {}
	for _, q in list do
		local line = LINE_BY_ID[q.id]
		if line ~= nil and line.change ~= nil then
			local ok, err = pcall(line.change, q.dir, q.fast)
			if not ok then
				log(q.id .. " failed: " .. tostring(err))
			end
		end
	end
	-- Show the new values right away.
	if game_ready and current_char ~= nil then
		update_profile_meter(current_char, profile)
		update_profile_meter(if current_char == JASON then LUCIA else JASON, partner)
		update_rel_meter()
	end
	refresh_f4()
	local last = list[#list]
	local line = LINE_BY_ID[last.id]
	if line ~= nil and line.value ~= nil and not LINES[menu_row].repeats then
		log(last.id .. " = " .. line.value())
	end
end

-- ---------------------------------------------------------------------------
-- The menu keys' game actions off while the menu is open

-- The game actions behind each menu key (Windows virtual-key code -> control hashes,
-- joaat("INPUT_" .. name)). Built 16-12-2026 from one set of keyboard bindings (truekeys);
-- if it gets in the way of yours, set CONFIG.block_menu_keys = false.
-- Only keys held right now (or let go less than 0.4 s ago, for tap actions sent on release)
-- are switched off, so a tick costs a few native calls instead of hundreds. Everything else,
-- WASD and mouse look included, keeps working in the game while the menu is open.
local KEY_BLOCK: { [number]: { number } } = {
	[0x8] = { 0xf1142fe4, 0x156f7119, 0x308588e6, 0x5b48f938, 0xb28245d7, 0xe7d49e21, 0xed3bb0ff }, -- Backspace
	[0x26] = { 0x4cf871d0, 0x59e9dc49, 0x360f061b, 0x3076e97c, 0x733901f3, 0x760a9c6f, 0xf3b879f1, 0x0dc15add, 0x6319db71, 0x125a70e5, 0x911cb09e, 0x5641487b, 0x9352939d, 0xcb73efb9, 0xb341e812, 0xabe6ca70, 0x7232bab3, 0x0a51c67e, 0x9ca97399, 0x8cffe0a1, 0x16c4fd80, 0xfd8d64a7, 0x54a852aa }, -- Up
	[0x28] = { 0x0f39b3d4, 0x548b5c3f, 0xcf8a4eca, 0x7dbcd016, 0x293bf09c, 0x84543902, 0xb1da5574, 0x05ca7c52, 0xf8480eed, 0x4403f97f, 0x29502fe5, 0x57260f88, 0x6e1f639b, 0xd1887b3f, 0x428d5f39, 0x585e942d, 0x084dff95, 0x658c5d4e, 0x63898d36, 0x78114ab3, 0x377fa74f, 0xd155cccb }, -- Down
	[0x1B] = { 0xd82e0bd2, 0x620a6c5e, 0xfa29aeaf, 0x156f7119, 0x308588e6, 0x5b48f938, 0xb28245d7, 0xe7d49e21, 0xed3bb0ff }, -- Esc
	[0x27] = { 0x9e9c0ee4, 0x953b1c10, 0xeed15f18, 0x50ba1a77, 0xc1989f95, 0x52be9169, 0x82a9b758, 0x35fe20e3, 0x83a3cd53, 0x3e7cf9a4, 0xb985aa5e, 0x5d1bfa76, 0x41e80497, 0xc870b7ed, 0xf1301666, 0xdeb34313, 0x28725e5d, 0x65f9ec5b, 0x5909b64b, 0xcd8e8a8e, 0x20190ab4, 0x4ce9b3cb, 0x6d1319be, 0x8e0362ed, 0x51b5b887, 0x619669d1, 0x5bdbe841, 0x08bd758c, 0x3f8d1351, 0x69723d06, 0xbd143fc6, 0x74906321, 0xf431d57a, 0xf742c141, 0xd8dfcab3, 0xf9780dfb, 0xf1e2852c }, -- Right
	[0x25] = { 0x3a87b2d8, 0xf19be385, 0x80f28e95, 0x540b2c5c, 0x7851fb31, 0x1af81d9e, 0x1c69712e, 0x73ae2036, 0xf2b5002a, 0xb727b129, 0xe4fba92e, 0x7d7cf35a, 0x9046260a, 0xcd5e4ff4, 0x1036a436, 0xa65ebab4, 0x9edc8d65, 0xe0d75b00, 0xad7fcc5b, 0xb67162ed, 0x1560354b, 0xc97792b7, 0xd0910414, 0x1c698089, 0x532dc05e, 0x06c089d4, 0x877f1027, 0x31dd5833, 0xcbbcb0cb, 0x31589ad1, 0xa8d423c5, 0x5bed7c91 }, -- Left
	[0x21] = { 0x51104035, 0x26e9dc00 }, -- PageUp
	[0x22] = { 0x6fed71bc, 0x8cc9cd42, 0x90fa19ab }, -- PageDown
	[0xD] = { 0xc7b5340a, 0x43dbf61f, 0x5734a944, 0xcdc4e4e9, 0x8dddc16e, 0x79767699, 0x085e9ac1 }, -- Enter
}
-- The game actions on the D-pad (the game's own pad bindings, read 16-12-2026 from
-- truekeys-bindings-dump.tsv: pad codes 3000 up, 3001 right, 3002 down, 3003 left). Switched off
-- while the D-pad moves through the menu, so it does not also blink, change the radio and so on.
local PAD_BLOCK_NAMES: { [string]: { string } } = {
	DPAD_UP = { "PHONE_RESPOND", "SCRIPT_PAD_UP", "HUD_QUICK_SELECT_TOGGLE_FLASHLIGHT", "HUD_QUICK_SELECT_AUDIO_UP",
		"GAME_MENU_UP_ALT" },
	DPAD_RIGHT = { "VEH_HEADLIGHT", "VEH_SELECT_NEXT_WEAPON", "VEH_ROOF", "VEH_GRAPPLING_HOOK", "VEH_TOGGLE_HOOK_ATTACH",
		"VEH_TRAIN_DECOUPLE", "VEH_FLY_SELECT_NEXT_WEAPON", "VEH_FLY_VERTICAL_FLIGHT_MODE", "SHOP_MENU_RIGHT",
		"GAME_MENU_INCREASE_AMOUNT", "GAME_MENU_INCREASE_SLIDER", "MAP_MENU_RIGHT", "SCRIPT_PAD_RIGHT",
		"ACTIVITY_SHOW_SCOREBOARD", "HUD_QUICK_SELECT_TRAY_RIGHT", "GAME_MENU_RIGHT_ALT", "VEH_INDICATOR_RIGHT" },
	DPAD_DOWN = { "SCRIPT_PAD_DOWN", "HUD_QUICK_SELECT_AUDIO_DOWN", "GAME_MENU_DOWN_ALT" },
	DPAD_LEFT = { "ITEM_HAND_SWAP", "VEH_NEXT_RADIO", "VEH_SHUFFLE", "VEH_TOGGLE_EXTERIOR", "VEH_DRIVE_ASSIST",
		"SHOP_MENU_LEFT", "GAME_MENU_DECREASE_AMOUNT", "GAME_MENU_DECREASE_SLIDER", "MAP_MENU_LEFT", "SCRIPT_PAD_LEFT",
		"HUD_QUICK_SELECT_TRAY_LEFT", "GAME_MENU_LEFT_ALT", "VEH_RADIO_ON_OFF", "WEAPON_HOMING_NEW_TARGET",
		"VEH_INDICATOR_LEFT" },
}
local PAD_BLOCK: { [string]: { number } } = {}
for button, names in PAD_BLOCK_NAMES do
	PAD_BLOCK[button] = {}
	for _, name in names do
		table.insert(PAD_BLOCK[button], vise.joaat("INPUT_" .. name))
	end
end

local key_recent: { [any]: number } = {}
local block_logged = false

local function disable(list: { number }): boolean
	local ok_all = true
	for _, h in list do
		if not pcall(vise.native.call, "PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, h, false) then
			ok_all = false
		end
	end
	return ok_all
end

-- Timing (CONFIG.perf_log = true logs it every 5 s; 16-12-2026: tick ~0.6 ms with the menu open).
local perf = { block = 0.0, tick = 0.0, draw = 0.0, n = 0, d = 0, since = 0.0 }
local function now_s(): number
	local ok, t = pcall(vise.time.clock)
	return if ok and type(t) == "number" then t else 0
end

local function block_controls()
	local ok_all = true
	for vk, list in (if CONFIG.block_menu_keys then KEY_BLOCK else {}) do
		local down = false
		local ok, d = pcall(vise.input.is_key_down, vk)
		down = ok and d == true
		if down then
			key_recent[vk] = clock + 0.4
		end
		if down or clock < (key_recent[vk] or -1) then
			ok_all = disable(list) and ok_all
		end
	end
	for button, list in PAD_BLOCK do
		if is_down(button) then
			key_recent[button] = clock + 0.4
		end
		if clock < (key_recent[button] or -1) then
			ok_all = disable(list) and ok_all
		end
	end
	if not block_logged then
		block_logged = true
		log("menu blocks game controls per held key: " .. (if ok_all then "ok" else "some calls failed"))
	end
end

-- ---------------------------------------------------------------------------
-- Tick

local read_timer = 0.0
local menu_sync_s = 0.0
local blocking = false
local read_now = false
local started = false

local tick_body: (number) -> () = nil :: any
vise.on_tick(function(dt: number)
	local t0 = now_s()
	tick_body(dt)
	if menu_open then
		perf.tick += now_s() - t0
		perf.n += 1
		if clock - perf.since >= 5 then
			if CONFIG.perf_log then log(string.format("perf (menu open): tick %.3f ms, of it blocking %.3f ms, menu drawing %.3f ms per frame, %d ticks / %d frames",
				perf.tick / math.max(perf.n, 1) * 1000, perf.block / math.max(perf.n, 1) * 1000,
				perf.draw / math.max(perf.d, 1) * 1000, perf.n, perf.d)) end
			perf.tick, perf.block, perf.draw, perf.n, perf.d, perf.since = 0, 0, 0, 0, 0, clock
		end
	else
		perf.n += 1
		if clock - perf.since >= 5 then
			if CONFIG.perf_log then log(string.format('perf (menu closed): %d ticks / %d frames in 5 s', perf.n, perf.d)) end
			perf.tick, perf.block, perf.draw, perf.n, perf.d, perf.since = 0, 0, 0, 0, 0, clock
		end
	end
end)
tick_body = function(dt: number)
	local step = if dt > 0 and dt < 1 then dt else 1 / 60
	clock += step
	if bridge ~= nil then
		pcall(function()
			bridge:poll()
			menu_sync_s += step
			if bridge:is_dirty() and menu_sync_s >= 0.25 then
				menu_sync_s = 0
				bridge:sync(false)
			end
		end)
	end
	menu_input(step)
	if not vise.native.available() then
		game_ready = false
		return
	end
	if not started then
		started = true
		resolve_language()
		build_f4()
	end
	-- Keep blocking after closing until the closing key is let go.
	if menu_open then
		blocking = true
	end
	if blocking then
		local recent = false
		for _, t in key_recent do
			if clock < t then
				recent = true
			end
		end
		if menu_open or any_menu_key_down() or recent then
			local t0 = now_s()
			block_controls()
			perf.block += now_s() - t0
		else
			blocking = false
		end
	end

	read_timer -= step
	read_now = read_timer <= 0
	if read_now then
		read_timer = CONFIG.read_interval
		game_ready = player_ready() and not screen_black()
		current_char = if game_ready then current_character() else nil
		game_ready = game_ready and current_char ~= nil
		if game_ready then
			read_prof(JASON)
			read_prof(LUCIA)
		end
	end
	run_queued()
	if not game_ready then
		return
	end
	hold_profile(JASON)
	hold_profile(LUCIA)
	if read_now then
		hold_relationship()
		update_profile_meter(current_char :: number, profile)
		update_profile_meter(if current_char == JASON then LUCIA else JASON, partner)
		update_rel_meter()
		refresh_f4()
	end
end

-- ---------------------------------------------------------------------------
-- Drawing

local function visible(m: Meter, mode: string): boolean
	if not m.valid or mode == "off" then
		return false
	end
	if mode == "on_change" then
		return clock < m.shown_until or menu_open
	end
	return true
end

local font_cache: { [number]: number } = {}
local font_failed: { [number]: boolean } = {}
local function font(size: number, bold: boolean?): number?
	local px = math.clamp(math.round(size), 6, 128)
	local key = px * 2 + (if bold then 1 else 0)
	local id = font_cache[key]
	if id ~= nil or font_failed[key] then
		return id
	end
	local ok, got = pcall(vise.ui.load_font, if bold then CONFIG.font_bold else CONFIG.font_regular, px)
	if ok and type(got) == "number" and got > 0 then
		font_cache[key] = got
		return got
	end
	font_failed[key] = true
	return nil
end

-- Letters vise.ui.load_font leaves out (it loads Latin only, so Cyrillic would show as "?").
-- Their pixels come from scripts/lib/status_hud_glyphs.luau (made by tools/make-glyphs.ps1 in the repository
-- from the same fonts); each letter is put into a canvas once and drawn tinted like text.
-- Loaded only when a text needs it.

-- UTF-8 lead bytes of the letters in the glyph data (Cyrillic 0xD0 / 0xD1, numero sign 0xE2).
local EXTRA_LEAD = "[\208\209\226]"

local glyph_data: any = nil
local glyph_tried = false
local function glyphs(): any
	if not glyph_tried then
		glyph_tried = true
		local ok, got = pcall(require, CONFIG.glyph_module)
		if ok and type(got) == "table" then
			glyph_data = got
		else
			log("no glyph data, Cyrillic shows as ? (" .. CONFIG.glyph_module .. ": " .. tostring(got) .. ")")
		end
	end
	return glyph_data
end

-- All letters share one canvas (VISE allows only a few canvases): a glyph atlas laid out on
-- first use, each letter's pixels written the first time it is drawn. A letter is drawn by
-- drawing the whole atlas, moved and clipped so only that letter shows.
local ATLAS_W, ATLAS_GAP = 1024, 2
local atlas: any = nil -- { id, w, h, pixels, at = { [face .. cp] = { x, y } }, done = {}, dirty }

local function atlas_get(data: any): any
	if atlas ~= nil then
		return if atlas.id ~= nil then atlas else nil
	end
	atlas = { at = {}, done = {}, dirty = false }
	-- Shelf packing, both faces in code order.
	local x, y, row_h = 0, 0, 0
	for _, face in { "r", "b" } do
		local codes = {}
		for cp in data[face] do
			table.insert(codes, cp)
		end
		table.sort(codes)
		for _, cp in codes do
			local gl = data[face][cp]
			local w, h = gl[4], gl[5]
			if w > 0 and h > 0 then
				if x + w > ATLAS_W then
					x, y, row_h = 0, y + row_h + ATLAS_GAP, 0
				end
				atlas.at[face .. cp] = { x, y }
				x += w + ATLAS_GAP
				row_h = math.max(row_h, h)
			end
		end
	end
	atlas.w, atlas.h = ATLAS_W, y + row_h
	-- A canvas left by the previous version of this script (hot reload) is given back first.
	local ok_t, old = pcall((vise :: any).hot.take, "status_hud_glyph_atlas")
	if ok_t and type(old) == "number" then
		pcall(vise.ui.canvas_destroy, old)
	end
	local ok, made = pcall(vise.ui.canvas_create, atlas.w, atlas.h)
	if not ok or type(made) ~= "number" then
		log("glyph atlas: canvas_create failed (" .. tostring(made) .. "); restart the game if it keeps failing")
		return nil
	end
	atlas.id = made
	atlas.pixels = buffer.create(atlas.w * atlas.h * 4)
	pcall((vise :: any).hot.keep, "status_hud_glyph_atlas", made)
	return atlas
end

-- Writes one letter's pixels into the atlas (once).
local function atlas_put(at: any, key: string, gl: any)
	if at.done[key] then
		return
	end
	at.done[key] = true
	local pos = at.at[key]
	if pos == nil then
		return
	end
	local w, h, hex = gl[4], gl[5], gl[6]
	local i = 1
	for row = 0, h - 1 do
		local base = ((pos[2] + row) * at.w + pos[1]) * 4
		for col = 0, w - 1 do
			local v = string.byte(hex, i) or 48
			i += 1
			if v ~= 48 then
				local level = if v >= 97 then v - 87 else v - 48 -- hex digit 0 .. 15
				-- White with the letter's alpha (RGBA8, little endian: alpha in the top byte).
				buffer.writeu32(at.pixels, base + col * 4, level * 17 * 16777216 + 16777215)
			end
		end
	end
	at.dirty = true
end

-- A string cut into runs: { text } for parts the font has, { cp = n } for one letter from the data.
local runs_cache: { [string]: { any } } = {}
local runs_count = 0
local function runs_of(str: string): { any }
	local runs = runs_cache[str]
	if runs ~= nil then
		return runs
	end
	runs = {}
	local start, pos, n = 1, 1, #str
	-- UTF-8 by hand: VISE's Luau has no utf8 library.
	while pos <= n do
		local b1 = string.byte(str, pos)
		local len = if b1 >= 0xF0 then 4 elseif b1 >= 0xE0 then 3 elseif b1 >= 0xC0 then 2 else 1
		local cp = -1
		if len == 2 then
			cp = (b1 % 32) * 64 + (string.byte(str, pos + 1) or 0) % 64
		elseif len == 3 then
			cp = (b1 % 16) * 4096 + ((string.byte(str, pos + 1) or 0) % 64) * 64 + (string.byte(str, pos + 2) or 0) % 64
		end
		if (cp >= 0x400 and cp <= 0x45F) or cp == 0x2116 then
			if pos > start then
				table.insert(runs, { text = string.sub(str, start, pos - 1) })
			end
			table.insert(runs, { cp = cp })
			start = pos + len
		end
		pos += len
	end
	if start <= n then
		table.insert(runs, { text = string.sub(str, start) })
	end
	-- Values change (numbers); keep the cache small.
	runs_count += 1
	if runs_count > 400 then
		runs_cache, runs_count = {}, 0
	end
	runs_cache[str] = runs
	return runs
end

local function text_width(str: string, size: number, bold: boolean?): number
	local f = font(size, bold)
	local data = if string.find(str, EXTRA_LEAD) ~= nil then glyphs() else nil
	if data == nil then
		return vise.ui.measure_text(str, f) or 0
	end
	local face = if bold then data.b else data.r
	local w = 0
	for _, run in runs_of(str) do
		if run.text ~= nil then
			w += vise.ui.measure_text(run.text, f) or 0
		else
			local gl = face[run.cp]
			w += if gl ~= nil then gl[1] * size else 0
		end
	end
	return w
end

local function text(x: number, y: number, str: string, size: number, r: number, g: number, b: number, a: number, bold: boolean?)
	local f = font(size, bold)
	local data = if string.find(str, EXTRA_LEAD) ~= nil then glyphs() else nil
	if data == nil then
		vise.ui.draw_text(x, y, str, r, g, b, a, f)
		return
	end
	local face_key = if bold then "b" else "r"
	local face = data[face_key]
	local k = size / data.height
	local at = atlas_get(data)
	local runs = runs_of(str)
	if at ~= nil then
		-- New letters first, then one upload.
		for _, run in runs do
			if run.cp ~= nil and face[run.cp] ~= nil then
				atlas_put(at, face_key .. run.cp, face[run.cp])
			end
		end
		if at.dirty then
			at.dirty = false
			pcall(vise.ui.canvas_update, at.id, at.pixels)
		end
	end
	for _, run in runs_of(str) do
		if run.text ~= nil then
			vise.ui.draw_text(x, y, run.text, r, g, b, a, f)
			x += vise.ui.measure_text(run.text, f) or 0
		else
			local gl = face[run.cp]
			if gl ~= nil then
				local key = face_key .. run.cp
				local pos = if at ~= nil then at.at[key] else nil
				if pos ~= nil then
					local gx, gy = x + gl[2] * k, y + gl[3] * k
					vise.ui.push_clip_rect(gx, gy, gl[4] * k, gl[5] * k)
					vise.ui.canvas_draw(at.id, gx - pos[1] * k, gy - pos[2] * k, at.w * k, at.h * k, r, g, b, a)
					vise.ui.pop_clip_rect()
				end
				x += gl[1] * size
			end
		end
	end
end

local function draw_lock(x: number, y: number, s: number, a: number)
	-- A small padlock: shackle and body.
	vise.ui.draw_rect(x + 1.5 * s, y, 6 * s, 7 * s, 0.92, 0.92, 0.96, a, 3 * s)
	vise.ui.draw_rect(x + 3 * s, y + 1.5 * s, 3 * s, 5 * s, 0.10, 0.10, 0.14, a, 1.5 * s)
	vise.ui.draw_rect(x, y + 4.5 * s, 9 * s, 7 * s, 0.92, 0.92, 0.96, a, 1.5 * s)
end

-- Width a meter needs for its texts (210 px at 1080p, wider for long level names).
local function meter_width(m: Meter, s: number, value_text: string, note: string): number
	local side = if m.locked then 14 * s elseif note ~= "" then text_width(note, 16 * s) + 8 * s else 0
	return math.max(210 * s, 40 * s + text_width(T(m.name), 17 * s, true) + 14 * s + side
		+ text_width(value_text, 16 * s) + 8 * s)
end

local function draw_meter(m: Meter, x: number, y: number, s: number, w: number, value_text: string, note: string)
	local h = 40 * s
	vise.ui.draw_rect(x, y, w, h, 0.06, 0.06, 0.09, 0.55, 7 * s)
	local icon_size = 26 * s
	local ok_img, drew = pcall(vise.ui.draw_image, CONFIG.icon_dir .. m.icon .. ".png", x + 7 * s, y + 7 * s,
		icon_size, icon_size, 1, 1, 1, 0.95)
	if not ok_img or drew ~= true then
		vise.ui.draw_rect(x + 7 * s, y + 7 * s, icon_size, icon_size, m.rgb[1], m.rgb[2], m.rgb[3], 0.9, 13 * s)
	end
	local tx = x + 40 * s
	text(tx, y + 3 * s, T(m.name), 17 * s, 0.95, 0.95, 0.97, 0.95, true)
	local vw = text_width(value_text, 16 * s)
	text(x + w - 8 * s - vw, y + 4 * s, value_text, 16 * s, 0.80, 0.80, 0.86, 0.9)
	if m.locked then
		draw_lock(x + w - 22 * s - vw, y + 6 * s, s, 0.85)
	elseif note ~= "" then
		local nw = text_width(note, 16 * s)
		text(x + w - 16 * s - vw - nw, y + 4 * s, note, 16 * s, 0.95, 0.75, 0.40, 0.85)
	end
	-- Progress bar: track, fill, a short green / red flash on a change.
	local bx, by, bw, bh = tx, y + 27 * s, w - 48 * s, 5 * s
	vise.ui.draw_rect(bx, by, bw, bh, 1, 1, 1, 0.12, bh / 2)
	local r, g, b = m.rgb[1], m.rgb[2], m.rgb[3]
	if clock < m.flash_until then
		if m.flash > 0 then
			r, g, b = 0.35, 0.90, 0.45
		else
			r, g, b = 0.95, 0.30, 0.30
		end
	end
	if m.fill > 0 then
		vise.ui.draw_rect(bx, by, math.max(bh, bw * m.fill), bh, r, g, b, 0.95, bh / 2)
	end
end

local function rel_note_text(): string
	return if rel_note == "" then "" else T("note_" .. rel_note)
end

local function draw_menu()
	local vw, vh = vise.ui.viewport_size()
	if vw <= 0 then
		return
	end
	local s = math.clamp(vh / 1080, 0.75, 2.5) * (CONFIG.menu_scale[settings.menu_size] or 1)
	local line_h, head_h = 32 * s, 40 * s
	local acc, tit = CONFIG.accent, CONFIG.title
	local help = T("help", menu_key)
	-- Width: 520 px at 1080p, wider when a language needs it.
	local w = math.max(520 * s, text_width(help, 15 * s) + 44 * s)
	local body = 0
	local values: { [number]: string } = {}
	for i, line in ipairs(LINES) do
		if line.header then
			body += head_h
		else
			body += line_h
			local value = if line.value then line.value() else ""
			if i == menu_row then
				value = "<  " .. value .. "  >"
			end
			values[i] = value
			local need = 34 * s + text_width(T(line.label or ""), 20 * s, true) + 50 * s
				+ text_width(value, 20 * s, i == menu_row) + 24 * s
			w = math.max(w, need)
		end
	end
	local h = 58 * s + body + 44 * s
	local x, y = (vw - w) / 2, math.max(10 * s, (vh - h) / 2) -- screen centre, clear of the game HUD
	vise.ui.draw_rect(x, y, w, h, 0.06, 0.06, 0.09, 0.92, 10 * s)
	vise.ui.draw_rect(x, y, 5 * s, h, acc[1], acc[2], acc[3], 0.95, 3 * s)
	text(x + 22 * s, y + 14 * s, T("menu_title"), 26 * s, tit[1], tit[2], tit[3], 1, true)
	local ly = y + 54 * s
	for i, line in ipairs(LINES) do
		if line.header then
			-- Section title with a thin rule.
			local title = T(line.header)
			text(x + 22 * s, ly + 12 * s, title, 17 * s, tit[1], tit[2], tit[3], 0.95, true)
			local tw = text_width(title, 17 * s, true)
			vise.ui.draw_rect(x + 32 * s + tw, ly + 24 * s, w - 54 * s - tw, 1.5 * s, acc[1], acc[2], acc[3], 0.35, 0)
			local note = if line.id == "h_rel" then rel_note_text() else ""
			if note ~= "" then
				local nw = text_width(note, 15 * s)
				text(x + w - 22 * s - nw, ly + 13 * s, note, 15 * s, 0.95, 0.75, 0.40, 0.9)
			end
			ly += head_h
		else
			local selected = i == menu_row
			if selected then
				vise.ui.draw_rect(x + 10 * s, ly, w - 20 * s, line_h - 3 * s, acc[1], acc[2], acc[3], 0.28, 6 * s)
			end
			local a = if selected then 1 else 0.82
			text(x + 34 * s, ly + 4 * s, T(line.label or ""), 20 * s, 0.95, 0.95, 0.97, a, selected)
			local value = values[i] or ""
			local vwid = text_width(value, 20 * s, selected)
			local vx = x + w - 24 * s - vwid
			text(vx, ly + 4 * s, value, 20 * s, 0.86, 0.86, 0.92, a, selected)
			if line.locked ~= nil and line.locked() then
				draw_lock(vx - 20 * s, ly + 8 * s, 1.3 * s, 0.9)
			end
			ly += line_h
		end
	end
	text(x + 22 * s, y + h - 36 * s, help, 15 * s, 0.7, 0.7, 0.76, 0.9)
end

-- Small dark pill at the top of the screen.
local function draw_notice()
	local left = notice_until - clock
	local vw, vh = vise.ui.viewport_size()
	if left <= 0 or vw <= 0 then
		return
	end
	local size = CONFIG.notice_size * vh / 1080
	local a = math.min(left / 0.3, 1)
	local h, dot, gap = size * 1.7, size * 0.45, size * 0.45
	local w = h + dot + gap + text_width(notice_text, size)
	local x, y = vw * CONFIG.notice_x - w / 2, vh * CONFIG.notice_y - h / 2
	vise.ui.draw_rect(x, y, w, h, 0.05, 0.07, 0.14, 0.8 * a, h / 2)
	local r, g, b = 0.55, 0.60, 0.70
	if notice_good then
		r, g, b = 0.18, 0.83, 0.75
	end
	vise.ui.draw_rect(x + h / 2, y + (h - dot) / 2, dot, dot, r, g, b, a, dot / 2)
	text(x + h / 2 + dot + gap, y + (h - size) / 2, notice_text, size, 0.95, 0.95, 1, a)
end

vise.ui.on_hud(function()
	perf.d += 1
	draw_notice()
	if menu_open then
		local t0 = now_s()
		draw_menu()
		perf.draw += now_s() - t0
	end
	if not game_ready then
		return
	end
	local list = {}
	if visible(profile, settings.show_profile) then
		table.insert(list, { m = profile, value = string.format("%s  %.0f", profile.label, profile.value), note = "" })
	end
	if settings.show_partner and visible(partner, settings.show_profile) then
		table.insert(list, { m = partner, value = string.format("%s  %.0f", partner.label, partner.value), note = "" })
	end
	if visible(relationship, settings.show_relationship) then
		table.insert(list, { m = relationship, value = string.format("%.0f", relationship.value), note = rel_note_text() })
	end
	if #list == 0 then
		return
	end
	local vw, vh = vise.ui.viewport_size()
	if vw <= 0 then
		return
	end
	local s = (CONFIG.hud_scale[settings.size] or 1) * math.clamp(vh / 1080, 0.75, 2.0)
	local w, h, gap = 0, 40 * s, 6 * s
	for _, e in list do
		w = math.max(w, meter_width(e.m, s, e.value, e.note))
	end
	local total = #list * h + (#list - 1) * gap
	local margin = 24 * s
	local x, y
	local pos = settings.position
	if pos == "bottom_left" then
		-- Above the minimap.
		x, y = margin, vh - total - 260 * s
	elseif pos == "top_right" then
		x, y = vw - w - margin, margin + 60 * s
	elseif pos == "top_left" then
		x, y = margin, margin
	elseif pos == "top_center" then
		x, y = (vw - w) / 2, margin
	else
		x, y = vw - w - margin, vh - total - 90 * s
	end
	for _, e in list do
		draw_meter(e.m, x, y, s, w, e.value, e.note)
		y += h + gap
	end
end)

log(string.format("loaded 1.0 (language %s, menu key %s, jason lock %s %d/%d, lucia lock %s %d/%d, relationship lock %s %d)",
	settings.language, menu_key,
	tostring(settings.prof_lock_jason), settings.prof_score_jason, settings.prof_breaks_jason,
	tostring(settings.prof_lock_lucia), settings.prof_score_lucia, settings.prof_breaks_lucia,
	tostring(settings.rel_lock), settings.rel_score))
