--[[
  GuildCraft – Core.lua
  Guild craftolók keresője (WoW: Forever 1.60.1 / build 71037)

  Feladata:
    * magyar szövegek (GC.L)
    * eseménykezelő, segédfüggvények
    * SavedVariables (GuildCraftDB) kezelése
    * szakmák és receptek beolvasása (C_TradeSkillUI)
    * új recept automatikus rögzítése (NEW_RECIPE_LEARNED)
    * Guild névsor (online állapot) és keresési logika

  Minden API-hívás védett (pcall / nil-ellenőrzés), hogy egy eltérő
  szignatúra a 71037-es buildben ne okozzon Lua hibát.
]]

local ADDON_NAME, GC = ...
_G.GuildCraft = GC

GC.PREFIX  = "GCRAFT"

-- A verziót a packager írja a .toc-ba a kiadás tagjéből ("v1.2.3"); csomagolatlan
-- munkapéldányban a helyőrző marad, ilyenkor "dev". Csak megjelenítésre szolgál,
-- a protokollban nem utazik.
do
  local v = C_AddOns and C_AddOns.GetAddOnMetadata
            and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")
  if type(v) == "string" and string.sub(v, 1, 1) == "v" then v = string.sub(v, 2) end
  if type(v) ~= "string" or v == "" or string.find(v, "@", 1, true) then v = "dev" end
  GC.VERSION = v
end

------------------------------------------------------------------------
-- Magyar szövegek
------------------------------------------------------------------------
local L = {}
GC.L = L

L.TITLE            = "GuildCraft"
L.SUBTITLE         = "Guild craftolók keresője"
L.ALL              = "Összes"
L.PROF_LABEL       = "Szakma: %s"
L.SEARCH_HINT      = "Keresés recept vagy crafter neve szerint…"
L.SYNC             = "Szinkron"
L.OFFLINE_SHOWN     = "Offline: mutatva"
L.OFFLINE_HIDDEN    = "Offline: rejtve"
L.OFFLINE_TIP       = "Az offline crafterek elrejtése / megjelenítése a listában."
L.SYNC_TIP         = "Szakmák és receptek kérése a Guild tagjaitól."
L.SYNC_SENT        = "Szinkron kérés elküldve a Guildnek."
L.SYNC_WAIT        = "Kérlek várj még %d másodpercet az újabb szinkron előtt."
L.NOT_IN_GUILD     = "Nem vagy Guild tag, a szinkron nem elérhető."
L.ONLINE_HEADER    = "●  ONLINE CRAFTEREK (%d)"
L.OFFLINE_HEADER   = "Offline crafterek (%d)"
L.NO_RESULTS       = "Nincs találat a megadott szűrőkre."
L.NO_DATA_HINT     = "Még nincs adat – nyisd meg a szakmaablakod a beolvasáshoz."
L.WHISPER          = "Whisper"
L.WHISPER_TIP      = "Megnyitja a csevegőt egy előre kitöltött üzenettel."
L.MATCHES          = "Találatok: %s"
L.MORE             = "(+%d további)"
L.KNOWN            = "Ismert receptek: %d"
L.YOU              = " (Te)"
L.AFK              = " (Távol)"
L.DND              = " (Elfoglalt)"
L.SELECT_CRAFTER   = "Válassz egy craftolót"
L.SELECT_HINT      = "Kattints egy névre a bal oldali listában."
L.RECIPES_OF       = "Receptek – %s"
L.RECIPES_HINT     = "Kattints a whisperhez (item link az üzenetben)"
L.RECIPES_OFFLINE  = "Jelenleg offline – most nem tudsz neki whispert küldeni."
L.RECIPES_EMPTY    = "Nincs megjeleníthető recept."
L.RECIPES_COUNT    = "%d recept"
L.STATUS           = "Craftolók: %d   ·   Online: %d"
L.RECIPE_N         = "Ismeretlen recept #%d"
L.UNKNOWN_PROF     = "Ismeretlen szakma"
L.CLOSE            = "Bezárás"
L.CLICK_SELECT     = "Kattints a receptek megtekintéséhez."

L.SEARCH_HINT_HOME = "Keresés receptek között…"
L.SEARCH_HINT_PROF = "Keresés: %s receptek között…"
L.BACK             = "< Vissza"
L.TILE_SUB         = "%d recept  ·  %d online"
L.TILE_SUB_ONLINE  = "%d elérhető recept  ·  %d online"
L.LIST_HEADER      = "%s  ·  %d recept"
L.ALL_PROFS        = "Összes szakma"
L.RIGHT_SUB        = "%s  ·  %d crafter  ·  %d online"
L.PICK_RECIPE      = "Válassz egy receptet a bal oldali listából."
L.NO_CRAFTER       = "Ehhez a recepthez nincs megjeleníthető crafter."
L.STATE_OFFLINE    = "Offline"
L.STATE_YOU        = "Te"
L.GUILD_LOADING    = "A Guild adatai betöltés alatt…"
L.ONLINE_COUNT     = "●  %d online"
L.NO_ONLINE        = "Nincs online"
L.EMPTY_PROF       = "Ehhez a szakmához még senki nem olvasta be a recepteket."
L.GUILD_DB         = "Guild: %s"
L.HOME_HINT        = "Válassz egy szakmát, vagy keress egy receptre."
L.SCAN_START       = "Szakmák beolvasása…"
L.SCAN_DONE        = "Szakmák beolvasása kész."
L.SCAN_COMBAT      = "Harc közben nem olvashatók be a szakmák."
L.SCAN_NOAPI       = "Ezen a klienseren a szakmák automatikus megnyitása nem működik – nyisd meg őket kézzel."
L.SCAN_NONE        = "Nem találtam beolvasható szakmát."
L.SCAN_TIMEOUT     = "A(z) %s automatikus megnyitása nem sikerült – használd a Beolvasás gombot."
L.SCAN_BLOCKED     = "A kliens nem engedi az automatikus szakmanyitást – használd az ablak alján a Beolvasás gombot (szakmánként egy kattintás)."
L.SCAN_STEP        = "%s beolvasva (%d/%d)."
L.SCAN_STEP_MORE   = "Kattints újra a Beolvasás gombra a következő szakmához."
L.SCAN_STEP_FAIL   = "A(z) %s megnyitása nem sikerült."
L.SCAN_ALL_DONE    = "Minden szakmád be van olvasva. Újabb kattintásra új kör indul."
L.SCAN_USE_BUTTON  = "Használd a Beolvasás gombot, vagy a minitérkép ikon jobb kattintását (kattintásonként egy szakma)."
L.SCAN_BTN         = "Beolvasás"
L.SCAN_TIP         = "Szakmánként egy kattintás: megnyitja és beolvassa a szakmát (az ablak nem látszik)."
L.WHISPER_RECIPE   = "/w %s Szia, tudnál nekem csinálni %s ilyet?"
L.WHISPER_GENERIC  = "/w %s Szia! Szeretnék tőled craftoltatni valamit, ráérsz?"
L.WHISPER_SELF     = "Magadnak nem tudsz whispert küldeni."
L.WHISPER_OFFLINE  = "%s jelenleg offline, nem tudsz neki whispert küldeni."

L.PROF_DROPPED     = "A(z) %s szakmát már nem tanulod, eltávolítottam a listádból és értesítettem a Guildet."

L.CAT_OTHER        = "Egyéb"
L.CRAFTERS_HEAD    = "%s  ·  %d online crafter"
L.CRAFTERS_HINT    = "Kattints egy crafterre a receptjeihez. Receptre keresni a fenti mezővel lehet."
L.CRAFTERS_NONE    = "Jelenleg nincs online crafter ehhez a szakmához."
L.CRAFTERS_OFFLINE = "(%d crafter jelenleg offline)"
L.CRAFTERS_HEAD_OWN = "  ·  %d saját karakter"
L.CRAFTERS_HEAD_OFF = "  ·  %d offline"
L.CRAFTERS_NONE_ALL = "Ehhez a szakmához még nincs crafter az adatbázisban."
L.CRAFTERS_HINT_OFF = "Kattints egy crafterre a receptjeihez. Offline crafternek nem tudsz whispert küldeni."
L.TILE_LEVEL       = "Szint: %d/%d"
L.TILE_LEVEL_UNK   = "Szint: ismeretlen"
L.TILE_RECIPES     = "%d recept"
L.TILE_RECIPES_OFF = "%d recept  ·  offline"
L.TILE_RECIPES_OWN = "%d recept  ·  saját"
L.STATE_OWN        = "Saját"
L.OWN_HAVE         = "Megvan"
L.PLAYER_OWN       = "Saját karakter"
L.OWN_UNNAMED      = "Saját karakter (%s)"
L.OWN_UNNAMED_N    = "Saját karakter (%s %d)"
L.WHISPER_OWN      = "%s a saját karaktered, neki nem küldhetsz whispert."
L.FORGET_LIST      = "Saját karaktereid (törlés: /gc felejt <név>):"
L.FORGET_CURRENT   = " (ez a karakter)"
L.FORGET_NONE      = "Nincs ilyen nevű saját karaktered: %s"
L.FORGET_AMBIG     = "Több saját karakteredre is illik: %s – írd be a teljes nevet."
L.FORGET_SELF      = "Az épp használt karakteredet nem törölheted."
L.FORGET_DONE      = "%s törölve a saját karaktereid közül."
L.FORGET_GUILD     = "A Guild adatai között tagként továbbra is szerepel."
L.SEARCH_HINT_PLAYER = "Keresés %s receptjei között…"
L.PLAYER_SUB       = "%s  ·  Szint: %d/%d  ·  %d recept"
L.PLAYER_SUB_FILT  = "%s  ·  Szint: %d/%d  ·  %d / %d recept"
L.PLAYER_ONLINE    = "●  Online"
L.PLAYER_OFFLINE   = "Offline"
L.PLAYER_HINT      = "Kattints egy receptre: whisper item linkkel."
L.PLAYER_NO_RECIPE = "Nincs a keresésnek megfelelő recept."
L.PLAYER_MSG       = "Általános üzenet"
L.CAT_TOGGLE_TIP   = "Kattints a kategória összecsukásához / kinyitásához."
L.DEBUG_CATS       = "Kategóriák (saját receptek): %s"

