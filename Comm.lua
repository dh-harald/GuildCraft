--[[
  GuildCraft – Comm.lua
  Guild-szintű szinkron addon üzenetekkel (C_ChatInfo).

  Protokoll (prefix: GCRAFT, minden mező '|' jellel elválasztva):
    Q                                   – "ki mit tud?" kérdés (GUILD), belépéskor
    S|kulcs:szint:max:db:chk;...        – összegzés / hash (GUILD)
    R|kulcs                             – teljes lista kérése (WHISPER a tulajnak)
    F|kulcs|szint|max|rész|össz|név|id,id – teljes lista egy darabja (WHISPER a kérőnek)
    A|kulcs|recipeID|szint|max          – inkrementális új recept (GUILD)
    D|kulcs                             – a küldő eldobta ezt a szakmát (GUILD)
    C|kulcs|kategória|id,id,...         – receptkategóriák (GUILD vagy WHISPER);
                                          régebbi verzió egyszerűen figyelmen kívül hagyja

  A teljes recept-lista csak akkor utazik, ha az összegzés eltér a helyben
  tárolttól, és csak a kérőnek megy (nem a Guild-csatornára) – így nincs spam.
]]

local ADDON_NAME, GC = ...
local L = GC.L
local Comm = {}
GC.Comm = Comm

local PREFIX = GC.PREFIX
GC.stats = { sent = 0, recv = 0, last = "-" }

if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
  pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
end

------------------------------------------------------------------------
-- Küldési sor (egyszerű korlátozás, throttle esetén újrapróbál)
------------------------------------------------------------------------
local queue, pumping = {}, false
local MAX_QUEUE = 500

local function RawSend(text, channel, target)
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return true end
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, channel, target)
  if not ok then return true end -- hibás hívás: eldobjuk, nem ismételjük
  local thr = Enum and Enum.SendAddonMessageResult
              and Enum.SendAddonMessageResult.AddonMessageThrottle
  if thr and res == thr then return false end
  GC.stats.sent = GC.stats.sent + 1
  return true
end

local function Pump()
  local item = queue[1]
  if not item then pumping = false return end
  local delay = 0.2
  if RawSend(item.text, item.channel, item.target) then
    table.remove(queue, 1)
  else
    delay = 1.0 -- throttle: várunk, majd újra
  end
  C_Timer.After(delay, Pump)
end