L.SCAN_OK          = "Szakma beolvasva: %s (%d recept, képzettség: %d/%d)."
L.AUTOSCAN_NEW     = "Automatikus beolvasás: %s – %d új recept (összesen %d)."
L.AUTOSCAN_NONE    = "Automatikus beolvasás: nincs új recept."
L.NEW_RECIPE       = "Új recept megtanulva és elmentve: %s – %s"
L.ERR_API          = "A szakma-API (C_TradeSkillUI) nem érhető el ezen a klienseren, a beolvasás nem működik."
L.OPEN_PROF_FIRST  = "Előbb nyisd meg a szakmaablakodat (pl. Alkímia), utána használd ezt a parancsot."

L.MM_TITLE         = "GuildCraft"
L.MM_LEFT          = "Bal kattintás: ablak megnyitása / bezárása"
L.MM_RIGHT         = "Jobb kattintás: szakmák beolvasása (kattintásonként egy szakma)"
L.MM_DRAG          = "Húzással mozgathatod a gombot."
L.MM_HIDDEN        = "A minitérkép gomb elrejtve. Újra megjelenítés: /gc minimap"
L.MM_SHOWN         = "A minitérkép gomb újra látható."

L.PRUNED           = "%d, már nem Guild tag adatbázis-bejegyzés törölve."
L.PRUNE_UNSAFE     = "A Guild névsor még nincs teljesen betöltve, a takarítás most nem biztonságos."
L.RESET_CONFIRM    = "Az összes mentett adat törléséhez írd be: /gc töröl igen"
L.RESET_DONE       = "Minden mentett GuildCraft adat törölve."

L.HELP_HEADER      = "Parancsok:"
L.HELP = {
  "/gc – az ablak megnyitása / bezárása",
  "/gc szinkron – adatok kérése a Guildtől",
  "/gc beolvas – a szakmáid automatikus beolvasása",
  "/gc telepítő – az első indítási telepítő újra",
  "/gc minimap – minitérkép gomb elrejtése / megjelenítése",
  "/gc takarít – kilépett tagok adatainak törlése",
  "/gc felejt <név> – egy (pl. törölt) saját karakter törlése; név nélkül a lista",
  "/gc töröl igen – minden mentett adat törlése",
  "/gc debug – állapotjelentés hibakereséshez",
  "/gc segítség – ez a lista",
}

-- Szakmák nevei (belső kulcs -> megjelenített név; a játékbeli angol nevek)
GC.PROF_ORDER = {
  "ALCHEMY", "BLACKSMITHING", "ENCHANTING", "ENGINEERING",
  "LEATHERWORKING", "TAILORING", "COOKING",
  "MINING",
}
L.PROF = {
  ALCHEMY        = "Alchemy",
  BLACKSMITHING  = "Blacksmithing",
  ENCHANTING     = "Enchanting",
  ENGINEERING    = "Engineering",
  LEATHERWORKING = "Leatherworking",
  TAILORING      = "Tailoring",
  COOKING        = "Cooking",
  MINING         = "Mining",
}

-- Kulcs felismerése: skillLine ID alapján, majd (angol) név töredék alapján
local SKILLLINE_KEYS = {
  [171] = "ALCHEMY",       [164] = "BLACKSMITHING", [333] = "ENCHANTING",
  [202] = "ENGINEERING",   [165] = "LEATHERWORKING",[197] = "TAILORING",
  [185] = "COOKING",       [186] = "MINING",
}
local NAME_TOKENS = {
  { "alchemy", "ALCHEMY" },          { "blacksmith", "BLACKSMITHING" },
  { "enchant", "ENCHANTING" },       { "engineer", "ENGINEERING" },
  { "leatherwork", "LEATHERWORKING" },{ "tailor", "TAILORING" },
  { "cooking", "COOKING" },          
    { "mining", "MINING" },
  { "smelting", "MINING" },
}

------------------------------------------------------------------------
-- Eseménykezelő
------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
GC.handlers = {}

function GC:On(event, fn)
  if not self.handlers[event] then
    self.handlers[event] = {}
    -- ismeretlen esemény nem okozhat hibát
    pcall(eventFrame.RegisterEvent, eventFrame, event)
  end
  table.insert(self.handlers[event], fn)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
  local list = GC.handlers[event]
  if list then
    for i = 1, #list do list[i](...) end
  end
end)

------------------------------------------------------------------------
-- Segédfüggvények
------------------------------------------------------------------------
-- A játék alap betűtípusa (tooltip, chat) nem ismeri az ő / ű betűket
-- (négyzetként jelennek meg), ezért ezeken a helyeken ö / ü-re cseréljük.
-- A saját ablak Arial Narrow betűtípust használ, ott marad az ő / ű.
function GC.Safe(s)
  s = tostring(s or "")
  s = string.gsub(s, "\197\145", "\195\182") -- ő -> ö
  s = string.gsub(s, "\197\177", "\195\188") -- ű -> ü
  s = string.gsub(s, "\197\144", "\195\150") -- Ő -> Ö
  s = string.gsub(s, "\197\176", "\195\156") -- Ű -> Ü
  return s
end

function GC.Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffff7a1a[GuildCraft]|r " .. GC.Safe(msg))
end