function Comm.Send(text, channel, target)
  if #queue >= MAX_QUEUE then return end
  queue[#queue + 1] = { text = text, channel = channel, target = target }
  if not pumping then
    pumping = true
    C_Timer.After(0.05, Pump)
  end
end

------------------------------------------------------------------------
-- Segédek
------------------------------------------------------------------------
local function CleanName(s)
  s = tostring(s or "")
  s = string.gsub(s, "[^%w%s%-']", "")
  return string.sub(s, 1, 30)
end

-- Kategórianév küldéshez: elválasztó karakterek nélkül, rövidítve
local function CleanCat(s)
  s = tostring(s or "")
  s = string.gsub(s, "[|;,:~]", "")
  return string.sub(s, 1, 32)
end

local function ValidKey(k)
  return type(k) == "string" and #k >= 1 and #k <= 24 and string.match(k, "^%w+$") ~= nil
         and GC.IsKnownKey(k)
end

local function MyRec(key)
  local me = GC.mine
  return me and me.profs[key], me
end

------------------------------------------------------------------------
-- Küldés
------------------------------------------------------------------------
local function DoBroadcastSummary()
  if not IsInGuild() or not GC.me or not GC.members then return end
  local me = GC.mine
  if not me then return end

  local parts = {}
  for key, rec in pairs(me.profs) do
    parts[#parts + 1] = string.format("%s:%d:%d:%d:%d", key,
      rec.skill or 0, rec.max or 0, rec.count or 0, rec.chk or 0)
  end
  if #parts == 0 then return end

  -- 255 bájt alatt maradunk; szükség esetén több üzenetre bontunk
  local cur = {}
  local len = 2
  for _, p in ipairs(parts) do
    if len + #p + 1 > 235 and #cur > 0 then
      Comm.Send("S|" .. table.concat(cur, ";"), "GUILD")
      cur, len = {}, 2
    end
    cur[#cur + 1] = p
    len = len + #p + 1
  end
  if #cur > 0 then Comm.Send("S|" .. table.concat(cur, ";"), "GUILD") end
end

function Comm.BroadcastSummary(delay)
  GC.Debounce("sum", delay or 2, DoBroadcastSummary)
end

function Comm.SendAdd(key, recipeID, rec)
  if not IsInGuild() then return end
  Comm.Send(string.format("A|%s|%d|%d|%d", key, recipeID, rec.skill or 0, rec.max or 0), "GUILD")
  local cat = GC.db and GC.db.cats[recipeID]
  if cat then
    Comm.Send(string.format("C|%s|%s|%d", key, CleanCat(cat), recipeID), "GUILD")
  end
end

-- Saját receptkategóriák küldése egy szakmához (kategóriánként csoportosítva)
function Comm.SendCats(key, channel, target)
  local rec = MyRec(key)
  if not rec or not GC.db then return end

  local groups = {}
  for id in pairs(rec.recipes) do
    local c = GC.db.cats[id]
    if c then
      c = CleanCat(c)
      if c ~= "" then
        local g = groups[c]
        if not g then g = {}; groups[c] = g end
        g[#g + 1] = id
      end
    end
  end

  for cat, ids in pairs(groups) do
    table.sort(ids)
    local hdr = string.format("C|%s|%s|", key, cat)
    local budget = 240 - #hdr
    local cur, curLen = {}, 0
    for _, id in ipairs(ids) do
      local t = tostring(id)
      if curLen + #t + 1 > budget and #cur > 0 then
        Comm.Send(hdr .. table.concat(cur, ","), channel, target)
        cur, curLen = {}, 0
      end
      cur[#cur + 1] = t
      curLen = curLen + #t + 1
    end
    if #cur > 0 then Comm.Send(hdr .. table.concat(cur, ","), channel, target) end
  end
end

function Comm.BroadcastCats(key)
  if not IsInGuild() then return end
  GC.Debounce("cats" .. tostring(key), 3, function() Comm.SendCats(key, "GUILD") end)
end

-- Szakma eldobása: a Guild tagjai töröljék a küldő ilyen szakmáját
function Comm.SendDrop(key)
  if not IsInGuild() then return end
  Comm.Send("D|" .. key, "GUILD")
end

function Comm.SendFull(key, target)
  local rec = MyRec(key)
  if not rec then return end

  local ids = {}
  for id in pairs(rec.recipes) do ids[#ids + 1] = id end
  table.sort(ids)

  local name = CleanName(rec.name)
  local skill, max = rec.skill or 0, rec.max or 0
  local hdrLen = #string.format("F|%s|%d|%d|%d|%d|%s|", key, skill, max, 999, 999, name)
  local budget = 240 - hdrLen

  local chunks, cur, curLen = {}, {}, 0
  for _, id in ipairs(ids) do
    local s = tostring(id)
    if curLen + #s + 1 > budget and #cur > 0 then
      chunks[#chunks + 1] = table.concat(cur, ",")
      cur, curLen = {}, 0
    end
    cur[#cur + 1] = s
    curLen = curLen + #s + 1
  end
  chunks[#chunks + 1] = table.concat(cur, ",")

  for i, c in ipairs(chunks) do
    Comm.Send(string.format("F|%s|%d|%d|%d|%d|%s|%s", key, skill, max, i, #chunks, name, c),
      "WHISPER", target)
  end
  Comm.SendCats(key, "WHISPER", target)
end

-- Teljes lista kérése egy játékostól (kulcsonként 30 mp-es védelem)
local requested = {}
local function Request(sender, key)
  local k = sender .. "|" .. key
  local now = GetTime()
  if requested[k] and now - requested[k] < 30 then return end
  requested[k] = now
  Comm.Send("R|" .. key, "WHISPER", sender)
end

------------------------------------------------------------------------
-- Fogadás
------------------------------------------------------------------------
local inbox = {}       -- [küldő|kulcs] = { total, got, parts, ... }
local served = {}      -- kérések korlátozása

local MAX_RECIPES = 6000

local function HandleSummary(sender, who, body)
  local member = GC.GetMember(who, true)
  if not member then return end
  local changedSkill = false
  local seen = {}
  for entry in string.gmatch(body, "[^;]+") do
    local key, skill, max, count, chk = strsplit(":", entry)
    skill, max, count, chk = tonumber(skill), tonumber(max), tonumber(count), tonumber(chk)
    if ValidKey(key) then seen[key] = true end
    if ValidKey(key) and skill and max and count and chk then
      local rec = member.profs[key]
      if rec then
        if rec.skill ~= skill or rec.max ~= max then
          rec.skill, rec.max = skill, max
          changedSkill = true
        end
      end
      if count > 0 and (not rec or rec.count ~= count or rec.chk ~= chk) then
        Request(sender, key)
      end
    end
  end
  -- Az összegzés a küldő teljes szakmalistája: ami nincs benne, azt eldobta.
  -- Üres / hibás összegzés alapján soha nem törlünk semmit.
  if next(seen) == nil then
    if changedSkill then GC.NotifyDataChanged() end
    return
  end
  for key in pairs(member.profs) do
    if not seen[key] then
      member.profs[key] = nil
      changedSkill = true
    end
  end
  if changedSkill then GC.NotifyDataChanged() end
end

local function HandleDrop(who, body)
  if not ValidKey(body) then return end
  local member = GC.members and GC.members[who]
  if member and member.profs[body] then
    member.profs[body] = nil
    GC.NotifyDataChanged()
  end
end

local function HandleFull(who, body)
  local key, skill, max, part, total, name, ids = strsplit("|", body)
  skill, max, part, total = tonumber(skill), tonumber(max), tonumber(part), tonumber(total)
  if not (ValidKey(key) and skill and max and part and total) then return end
  if total < 1 or total > 400 or part < 1 or part > total then return end

  local ik = who .. "|" .. key
  local box = inbox[ik]
  if not box or box.total ~= total then
    box = { total = total, got = 0, parts = {} }
    inbox[ik] = box
  end
  if not box.parts[part] then
    local set = {}
    for id in string.gmatch(ids or "", "%d+") do set[tonumber(id)] = true end
    box.parts[part] = set
    box.got = box.got + 1
  end
  box.skill, box.max, box.name = skill, max, name

  if box.got == box.total then
    inbox[ik] = nil
    local recipes, n = {}, 0
    for i = 1, box.total do
      for id in pairs(box.parts[i] or {}) do
        n = n + 1
        if n > MAX_RECIPES then return end
        recipes[id] = true
      end
    end
    local member = GC.GetMember(who, true)
    if not member then return end
    local rec = member.profs[key] or {}
    rec.recipes = recipes
    rec.skill, rec.max = box.skill, box.max
    if box.name and box.name ~= "" then rec.name = box.name end
    GC.Recompute(rec)
    member.profs[key] = rec
    GC.NotifyDataChanged()
  end
end

local function HandleAdd(sender, who, body)
  local key, id, skill, max = strsplit("|", body)
  id, skill, max = tonumber(id), tonumber(skill), tonumber(max)
  if not (ValidKey(key) and id and skill and max) then return end

  local member = GC.GetMember(who, true)
  if not member then return end
  local rec = member.profs[key]
  if rec then
    if not rec.recipes[id] then
      rec.recipes[id] = true
      GC.Recompute(rec)
    end
    if skill > 0 then rec.skill = skill end
    if max > 0 then rec.max = max end
    GC.NotifyDataChanged()
  else
    Request(sender, key) -- még nem ismerjük ezt a szakmát: teljes lista kell
  end
end

local function HandleCats(body)
  local key, cat, ids = strsplit("|", body)
  if not ValidKey(key) or type(cat) ~= "string" or cat == "" or #cat > 32 then return end
  local cats = GC.db and GC.db.cats
  if not cats then return end
  local count, changed = 0, false
  for idStr in string.gmatch(ids or "", "%d+") do
    local id = tonumber(idStr)
    count = count + 1
    if count > 200 then break end
    if id and id > 0 and id < 100000000 and cats[id] ~= cat then
      cats[id] = cat
      changed = true
    end
  end
  if changed then GC.NotifyDataChanged() end
end

local function OnAddon(prefix, text, channel, sender)
  if prefix ~= PREFIX or type(text) ~= "string" or type(sender) ~= "string" then return end
  if not GC.db or not GC.members then return end
  local who = GC.ShortName(sender)
  if not who or who == GC.me then return end
  -- saját üzenet visszhangja más névalakban is kiszűrendő
  local fullMe = GetUnitName and GetUnitName("player", true)
  if fullMe and sender == fullMe then return end
  GC.stats.recv = GC.stats.recv + 1
  GC.stats.last = string.format("%s (%s, %s)", who, string.sub(text, 1, 1), tostring(channel))

  -- Címzett-üzenet (WHISPER) csak Guild tagtól fogadható el
  if channel == "WHISPER" and GC.rosterLoaded and not GC.roster[who] then return end

  local cmd = string.sub(text, 1, 1)
  local body = string.sub(text, 3)

  if channel == "GUILD" then
    if cmd == "S" then
      HandleSummary(sender, who, body)
    elseif cmd == "A" then
      HandleAdd(sender, who, body)
    elseif cmd == "C" then
      HandleCats(body)
    elseif cmd == "D" then
      HandleDrop(who, body)
    elseif cmd == "Q" then
      -- Mindenki válaszol, de szétszórt időzítéssel (nincs egyszerre-áradat)
      Comm.BroadcastSummary(math.random(2, 15))
    end
  elseif channel == "WHISPER" then
    if cmd == "F" then
      HandleFull(who, body)
    elseif cmd == "C" then
      HandleCats(body)
    elseif cmd == "R" then
      local key = body
      if ValidKey(key) then
        local k = who .. "|" .. key
        local now = GetTime()
        if not served[k] or now - served[k] > 20 then
          served[k] = now
          Comm.SendFull(key, sender)
        end
      end
    end
  end
end

GC:On("CHAT_MSG_ADDON", OnAddon)

------------------------------------------------------------------------
-- Belépéskor és kézi szinkron
------------------------------------------------------------------------
-- A Guild azonosítása után (Core hívja): egyszer / Guild / munkamenet
local startedFor
function Comm.OnGuildResolved(key)
  if startedFor == key then return end
  startedFor = key
  C_Timer.After(5, function()
    if not IsInGuild() or GC.guildKey ~= key then return end
    Comm.Send("Q", "GUILD")
    Comm.BroadcastSummary(math.random(3, 12))
  end)
end

local lastManual = 0
function Comm.ManualSync()
  if not IsInGuild() then
    GC.Print(L.NOT_IN_GUILD)
    return
  end
  local now = GetTime()
  if now - lastManual < 60 then
    GC.Print(string.format(L.SYNC_WAIT, math.ceil(60 - (now - lastManual))))
    return false
  end
  lastManual = now
  GC.RequestRoster()
  Comm.Send("Q", "GUILD")
  Comm.BroadcastSummary(1)
  GC.Print(L.SYNC_SENT)
  return true
end