-- Védett hívás: hiba esetén nil-t ad vissza
local function Try(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b = pcall(fn, ...)
  if ok then return a, b end
  return nil
end
GC.Try = Try

local function ShortName(name)
  if type(name) ~= "string" or name == "" then return nil end
  if Ambiguate then return Ambiguate(name, "short") end
  return (strsplit("-", name))
end
GC.ShortName = ShortName

-- Egy kulcshoz egyszerre csak egy függő időzítő (összevonja a hívásokat)
local debounced = {}
function GC.Debounce(key, delay, fn)
  if debounced[key] then return end
  debounced[key] = true
  C_Timer.After(delay, function()
    debounced[key] = nil
    fn()
  end)
end

GC.dataVersion = 0
function GC.NotifyDataChanged()
  GC.dataVersion = GC.dataVersion + 1
  GC.Debounce("ui", 0.25, function()
    if GC.UI and GC.UI.Refresh then GC.UI.Refresh() end
  end)
  -- Új adat (saját vagy a guildtől) új recept-ID-ket hozhat: ablak nélküli
  -- beolvasás. Ha az sem talál újat, nem jelez változást, így nem ismétlődik.
  GC.Debounce("autoscan", 10, function()
    if GC.AutoScan then GC.AutoScan() end
  end)
end

------------------------------------------------------------------------
-- Adatbázis
------------------------------------------------------------------------
local function InitDB()
  GuildCraftDB = GuildCraftDB or {}
  local db = GuildCraftDB
  db.guilds  = db.guilds  or {}   -- [guildKulcs] = { name=, members = { [rövidNév] = { class=, profs = {...} } } }
  db.chars   = db.chars   or {}   -- [GUID] = saját karakter szakmái (guildtől függetlenül)
  -- (db.members: régi, guild nélküli formátum – első betöltéskor átköltöztetjük)
  db.names   = db.names   or {}   -- [recipeID] = név (saját beolvasásból)
  db.selfNames = db.selfNames or {} -- [GUID] = a névsorban használt saját név
  db.charNames = db.charNames or {} -- [GUID] = saját karakter teljes neve (belépéskor, guildtől függetlenül)
  db.links   = db.links   or {}   -- [recipeID] = item link (saját beolvasásból)
  db.cats    = db.cats    or {}   -- [recipeID] = játékbeli kategória neve (beolvasásból / szinkronból)
  db.notRecipe = db.notRecipe or {} -- [spellID] = true: szakma-képesség (pl. Disenchant), nem recept
  db.minimap = db.minimap or { angle = 215, hide = false }
  db.ui      = db.ui      or {}
  GC.db = db
end

GC:On("ADDON_LOADED", function(name)
  if name == ADDON_NAME then InitDB() end
end)

-- Korábban elmentett ismeretlen szakmák törlése
function GC.PurgeUnknown()
  local function purge(m)
    for key in pairs(m.profs) do
      if not GC.IsKnownKey(key) then m.profs[key] = nil end
    end
  end
  for _, c in pairs(GC.db.chars) do if c.profs then purge(c) end end
  for _, g in pairs(GC.db.guilds) do
    for _, m in pairs(g.members) do if m.profs then purge(m) end end
  end
end

-- Az aktuális Guild tagjai (GC.members) között keres / létrehoz
function GC.GetMember(name, create)
  local ms = GC.members
  if not ms or not name then return nil end
  local m = ms[name]
  if not m and create then
    m = { profs = {} }
    ms[name] = m
  end
  return m
end

------------------------------------------------------------------------
-- Guild-azonosítás: minden Guild külön adatbázist kap
-- (kulcs = Guild neve + realm), így két szerver / két Guild adata
-- sosem keveredik. A saját szakmáink karakterenként (GUID) tárolódnak,
-- és az aktuális Guild tagjai közé "kapcsoljuk".
------------------------------------------------------------------------
function GC.GuildKey()
  if not IsInGuild() then return nil end
  if type(_G.GetGuildInfo) ~= "function" then return nil end
  local ok, name, _, _, realm = pcall(_G.GetGuildInfo, "player")
  if not ok or type(name) ~= "string" or name == "" then return nil end
  if type(realm) ~= "string" or realm == "" then
    realm = (GetNormalizedRealmName and Try(GetNormalizedRealmName))
            or (GetRealmName and Try(GetRealmName)) or ""
  end
  return name .. "-" .. realm, name
end

function GC.EnsureMine()
  local ck = GC.guid or GC.me
  if not ck then return end
  GC.mine = GC.db.chars[ck]
  if not GC.mine then
    GC.mine = { profs = {} }
    GC.db.chars[ck] = GC.mine
  end
  GC.mine.profs = GC.mine.profs or {}
  GC.mine.class = select(2, UnitClass("player"))
end

function GC.ResolveGuild()
  if not GC.db or not GC.me then return end
  GC.EnsureMine()
  local key, name = GC.GuildKey()

  if key ~= GC.guildKey then
    GC.guildKey, GC.guildName = key, name
    wipe(GC.roster)
    GC.rosterLoaded, GC.rosterComplete, GC.pruned = false, false, false
    if key then
      local g = GC.db.guilds[key]
      if not g then
        g = { name = name, members = {} }
        GC.db.guilds[key] = g
      end
      -- Régi (guild nélküli) adatbázis átköltöztetése az első Guildbe
      if GC.db.members then
        if next(g.members) == nil then g.members = GC.db.members end
        GC.db.members = nil
      end
      GC.members = g.members
    else
      GC.members = nil
    end
    GC.RequestRoster()
    if key and GC.Comm then GC.Comm.OnGuildResolved(key) end
  end

  -- Saját adatok összekapcsolása az aktuális Guild tagjai közé
  if GC.members then
    local legacy = GC.members[GC.me]
    if legacy and legacy ~= GC.mine and next(GC.mine.profs) == nil then
      GC.mine.profs = legacy.profs or {}
    end
    GC.members[GC.me] = GC.mine
  end
  GC.NotifyDataChanged()
end

-- Darabszám + ellenőrzőösszeg (a szinkronhoz használt "hash")
function GC.Recompute(rec)
  local c, s = 0, 0
  for id in pairs(rec.recipes) do
    c = c + 1
    s = (s + id) % 2147483647
  end
  rec.count, rec.chk = c, s
end

------------------------------------------------------------------------
-- Szakma kulcs / név
------------------------------------------------------------------------
function GC.KeyFromInfo(info)
  if type(info) ~= "table" then return nil end
  local raw = info.parentProfessionName or info.professionName or info.name

  local ids = { info.parentProfessionID, info.professionID, info.skillLineID }
  for i = 1, 3 do
    local k = ids[i] and SKILLLINE_KEYS[ids[i]]
    if k then return k, raw end
  end

  local names = { info.parentProfessionName, info.professionName, info.name }
  for i = 1, 3 do
    local n = names[i]
    if type(n) == "string" then
      n = string.lower(n)
      for _, t in ipairs(NAME_TOKENS) do
        if string.find(n, t[1], 1, true) then return t[2], raw end
      end
    end
  end

  local id = info.parentProfessionID or info.professionID
  if id then return "P" .. id, raw end
  if type(raw) == "string" and raw ~= "" then
    local clean = string.gsub(raw, "%W", "")
    if clean ~= "" then return "N" .. string.sub(clean, 1, 20), raw end
  end
  return nil
end

-- Csak a felismert (fő) szakmákat követjük; a mellék-/ismeretlen szakmák
-- (pl. Smelting külön sorként) figyelmen kívül maradnak.
function GC.IsKnownKey(key)
  return type(key) == "string" and L.PROF[key] ~= nil
end

function GC.ProfName(key, rec)
  if L.PROF[key] then return L.PROF[key] end
  if rec and type(rec.name) == "string" and rec.name ~= "" then return rec.name end
  return L.UNKNOWN_PROF
end

function GC.ProfIndex(key)
  for i, k in ipairs(GC.PROF_ORDER) do
    if k == key then return i end
  end
  return 99
end

------------------------------------------------------------------------
-- Recept nevek (a recipeID varázslat-azonosító; név helyben feloldva)
------------------------------------------------------------------------
local nameCache, lowerCache = {}, {}

function GC.RecipeName(id)
  local n = nameCache[id]
  if n then return n end
  n = GC.db and GC.db.names[id]
  if not n then
    if C_Spell and C_Spell.GetSpellInfo then
      local si = Try(C_Spell.GetSpellInfo, id)
      n = type(si) == "table" and si.name or nil
    elseif type(_G.GetSpellInfo) == "function" then
      n = Try(_G.GetSpellInfo, id)
    end
  end
  if not n and C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo then
    local ri = Try(C_TradeSkillUI.GetRecipeInfo, id)
    n = type(ri) == "table" and ri.name or nil
  end
  if n then nameCache[id] = n end
  return n
end

function GC.RecipeNameSafe(id)
  return GC.RecipeName(id) or string.format(L.RECIPE_N, id)
end

function GC.RecipeLower(id)
  local l = lowerCache[id]
  if l then return l end
  local n = GC.RecipeName(id)
  if not n then return nil end
  l = string.lower(n)
  lowerCache[id] = l
  return l
end

function GC.RecipeLink(id)
  if C_Spell and C_Spell.GetSpellLink then
    return Try(C_Spell.GetSpellLink, id)
  elseif type(_G.GetSpellLink) == "function" then
    return Try(_G.GetSpellLink, id)
  end
end

-- A legyártott tárgy linkje (ha ismert), különben a recept varázslat-linkje
function GC.RecipeItemLink(id)
  local l = GC.db and GC.db.links[id]
  if l then return l end
  if C_TradeSkillUI and C_TradeSkillUI.GetRecipeItemLink then
    l = Try(C_TradeSkillUI.GetRecipeItemLink, id)
    if type(l) == "string" and string.find(l, "|Hitem:", 1, true) then
      if GC.db then GC.db.links[id] = l end
      return l
    end
  end
  return GC.RecipeLink(id)
end

------------------------------------------------------------------------
-- Receptkategóriák (ahogy a játék szakmaablaka csoportosítja)
------------------------------------------------------------------------
-- Egy recept kategóriájának neve a szakma-API-ból (nil, ha nem elérhető)
local function CategoryOf(T, ri, cache)
  if type(ri) ~= "table" or not ri.categoryID or not T.GetCategoryInfo then return nil end
  local cid = ri.categoryID
  if cache and cache[cid] ~= nil then return cache[cid] or nil end
  local ci = Try(T.GetCategoryInfo, cid)
  local name = (type(ci) == "table" and type(ci.name) == "string" and ci.name ~= "") and ci.name or false
  if cache then cache[cid] = name end
  return name or nil
end

function GC.RecipeCategory(id)
  return (GC.db and GC.db.cats[id]) or L.CAT_OTHER
end

-- Saját receptek kategóriái (hibakereséshez): "Elixirs=12, Potions=8"
function GC.CatSummary()
  local cnt = {}
  if GC.mine then
    for _, rec in pairs(GC.mine.profs) do
      for id in pairs(rec.recipes) do
        local c = GC.RecipeCategory(id)
        cnt[c] = (cnt[c] or 0) + 1
      end
    end
  end
  local parts = {}
  for c, n in pairs(cnt) do parts[#parts + 1] = c .. "=" .. n end
  table.sort(parts)
  return table.concat(parts, ", ")
end

------------------------------------------------------------------------
-- Saját szakmák beolvasása
------------------------------------------------------------------------
GC.tsOpen = false
GC.lastScanKey = nil

-- Visszatérés: true (siker) | false (nem alkalmazható) | "retry"
function GC.ScanProfession(manual)
  local T = C_TradeSkillUI
  if not T or not T.GetAllRecipeIDs or not T.GetRecipeInfo then
    if manual or not GC.warnedApi then
      GC.warnedApi = true
      GC.Print(L.ERR_API)
    end
    return false
  end
  -- Linkelt, Guild- vagy NPC-szakmaablak nem a saját tudásunk
  if Try(T.IsTradeSkillLinked) or Try(T.IsTradeSkillGuild) or Try(T.IsNPCCrafting) then
    return false
  end

  local info = Try(T.GetBaseProfessionInfo)
  local key, raw = GC.KeyFromInfo(info)
  local ids = Try(T.GetAllRecipeIDs)
  if not key then return "retry" end
  if not GC.IsKnownKey(key) then return false end -- mellék-/ismeretlen szakma: kihagyjuk
  if type(ids) ~= "table" or #ids == 0 then return "retry" end

  local known, count = {}, 0
  local catsChanged, catCache = false, {}
  for i = 1, #ids do
    local id = ids[i]
    local ri = Try(T.GetRecipeInfo, id)
    if type(ri) == "table" and ri.learned == true then
      known[id] = true
      count = count + 1
      if ri.name then
        GC.db.names[id] = ri.name
        nameCache[id] = ri.name
      end
      local il = Try(T.GetRecipeItemLink, id)
      if type(il) == "string" and string.find(il, "|Hitem:", 1, true) then
        GC.db.links[id] = il
      end
      local cn = CategoryOf(T, ri, catCache)
      if cn and GC.db.cats[id] ~= cn then
        GC.db.cats[id] = cn
        catsChanged = true
      end
    end
  end
  if count == 0 then return "retry" end

  local skill = tonumber(info.skillLevel) or 0
  local max   = tonumber(info.maxSkillLevel) or 0

  GC.EnsureMine()
  local me = GC.mine
  if not me then return false end

  local old = me.profs[key]

  -- Szakma-képesség (pl. Disenchant, 13262): a játékos ismeri, a szakma receptjeivel azonos
  -- al-skill-line-on van, és zárt ablaknál a GetRecipeInfo is teljes rekordot ad rá, ezért az ablak
  -- nélküli beolvasás receptnek venné. Az ablak viszont nem tanult receptként listázza. Ami az ablakban
  -- nem tanult (vagy hiányzik belőle, de a régi listában szerepelt), mégis ismert spell, az képesség:
  -- megjelöljük, és az ablak nélküli beolvasás kihagyja. Ha egyszer tanultként jön, a jelölés törlődik.
  local isKnown = C_SpellBook and C_SpellBook.IsSpellKnown
  local nr = GC.db.notRecipe
  if type(isKnown) == "function" then
    local function mark(id)
      if type(id) == "number" and not known[id] then
        local ok, r = pcall(isKnown, id)
        if ok and r then nr[id] = true end
      end
    end
    for i = 1, #ids do mark(ids[i]) end
    if old and type(old.recipes) == "table" then
      for id in pairs(old.recipes) do mark(id) end
    end
  end
  for id in pairs(known) do nr[id] = nil end

  local new = { name = raw, skill = skill, max = max, recipes = known }
  GC.Recompute(new)

  local changed = (not old) or old.chk ~= new.chk or old.count ~= new.count
                  or old.skill ~= skill or old.max ~= max
  me.profs[key] = new
  GC.lastScanKey = key
  GC.scannedSession[key] = true

  if changed or manual then
    GC.Print(string.format(L.SCAN_OK, GC.ProfName(key, new), count, skill, max))
  end
  if changed then
    if GC.Comm then GC.Comm.BroadcastSummary() end
  end
  -- Új / módosult kategóriák: a Guild is megkapja (külön üzenetben)
  if catsChanged and GC.Comm then GC.Comm.BroadcastCats(key) end
  if changed or catsChanged then GC.NotifyDataChanged() end
  return true
end

local function ScanWithRetry(try)
  local r = GC.ScanProfession()
  if r == "retry" and try < 6 and GC.tsOpen then
    C_Timer.After(0.6, function() ScanWithRetry(try + 1) end)
  end
end
GC.ScanWithRetry = ScanWithRetry

------------------------------------------------------------------------
-- Automatikus (csendes) beolvasás: a szakmákat sorban megnyitja, beolvassa,
-- majd bezárja – az ablak közben átlátszatlanság 0-ra van állítva.
------------------------------------------------------------------------
local scanning, lastAuto = false, 0

local function SetProfFramesAlpha(a)
  for _, name in ipairs({ "ProfessionsFrame", "TradeSkillFrame" }) do
    local fr = _G[name]
    if fr and fr.SetAlpha then pcall(fr.SetAlpha, fr, a) end
  end
end

local function PlayerProfessions()
  local list = {}
  if type(_G.GetProfessions) ~= "function" or type(_G.GetProfessionInfo) ~= "function" then
    return list
  end
  -- Foreveren hét hely van (1-2 fő szakma, 3 First Aid, 4 Fishing, 5 Cooking, 6-7 ?):
  -- mindet végignézzük, a skillLine úgyis kiszűri, amit nem követünk.
  local idxs = { n = select("#", _G.GetProfessions()), _G.GetProfessions() }
  for i = 1, idxs.n do
    if idxs[i] then
      local ok, name, _, skill, max, _, _, skillLine = pcall(_G.GetProfessionInfo, idxs[i])
      local key = ok and skillLine and SKILLLINE_KEYS[skillLine]
      if key then
        list[#list + 1] = { line = skillLine, key = key, name = name,
                            skill = tonumber(skill) or 0, max = tonumber(max) or 0 }
      end
    end
  end
  return list
end

GC.PlayerProfessions = PlayerProfessions
GC.scannedSession = {}

-- Mining szakma megnyitó varázslata "Smelting"
function GC.SpellNameFor(p)
  if p.key == "MINING" then return "Smelting" end
  return p.name
end

-- Következő még be nem olvasott szakma (lépésenkénti, gombkattintásos mód)
function GC.NextStepProfession()
  local list = PlayerProfessions()
  for i, p in ipairs(list) do
    if not GC.scannedSession[p.key] then return p, i, #list end
  end
  return nil, 0, #list
end

-- A gombkattintás (secure) megnyitja a szakmát; mi beolvassuk és bezárjuk
function GC.StepScanBegin(p, idx, total)
  SetProfFramesAlpha(0)
  GC.lastScanKey = nil
  local waited = 0
  local function poll()
    waited = waited + 0.3
    if GC.lastScanKey == p.key then
      if GC.tsOpen then Try(C_TradeSkillUI and C_TradeSkillUI.CloseTradeSkill) end
      SetProfFramesAlpha(1)
      GC.Print(string.format(L.SCAN_STEP, GC.ProfName(p.key), idx, total))
      if idx < total then GC.Print(L.SCAN_STEP_MORE) end
    elseif waited >= 5 then
      if GC.tsOpen then Try(C_TradeSkillUI and C_TradeSkillUI.CloseTradeSkill) end
      SetProfFramesAlpha(1)
      GC.Print(string.format(L.SCAN_STEP_FAIL, GC.ProfName(p.key)))
    else
      C_Timer.After(0.3, poll)
    end
  end
  C_Timer.After(0.3, poll)
end

-- force = kézi indítás (nincs időkorlát)
function GC.ScanAll(force)
  if scanning then return end
  if GC.db and GC.db.autoOpenBlocked then
    if not GC.blockedShown then
      GC.blockedShown = true
      GC.Print(L.SCAN_BLOCKED)
    end
    return
  end
  local now = GetTime()
  if not force and now - lastAuto < 15 then return end
  if InCombatLockdown and InCombatLockdown() then
    GC.Print(L.SCAN_COMBAT)
    return
  end
  local T = C_TradeSkillUI
  if not (T and T.OpenTradeSkill) then
    GC.Print(L.SCAN_NOAPI)
    return
  end
  -- Ha a játékos épp szakmaablakot néz, azt olvassuk be, és nem nyitunk újat
  if GC.tsOpen then
    GC.ScanWithRetry(1)
    return
  end

  local list = PlayerProfessions()
  if #list == 0 then
    GC.Print(L.SCAN_NONE)
    return
  end

  lastAuto = now
  scanning = true
  GC.Print(L.SCAN_START)

  local i = 0
  local failed = false
  local nextProf

  local function finish()
    SetProfFramesAlpha(1)
    scanning = false
    if not failed then GC.Print(L.SCAN_DONE) end
  end

  local function closeAndContinue()
    if GC.tsOpen then Try(T.CloseTradeSkill) end
    C_Timer.After(0.4, nextProf)
  end

  nextProf = function()
    i = i + 1
    local p = list[i]
    if not p or (GC.db and GC.db.autoOpenBlocked) then finish() return end

    SetProfFramesAlpha(0)
    GC.lastScanKey = nil
    local ok = pcall(T.OpenTradeSkill, p.line)
    if not ok then
      failed = true
      GC.Print(string.format(L.SCAN_TIMEOUT, GC.ProfName(p.key)))
      nextProf()
      return
    end

    local waited = 0
    local function poll()
      waited = waited + 0.3
      if GC.lastScanKey == p.key then
        closeAndContinue()
      elseif waited >= 4 then
        failed = true
        GC.Print(string.format(L.SCAN_TIMEOUT, GC.ProfName(p.key)))
        closeAndContinue()
      else
        C_Timer.After(0.3, poll)
      end
    end
    C_Timer.After(0.3, poll)
  end

  nextProf()
end

-- Ha a kliens megtiltja az addonnak a szakma megnyitását, megjegyezzük, és
-- többé nem próbálkozunk (nincs ismétlődő "blokkolt művelet" ablak).
local function OnBlocked(addon, func)
  if addon ~= ADDON_NAME then return end
  if type(func) == "string" and string.find(func, "TradeSkill", 1, true) then
    GC.db.autoOpenBlocked = true
    SetProfFramesAlpha(1)
    scanning = false
    GC.blockedShown = true
    GC.Print(L.SCAN_BLOCKED)
  end
end
GC:On("ADDON_ACTION_FORBIDDEN", OnBlocked)
GC:On("ADDON_ACTION_BLOCKED", OnBlocked)

GC:On("TRADE_SKILL_SHOW", function()
  GC.tsOpen = true
  GC.lastScanKey = nil
  C_Timer.After(0.5, function() ScanWithRetry(1) end)
end)

GC:On("TRADE_SKILL_CLOSE", function()
  GC.tsOpen = false
end)

-- Szakma-váltás az ablakon belül
GC:On("TRADE_SKILL_DATA_SOURCE_CHANGED", function()
  if GC.tsOpen then
    GC.lastScanKey = nil
    GC.Debounce("rescan", 0.8, function() ScanWithRetry(1) end)
  end
end)

-- Ha még nem olvastuk be az aktuális szakmát, itt pótoljuk (olcsó ellenőrzés)
GC:On("TRADE_SKILL_LIST_UPDATE", function()
  if not GC.tsOpen then return end
  GC.Debounce("rescan", 1.0, function()
    local T = C_TradeSkillUI
    local key = GC.KeyFromInfo(T and Try(T.GetBaseProfessionInfo))
    if key and key ~= GC.lastScanKey then ScanWithRetry(1) end
  end)
end)

------------------------------------------------------------------------
-- Új recept automatikus rögzítése
------------------------------------------------------------------------
-- Visszatérés: kulcs, nyers név, képzettség, max képzettség
local function ResolveRecipeProfession(recipeID)
  local T = C_TradeSkillUI
  if not T then return nil end

  -- Foreveren a recept a szakma al-skill-line-ján van; a 3. érték a szülő (a szakma)
  local line, parent
  if type(T.GetTradeSkillLineForRecipe) == "function" then
    local ok, l, _, p = pcall(T.GetTradeSkillLineForRecipe, recipeID)
    if ok then line, parent = l, p end
  end
  if line then
    local info = Try(T.GetProfessionInfoBySkillLineID, line)
    local key, raw = GC.KeyFromInfo(info)
    if not key then key = SKILLLINE_KEYS[line] or (parent and SKILLLINE_KEYS[parent]) end
    if key then
      return key, raw, info and info.skillLevel, info and info.maxSkillLevel
    end
  end

  -- Tartalék: ha épp nyitva van egy szakmaablak, az aktuális szakma
  if GC.tsOpen then
    local info = Try(T.GetBaseProfessionInfo)
    local key, raw = GC.KeyFromInfo(info)
    if key then return key, raw, info.skillLevel, info.maxSkillLevel end
  end
  return nil
end

function GC.OnNewRecipe(recipeID, attempt)
  if type(recipeID) ~= "number" or not GC.db or not GC.me then return end
  attempt = attempt or 1

  local key, raw, skill, max = ResolveRecipeProfession(recipeID)
  if not key then
    -- Néha csak később áll rendelkezésre az adat; ha végleg nem, a
    -- következő szakmaablak-megnyitáskor úgyis bekerül a teljes beolvasással.
    if attempt < 3 then
      C_Timer.After(2 * attempt, function() GC.OnNewRecipe(recipeID, attempt + 1) end)
    end
    return
  end

  if not GC.IsKnownKey(key) then return end

  GC.EnsureMine()
  local me = GC.mine
  if not me then return end
  local rec = me.profs[key]
  if not rec then
    rec = { name = raw, skill = tonumber(skill) or 0, max = tonumber(max) or 0, recipes = {} }
    me.profs[key] = rec
  end
  if rec.recipes[recipeID] then return end

  rec.recipes[recipeID] = true
  if tonumber(skill) and tonumber(skill) > 0 then rec.skill = tonumber(skill) end
  if tonumber(max) and tonumber(max) > 0 then rec.max = tonumber(max) end
  GC.Recompute(rec)

  local rn = GC.RecipeName(recipeID)
  if rn then GC.db.names[recipeID] = rn end
  if C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo then
    local cn = CategoryOf(C_TradeSkillUI, Try(C_TradeSkillUI.GetRecipeInfo, recipeID))
    if cn then GC.db.cats[recipeID] = cn end
  end
  GC.Print(string.format(L.NEW_RECIPE, GC.ProfName(key, rec), GC.RecipeNameSafe(recipeID)))

  if GC.Comm then GC.Comm.SendAdd(key, recipeID, rec) end
  GC.NotifyDataChanged()
end

GC:On("NEW_RECIPE_LEARNED", function(recipeID)
  GC.OnNewRecipe(recipeID)
end)

------------------------------------------------------------------------
-- Beolvasás szakmaablak nélkül
------------------------------------------------------------------------
-- Zárt szakmaablaknál a receptlista (GetAllRecipeIDs) üres, a
-- GetRecipeInfo(...).learned mindig hamis, de a C_SpellBook.IsSpellKnown
-- (receptID) megbízhatóan megmondja, ismeri-e a játékos a receptet, a
-- GetTradeSkillLineForRecipe pedig (skillLine, név, szülőSkillLine) bármely
-- spellre ad skill-line-t. Foreveren a receptek a szakma egy al-skill-line-ján
-- vannak (pl. 2937, szülő 171 = Alchemy); a class-spelleknek és magának a
-- szakma-spellnek nincs szülője. Recept tehát: ismert spell, amelynek a szülője
-- egy követett szakma.
--
-- Források: (1) a SCAN_RANGES spell-ID-tartományok bejárása, munkamenetenként
-- egyszer (kb. 60 ms); (2) az összes mentett guild-adat és a saját karakterek
-- receptjei, a tartományon kívüli ID-khez (olcsó, minden adatváltozás után).
-- A szakma-képességek (pl. Disenchant) ugyanígy átmennek ezen a szabályon; ezeket
-- a szakmaablakos beolvasás jelöli meg (db.notRecipe), itt kimaradnak.
-- Csak hozzáad, és csak a megjelölt képességet veszi ki: a "nem ismert" válasz
-- töltés közben nem bizonyíték; a teljes, törlő beolvasás a szakmaablakból megy.

-- A klasszikus receptek 100 000 alatt, a Forever saját receptjei 1 000 000 fölött
local SCAN_RANGES = { { 1, 100000 }, { 1000000, 1400000 } }

-- keys: { [szakmaKulcs] = bármi } -> { [szakmaKulcs] = { [recipeID] = true } } | nil
local function RangeKnown(keys)
  local isKnown = C_SpellBook and C_SpellBook.IsSpellKnown
  local lineOf = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillLineForRecipe
  if type(isKnown) ~= "function" or type(lineOf) ~= "function" then return nil end
  local out = {}
  for key in pairs(keys) do out[key] = {} end
  local ok = pcall(function()
    for _, r in ipairs(SCAN_RANGES) do
      for id = r[1], r[2] do
        if isKnown(id) then
          local _, _, parent = lineOf(id)
          local key = parent and SKILLLINE_KEYS[parent]
          if key and out[key] then out[key][id] = true end
        end
      end
    end
  end)
  if not ok then return nil end
  return out
end

local function AddIds(set, recipes)
  if type(recipes) ~= "table" then return end
  for id in pairs(recipes) do
    if type(id) == "number" then set[id] = true end
  end
end

-- keys: { [szakmaKulcs] = bármi } -> { [szakmaKulcs] = { [recipeID] = true } }
local function CandidateIds(keys)
  local out = {}
  for key in pairs(keys) do out[key] = {} end
  local function scan(m)
    if type(m) ~= "table" then return end
    for key, set in pairs(out) do
      local p = type(m.profs) == "table" and m.profs[key]
      if type(p) == "table" then AddIds(set, p.recipes) end
      local d = type(m.dropped) == "table" and m.dropped[key]
      if type(d) == "table" then AddIds(set, d.recipes) end
    end
  end
  for _, g in pairs(GC.db.guilds) do
    if type(g) == "table" and type(g.members) == "table" then
      for _, m in pairs(g.members) do scan(m) end
    end
  end
  for _, m in pairs(GC.db.chars) do scan(m) end
  return out
end

GC.rangeScanned = false

-- full: a tartomány-bejárás akkor is fut, ha ebben a munkamenetben már volt.
-- Visszatérés: az újonnan talált receptek száma (nil, ha nem futott)
function GC.AutoScan(full)
  local isKnown = C_SpellBook and C_SpellBook.IsSpellKnown
  if type(isKnown) ~= "function" or not GC.db or not GC.me then return nil end
  GC.EnsureMine()
  local me = GC.mine
  if not me then return nil end

  local have = {}
  for _, p in ipairs(PlayerProfessions()) do have[p.key] = p end
  if next(have) == nil then return nil end

  local ranged
  if full or not GC.rangeScanned then
    ranged = RangeKnown(have)
    if ranged then GC.rangeScanned = true end
  end
  local cand = CandidateIds(have)

  local nr = GC.db.notRecipe
  local total, recipesChanged, changed = 0, false, false
  for key, p in pairs(have) do
    local rec = me.profs[key]
    -- Korábban receptnek vett, azóta képességként megjelölt ID-k kivétele
    local purged = false
    if rec and type(rec.recipes) == "table" then
      for id in pairs(rec.recipes) do
        if nr[id] then rec.recipes[id], purged = nil, true end
      end
    end
    local found, seen = {}, {}
    for id in pairs(ranged and ranged[key] or {}) do
      if not (rec and rec.recipes[id]) and not nr[id] then
        found[#found + 1] = id
        seen[id] = true
      end
    end
    for id in pairs(cand[key]) do
      if not (rec and rec.recipes[id]) and not seen[id] and not nr[id] then
        local ok, r = pcall(isKnown, id)
        if ok and r then found[#found + 1] = id end
      end
    end
    if purged and #found == 0 then
      GC.Recompute(rec)
      recipesChanged = true
    end
    if #found > 0 then
      if not rec then
        rec = { name = p.name, skill = 0, max = 0, recipes = {} }
        me.profs[key] = rec
      end
      for _, id in ipairs(found) do rec.recipes[id] = true end
      GC.Recompute(rec)
      total, recipesChanged = total + #found, true
      GC.Print(string.format(L.AUTOSCAN_NEW, GC.ProfName(key, rec), #found, rec.count))
    end
    -- A képzettség csak helyben frissül: a következő összegzés viszi tovább
    if rec then
      if p.skill > 0 and rec.skill ~= p.skill then rec.skill, changed = p.skill, true end
      if p.max > 0 and rec.max ~= p.max then rec.max, changed = p.max, true end
    end
  end

  if recipesChanged and GC.Comm then GC.Comm.BroadcastSummary() end
  if recipesChanged or changed then GC.NotifyDataChanged() end
  return total
end

-- Belépés után rögtön, a guild-szinkronra nem várva
GC:On("PLAYER_LOGIN", function()
  C_Timer.After(2, function() GC.AutoScan() end)
end)

------------------------------------------------------------------------
-- Guild névsor
------------------------------------------------------------------------
GC.roster = {}
GC.rosterLoaded = false

function GC.RequestRoster()
  if not IsInGuild() then return end
  if C_GuildInfo and C_GuildInfo.GuildRoster then
    Try(C_GuildInfo.GuildRoster)
  elseif type(_G.GuildRoster) == "function" then
    Try(_G.GuildRoster)
  end
end

-- A saját adatainkat az új név alá költöztetjük (a visszhangból keletkezett
-- másolat helyébe), és mostantól ez a saját nevünk.
function GC.AdoptName(newName)
  local old = GC.me
  if not newName or newName == old then return end
  if GC.members then
    if old then GC.members[old] = nil end
    if GC.mine then GC.members[newName] = GC.mine end
  end
  GC.me = newName
  if GC.guid then GC.db.selfNames[GC.guid] = newName end
  GC.NotifyDataChanged()
end

function GC.RebuildRoster()
  if not IsInGuild() then
    wipe(GC.roster)
    GC.rosterLoaded = false
    return
  end
  if type(_G.GetNumGuildMembers) ~= "function" or type(_G.GetGuildRosterInfo) ~= "function" then
    return
  end
  local total = Try(_G.GetNumGuildMembers) or 0
  if total == 0 then return end

  local r, cnt = {}, 0
  local myGuid = UnitGUID and UnitGUID("player")
  local myRosterName
  for i = 1, total do
    local ok, name, _, _, level, _, zone, _, _, online, status, classFile,
          _, _, _, _, _, guid = pcall(_G.GetGuildRosterInfo, i)
    if ok and name then
      local short = ShortName(name)
      if short then
        r[short] = {
          online = online and true or false,
          class  = classFile,
          level  = level,
          zone   = zone,
          status = status,
        }
        cnt = cnt + 1
        if guid and myGuid and guid == myGuid then myRosterName = short end
        local m = GC.members and GC.members[short]
        if m and classFile then m.class = classFile end
      end
    end
  end
  GC.roster = r
  GC.rosterLoaded = cnt > 0
  -- Ha a névsorban más alakban szerepel a saját nevünk (pl. szóköz / realm
  -- miatt), a GUID alapján átvesszük azt, így nem jelenünk meg kétszer.
  if myRosterName and myRosterName ~= GC.me then GC.AdoptName(myRosterName) end
  GC.rosterComplete = cnt >= total

  -- Egyszer / munkamenet: kilépett tagok adatainak takarítása, de CSAK akkor,
  -- ha a névsor biztosan teljes (offline tagok nélkül nem törlünk semmit).
  if not GC.pruned and GC.rosterComplete then
    GC.pruned = true
    GC.PruneMembers(true)
  end
end

function GC.PruneMembers(silent)
  if not (GC.rosterLoaded and GC.rosterComplete) then
    if not silent then GC.Print(L.PRUNE_UNSAFE) end
    return 0
  end
  local removed = 0
  if not GC.members then return 0 end
  for name in pairs(GC.members) do
    if name ~= GC.me and not GC.roster[name] then
      GC.members[name] = nil
      removed = removed + 1
    end
  end
  if removed > 0 or not silent then
    if not silent or removed > 0 then GC.Print(string.format(L.PRUNED, removed)) end
    GC.NotifyDataChanged()
  end
  return removed
end

GC:On("GUILD_ROSTER_UPDATE", function()
  if not GC.db then return end
  if not GC.guildKey and GC.me then GC.ResolveGuild() end
  GC.RebuildRoster()
  GC.NotifyDataChanged()
end)

GC:On("PLAYER_GUILD_UPDATE", function()
  GC.RequestRoster()
  if GC.db and GC.me then GC.ResolveGuild() end
end)

GC:On("PLAYER_LOGIN", function()
  -- Az előző munkamenetben megtanult névsor-alakot használjuk, így az adatok
  -- újratöltés után is ugyanahhoz a bejegyzéshez tartoznak.
  GC.guid = UnitGUID and UnitGUID("player")
  GC.me = (GC.guid and GC.db.selfNames[GC.guid]) or ShortName(UnitName("player"))
  -- A saját karakterek a keresőben guild nélkül is név szerint látszanak: a
  -- teljes nevet (Foreveren "Keresztnév Vezetéknév") a UnitName nem adja.
  local full = Try(GetUnitName, "player", true)
  if GC.guid and type(full) == "string" and full ~= "" then
    GC.db.charNames[GC.guid] = full
  end
  GC.EnsureMine()
  GC.PurgeUnknown()
  GC.ResolveGuild()
  -- A Guild adatai gyakran csak kicsit később állnak rendelkezésre
  C_Timer.After(3, GC.ResolveGuild)
  C_Timer.After(10, GC.ResolveGuild)
end)

GC:On("PLAYER_ENTERING_WORLD", function()
  GC.RequestRoster()
  if GC.db and GC.me then C_Timer.After(2, GC.ResolveGuild) end
end)

------------------------------------------------------------------------
-- Keresés / szűrés
------------------------------------------------------------------------
local function Norm(text)
  return string.lower(strtrim(text or ""))
end

local function IsOnline(name)
  if name == GC.me then return true end   -- guild nélkül nincs névsor
  local r = GC.roster[name]
  return (r and r.online) and true or false
end
GC.IsOnline = IsOnline

local function ClassLabel(class)
  local t = _G.LOCALIZED_CLASS_NAMES_MALE
  if t and t[class] then return t[class] end
  if type(class) ~= "string" or class == "" then return "?" end
  return string.upper(string.sub(class, 1, 1)) .. string.lower(string.sub(class, 2))
end

-- Saját karakterek (db.chars, GUID szerint, guildtől függetlenül), névvel.
-- A név: az épp használt karakternél GC.me; különben a névsorban látott alak
-- (selfNames), ennek híján a belépéskor mentett teljes név (charNames). Amelyik
-- karakterbe ez a verzió még nem lépett be, annak nincs neve: helyőrzőt kap
-- (osztállyal, több azonos osztályúnál sorszámmal, GUID-sorrendben).
-- Visszatérés: { {guid=, name=, member=, current=, unnamed=} }, név szerint.
function GC.OwnChars()
  local out, nameless, perClass = {}, {}, {}
  for guid, m in pairs(GC.db.chars) do
    local name
    if guid == GC.guid then
      name = GC.me
    elseif type(guid) == "string" and string.find(guid, "^Player%-") then
      name = GC.db.selfNames[guid] or GC.db.charNames[guid]
    else
      name = guid   -- GUID nélkül mentett régi bejegyzés: a kulcs maga a név
    end
    local c = { guid = guid, member = m, name = name, current = (guid == GC.guid) }
    out[#out + 1] = c
    if not name then
      nameless[#nameless + 1] = c
      local cls = m.class or "?"
      perClass[cls] = (perClass[cls] or 0) + 1
    end
  end
  table.sort(nameless, function(a, b) return a.guid < b.guid end)
  local seen = {}
  for _, c in ipairs(nameless) do
    local cls = c.member.class or "?"
    c.unnamed = true
    if perClass[cls] > 1 then
      seen[cls] = (seen[cls] or 0) + 1
      c.name = string.format(L.OWN_UNNAMED_N, ClassLabel(cls), seen[cls])
    else
      c.name = string.format(L.OWN_UNNAMED, ClassLabel(cls))
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- /gc felejt: egy saját karakter törlése (pl. törölt karakteré, ami különben
-- örökre a listában maradna). A szöveg a teljes névre vagy egyértelmű
-- keresztnévre illeszkedhet, kis-nagybetűtől függetlenül. Üres szövegre a
-- saját karakterek listáját írja ki. A Guild adatai nem változnak.
function GC.ForgetOwnChar(text)
  text = Norm(text)
  local chars = GC.OwnChars()
  if text == "" then
    GC.Print(L.FORGET_LIST)
    for _, c in ipairs(chars) do
      DEFAULT_CHAT_FRAME:AddMessage("  |cff73b3ff" .. GC.Safe(c.name) .. "|r"
        .. (c.current and GC.Safe(L.FORGET_CURRENT) or ""))
    end
    return false
  end
  local hits = {}
  for _, c in ipairs(chars) do
    local ln = string.lower(c.name)
    if ln == text then hits = { c } break end
    if string.match(ln, "^(%S+)") == text then hits[#hits + 1] = c end
  end
  if #hits == 0 then
    GC.Print(string.format(L.FORGET_NONE, text))
    return false
  elseif #hits > 1 then
    local names = {}
    for _, c in ipairs(hits) do names[#names + 1] = c.name end
    GC.Print(string.format(L.FORGET_AMBIG, table.concat(names, ", ")))
    return false
  end
  local c = hits[1]
  if c.current then
    GC.Print(L.FORGET_SELF)
    return false
  end
  GC.db.chars[c.guid] = nil
  GC.db.charNames[c.guid] = nil
  GC.db.selfNames[c.guid] = nil
  GC.Print(string.format(L.FORGET_DONE, c.name))
  if GC.members and GC.members[c.name] then GC.Print(L.FORGET_GUILD) end
  GC.NotifyDataChanged()
  return true
end

-- A kereső forrása: az aktuális Guild tagjai, kiegészítve a saját karakterekkel.
-- Ha egy saját karakter guildtag is, a saját mentett adata lép a guild-bejegyzés
-- helyére (egy név = egy sor, nincs duplikátum). A Guild adatai (GC.members)
-- nem változnak: a szinkron továbbra is csak azokat látja.
-- Visszatérés: { [név] = { member =, own = true|nil, guid = } }.
local cmap, cmapVersion = nil, -1

function GC.Crafters()
  if cmap and cmapVersion == GC.dataVersion then return cmap end
  cmap = {}
  if GC.members then
    for name, m in pairs(GC.members) do cmap[name] = { member = m } end
  end
  if GC.db then
    for _, c in ipairs(GC.OwnChars()) do
      cmap[c.name] = { member = c.member, own = true, guid = c.guid }
    end
  end
  cmapVersion = GC.dataVersion
  return cmap
end

-- Receptindex: szakmánként minden recept, és hogy ki tudja (GC.Crafters: a
-- Guild tagjai és a saját karakterek). Az adatváltozásig gyorsítótárazva.
-- e.own: a recept valamelyik saját karakternek megvan.
local idx, idxVersion = nil, -1

function GC.GetIndex()
  if idx and idxVersion == GC.dataVersion then return idx end
  idx = { byProf = {}, all = {} }
  for _, key in ipairs(GC.PROF_ORDER) do
    idx.byProf[key] = { list = {}, map = {}, members = {} }
  end

  local unresolved = 0
  for mname, ci in pairs(GC.Crafters()) do
    local m = ci.member
    for key, rec in pairs(m.profs or {}) do
      local bucket = idx.byProf[key]
      if bucket and rec.recipes then
        bucket.members[mname] = true
        for id in pairs(rec.recipes) do
          local e = bucket.map[id]
          if not e then
            local n = GC.RecipeName(id)
            if not n then
              unresolved = unresolved + 1
              n = string.format(L.RECIPE_N, id)
            end
            e = { id = id, key = key, name = n, lname = string.lower(n), crafters = {} }
            bucket.map[id] = e
            bucket.list[#bucket.list + 1] = e
            idx.all[#idx.all + 1] = e
          end
          e.crafters[#e.crafters + 1] = {
            name = mname, skill = rec.skill or 0, max = rec.max or 0, member = m, own = ci.own,
          }
          if ci.own then e.own = true end
        end
      end
    end
  end

  local function byName(a, b)
    if a.lname ~= b.lname then return a.lname < b.lname end
    return a.id < b.id
  end
  table.sort(idx.all, byName)
  for _, bucket in pairs(idx.byProf) do table.sort(bucket.list, byName) end

  idxVersion = GC.dataVersion
  -- Néhány recept neve csak később töltődik be: újraépítés (max. 3x)
  if unresolved > 0 and (GC.idxRetries or 0) < 3 then
    GC.idxRetries = (GC.idxRetries or 0) + 1
    C_Timer.After(3, function() GC.NotifyDataChanged() end)
  end
  return idx
end

-- Sorrend a crafterek között: te, saját karakterek, online, offline
local function CrafterRank(c)
  if c.isSelf then return 0 end
  if c.own then return 1 end
  if c.online then return 2 end
  return 3
end

-- Szakma-csempék adatai: receptek száma, craftolók száma, online craftolók.
-- hideOffline mellett csak azok a receptek számítanak, amelyeknek van online
-- craftolója vagy saját karakteren megvan (ugyanaz a szabály, mint a
-- FilterRecipes-ben).
function GC.ProfStats(key, hideOffline)
  local bucket = GC.GetIndex().byProf[key]
  if not bucket then return 0, 0, 0 end
  local nC, nO = 0, 0
  for name in pairs(bucket.members) do
    nC = nC + 1
    if IsOnline(name) then nO = nO + 1 end
  end
  local nR = #bucket.list
  if hideOffline then
    nR = 0
    for _, e in ipairs(bucket.list) do
      if e.own then
        nR = nR + 1
      else
        for _, c in ipairs(e.crafters) do
          if IsOnline(c.name) then nR = nR + 1 break end
        end
      end
    end
  end
  return nR, nC, nO
end

-- Az egész Guild: craftolók és online craftolók száma
function GC.GuildStats()
  local nC, nO = 0, 0
  if GC.members then
    for name, m in pairs(GC.members) do
      if next(m.profs) then
        nC = nC + 1
        if IsOnline(name) then nO = nO + 1 end
      end
    end
  end
  return nC, nO
end

-- Receptlista szűrése: szakma (vagy nil = mind), keresőszöveg, offline rejtése
-- A szöveg a recept nevére VAGY egy crafter nevére illeszkedhet. A saját
-- karakteren meglévő receptek elöl állnak, és az offline-rejtés nem hat rájuk.
function GC.FilterRecipes(key, text, hideOffline)
  local index = GC.GetIndex()
  local src
  if key then
    local bucket = index.byProf[key]
    src = bucket and bucket.list or {}
  else
    src = index.all
  end
  text = Norm(text)

  local out, rest = {}, {}
  for _, e in ipairs(src) do
    local on = 0
    for _, c in ipairs(e.crafters) do
      if IsOnline(c.name) then on = on + 1 end
    end
    e.onlineCount = on

    local ok = true
    if text ~= "" then
      ok = string.find(e.lname, text, 1, true) ~= nil
      if not ok then
        for _, c in ipairs(e.crafters) do
          if string.find(string.lower(c.name), text, 1, true) then ok = true break end
        end
      end
    end
    if ok and (e.own or not (hideOffline and on == 0)) then
      if e.own then out[#out + 1] = e else rest[#rest + 1] = e end
    end
  end
  for _, e in ipairs(rest) do out[#out + 1] = e end
  return out
end

-- Egy recept craftolói: te, saját karakterek, online, offline; azon belül név szerint
function GC.EntryCrafters(e)
  local out = {}
  for _, c in ipairs(e.crafters) do
    local r = GC.roster[c.name]
    local online = IsOnline(c.name)
    out[#out + 1] = {
      name = c.name, skill = c.skill, max = c.max,
      online = online,
      status = online and r and r.status or nil,
      class = (r and r.class) or (c.member and c.member.class),
      isSelf = (c.name == GC.me),
      own = c.own,
    }
  end
  table.sort(out, function(a, b)
    local ra, rb = CrafterRank(a), CrafterRank(b)
    if ra ~= rb then return ra < rb end
    return a.name < b.name
  end)
  return out
end


-- Egy szakma craftolói (csempékhez): te, saját karakterek, online, offline;
-- azon belül magas szint elöl, majd név szerint. withOffline nélkül az offline
-- guildtagok kimaradnak (a saját karakterek soha); a számuk mindig külön
-- visszaadva.
function GC.ProfCrafters(key, withOffline)
  local out, offline = {}, 0
  for name, ci in pairs(GC.Crafters()) do
    local m = ci.member
    local rec = m.profs and m.profs[key]
    if rec and (rec.count or 0) > 0 then
      local online = IsOnline(name)
      if not online and not ci.own then offline = offline + 1 end
      if online or ci.own or withOffline then
        local r = GC.roster[name]
        out[#out + 1] = {
          name = name, skill = rec.skill or 0, max = rec.max or 0,
          count = rec.count or 0,
          class = (r and r.class) or m.class,
          status = online and r and r.status or nil,
          online = online,
          isSelf = (name == GC.me),
          own = ci.own,
        }
      end
    end
  end
  table.sort(out, function(a, b)
    local ra, rb = CrafterRank(a), CrafterRank(b)
    if ra ~= rb then return ra < rb end
    if a.skill ~= b.skill then return a.skill > b.skill end
    return a.name < b.name
  end)
  return out, offline
end

-- Egy játékos receptjei egy szakmából, kategóriák szerint csoportosítva.
-- Visszatérés: lapos lista ({header=true,cat=,n=} és {id=,name=,cat=} sorok),
-- a találatok száma, az összes recept száma.
function GC.PlayerRecipeRows(name, key, text, collapsed)
  local ci = GC.Crafters()[name]
  local m = ci and ci.member
  local rec = m and m.profs and m.profs[key]
  if not rec then return {}, 0, 0 end

  text = Norm(text)
  local groups, total, matched = {}, 0, 0
  for id in pairs(rec.recipes) do
    total = total + 1
    local rn = GC.RecipeNameSafe(id)
    local cat = GC.RecipeCategory(id)
    if text == "" or string.find(string.lower(rn), text, 1, true)
       or string.find(string.lower(cat), text, 1, true) then
      matched = matched + 1
      local g = groups[cat]
      if not g then g = {}; groups[cat] = g end
      g[#g + 1] = { id = id, name = rn, lname = string.lower(rn), cat = cat }
    end
  end

  local cats = {}
  for c in pairs(groups) do cats[#cats + 1] = c end
  table.sort(cats, function(a, b)
    if (a == L.CAT_OTHER) ~= (b == L.CAT_OTHER) then return b == L.CAT_OTHER end
    return string.lower(a) < string.lower(b)
  end)

  local rows = {}
  for _, c in ipairs(cats) do
    local g = groups[c]
    table.sort(g, function(a, b)
      if a.lname ~= b.lname then return a.lname < b.lname end
      return a.id < b.id
    end)
    local closed = (text == "") and collapsed and collapsed[c]
    rows[#rows + 1] = { header = true, cat = c, n = #g, closed = closed and true or false }
    if not closed then
      for _, e in ipairs(g) do rows[#rows + 1] = e end
    end
  end
  return rows, matched, total
end


------------------------------------------------------------------------
-- Elfelejtett (eldobott) szakma kezelése – óvatosan!
------------------------------------------------------------------------
-- Zónaváltáskor / töltőképernyőnél a játék (akár hosszabb ideig is) üres vagy
-- hiányos szakmalistát adhat. Ezért egy szakmát csak akkor tekintünk
-- eldobottnak, ha:
--   * harcon kívül vagyunk, és nem közvetlenül zónaváltás után,
--   * a GetProfessions lista NEM üres, és a szakma nincs benne,
--   * a skill-listában (C_SkillInfo) sincs benne, skillLine azonosító szerint,
--   * a hozzá mentett receptek közül a játékos egyet sem ismer
--     (C_SpellBook.IsSpellKnown) – ez a skill-listáktól független jel, és
--     zárt szakmaablaknál is megbízható; ha nem kérdezhető le, nem dobunk el,
--   * és mindez két, egymástól legalább 8 mp-re lévő ellenőrzésnél is fennáll.
-- Az eldobott szakma adatai nem vesznek el: egy tartalékba kerülnek, és ha
-- a szakma mégis megvan, automatikusan visszaállnak (újraolvasás nélkül).

local KEY_LINES = {}   -- szakmakulcs -> skillLine
for line, key in pairs(SKILLLINE_KEYS) do KEY_LINES[key] = line end

-- Szerepel-e a szakma a skill-listában. Foreveren C_SkillInfo van (táblát ad,
-- skillID-vel); a globális GetNumSkillLines / GetSkillLineInfo csak tartalék.
local function InSkillLines(key)
  local line, name = KEY_LINES[key], GC.ProfName(key)
  local S = C_SkillInfo
  if S and S.GetNumSkillLines and S.GetSkillLineInfo then
    local n = Try(S.GetNumSkillLines)
    if type(n) ~= "number" then return false end
    for i = 1, n do
      local info = Try(S.GetSkillLineInfo, i)
      if type(info) == "table" and ((line and info.skillID == line) or info.name == name) then
        return true
      end
    end
    return false
  end
  if type(_G.GetNumSkillLines) ~= "function" or type(_G.GetSkillLineInfo) ~= "function" then
    return false
  end
  local n = Try(_G.GetNumSkillLines)
  if type(n) ~= "number" then return false end
  for i = 1, n do
    if Try(_G.GetSkillLineInfo, i) == name then return true end
  end
  return false
end

-- Ismeri-e a játékos a szakmához mentett receptek közül legalább egyet.
-- true / false, vagy nil, ha a recept-ismeret nem kérdezhető le.
local function KnowsAnyRecipe(rec)
  local known = C_SpellBook and C_SpellBook.IsSpellKnown
  if type(known) ~= "function" or type(rec) ~= "table" or type(rec.recipes) ~= "table" then
    return nil
  end
  local asked = 0
  for id in pairs(rec.recipes) do
    local ok, r = pcall(known, id)
    if ok then
      asked = asked + 1
      if r then return true end
    end
  end
  if asked == 0 then return nil end
  return false
end

GC.lastZoning = 0
GC.dropSuspect = {}   -- [key] = első észlelés ideje

-- Visszaállítás a tartalékból, ha a szakma mégis megvan
local function RestoreDropped(have)
  local bin = GC.mine and GC.mine.dropped
  if not bin then return false end
  local restored = false
  for key, rec in pairs(bin) do
    if have[key] and not GC.mine.profs[key] then
      GC.mine.profs[key] = rec
      restored = true
    end
    if have[key] then bin[key] = nil end
  end
  return restored
end

function GC.PruneOwnProfessions()
  if type(_G.GetProfessions) ~= "function" or not GC.mine or not GC.db then return end
  if InCombatLockdown and InCombatLockdown() then return end
  if GetTime() - (GC.lastZoning or 0) < 20 then return end

  local list = GC.PlayerProfessions()
  -- Üres lista soha nem megbízható (lehet, hogy még nem töltött be)
  if #list == 0 then
    wipe(GC.dropSuspect)
    return
  end

  local have = {}
  for _, p in ipairs(list) do have[p.key] = true end

  local changed = RestoreDropped(have)

  local now = GetTime()
  local dropped = {}
  for key, rec in pairs(GC.mine.profs) do
    if have[key] or InSkillLines(key) or KnowsAnyRecipe(rec) ~= false then
      GC.dropSuspect[key] = nil
    else
      local first = GC.dropSuspect[key]
      if not first then
        GC.dropSuspect[key] = now           -- első gyanú: később újra megnézzük
        C_Timer.After(10, GC.PruneOwnProfessions)
      elseif now - first >= 8 then
        dropped[#dropped + 1] = key
      end
    end
  end

  for _, key in ipairs(dropped) do
    GC.mine.dropped = GC.mine.dropped or {}
    GC.mine.dropped[key] = GC.mine.profs[key]
    GC.mine.profs[key] = nil
    GC.dropSuspect[key] = nil
    GC.scannedSession[key] = nil
    GC.Print(string.format(L.PROF_DROPPED, GC.ProfName(key)))
    if GC.Comm then GC.Comm.SendDrop(key) end
    changed = true
  end

  if changed then
    if GC.Comm then GC.Comm.BroadcastSummary() end
    GC.NotifyDataChanged()
  end
end

local function MarkZoning()
  GC.lastZoning = GetTime()
  wipe(GC.dropSuspect)
end
GC:On("PLAYER_ENTERING_WORLD", MarkZoning)
GC:On("ZONE_CHANGED_NEW_AREA", MarkZoning)

-- Szakmatanulás / elfelejtés után a játék ezt az eseményt küldi
GC:On("SKILL_LINES_CHANGED", function()
  GC.Debounce("pruneown", 3, GC.PruneOwnProfessions)
end)

GC:On("PLAYER_LOGIN", function()
  C_Timer.After(30, GC.PruneOwnProfessions)
end)
