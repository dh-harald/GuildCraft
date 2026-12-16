--[[
  GuildCraft – UI.lua
  Lekerekített, sötét "AAA" felület – minden szöveg magyar.

  Nézetek:
    * Főképernyő: nagy, Google-szerű keresőmező + szakmacsempék (ikonok)
    * Szakma nézet: az adott szakma craftolói csempékben (szinttel); az
      offline-ok az offline-kapcsolótól függően, szürkén, whisper nélkül
    * Játékos nézet: egy craftoló receptjei kategóriák szerint, kereséssel
    * Lista nézet (kereséskor): bal oldalon a receptek, jobb oldalon az adott recept
      craftolói (online = zöld, kattintható; offline = szürke, nem kattintható)

  A saját karakterek (te és a többi karaktered) mindenhol kékek, elöl állnak,
  whispert nem kapnak, és az offline-kapcsoló nem rejti el őket.

  A lekerekítés külső textúrafájl nélkül készül: a sarkokat 1 pixeles
  csíkokból építjük fel (BuildShape), így tetszőleges méretre skálázódik.
]]

local ADDON_NAME, GC = ...
local L = GC.L
local UI = {}
GC.UI = UI

------------------------------------------------------------------------
-- Színek, méretek
------------------------------------------------------------------------
local C = {
  bg         = { 0.071, 0.078, 0.094, 0.92 },   -- #121418, ~92%
  edge       = { 0.17, 0.19, 0.23, 1 },
  panel      = { 0.050, 0.056, 0.070, 0.80 },
  input      = { 0.100, 0.110, 0.135, 1 },
  row        = { 0.105, 0.115, 0.140, 0.90 },
  rowHover   = { 0.150, 0.165, 0.205, 0.95 },
  rowSel     = { 0.200, 0.145, 0.105, 1.00 },
  rowSelHov  = { 0.250, 0.175, 0.115, 1.00 },
  online     = { 0.075, 0.170, 0.115, 0.95 },
  onlineHov  = { 0.100, 0.230, 0.150, 1.00 },
  offline    = { 0.080, 0.085, 0.100, 0.70 },
  offlineHov = { 0.125, 0.130, 0.155, 0.90 },
  own        = { 0.065, 0.110, 0.200, 0.95 },   -- saját karakter (kék)
  ownHov     = { 0.090, 0.150, 0.270, 1.00 },
  blue       = { 0.45, 0.70, 1.00, 1 },
  none       = { 0, 0, 0, 0 },
  btn        = { 0.150, 0.165, 0.205, 1 },
  btnHover   = { 0.210, 0.230, 0.285, 1 },
  accentBtn  = { 0.78, 0.36, 0.08, 1 },
  accentHov  = { 0.95, 0.46, 0.12, 1 },
  closeHov   = { 0.70, 0.18, 0.18, 1 },
  tile       = { 0.105, 0.115, 0.140, 0.95 },
  tileHover  = { 0.190, 0.140, 0.100, 1.00 },
  accent     = { 1.00, 0.48, 0.10, 1 },
  green      = { 0.38, 0.88, 0.52, 1 },
  text       = { 0.92, 0.93, 0.95, 1 },
  dim        = { 0.56, 0.59, 0.65, 1 },
  gray       = { 0.42, 0.45, 0.50, 1 },
  head       = { 0.135, 0.120, 0.105, 1.00 },   -- kategória fejléc
  headHover  = { 0.200, 0.150, 0.105, 1.00 },
}

local FRAME_W, FRAME_H = 820, 580
local ROW_PITCH_L, ROW_H_L, ROWS_L = 42, 38, 9
local ROW_PITCH_R, ROW_H_R, ROWS_R = 44, 40, 8

local PROF_ICONS = {
  ALCHEMY        = "Interface\\Icons\\Trade_Alchemy",
  BLACKSMITHING  = "Interface\\Icons\\Trade_BlackSmithing",
  ENCHANTING     = "Interface\\Icons\\Trade_Engraving",
  ENGINEERING    = "Interface\\Icons\\Trade_Engineering",
  LEATHERWORKING = "Interface\\Icons\\Trade_LeatherWorking",
  TAILORING      = "Interface\\Icons\\Trade_Tailoring",
  COOKING        = "Interface\\Icons\\INV_Misc_Food_15",
  MINING         = "Interface\\Icons\\Trade_Mining",
}

------------------------------------------------------------------------
-- Tooltip segédek: az ő / ű betűket a játék tooltip-betűtípusa nem ismeri
------------------------------------------------------------------------
local function TipLine(text, ...) GameTooltip:AddLine(GC.Safe(text), ...) end
local function TipDouble(a, b, ...) GameTooltip:AddDoubleLine(GC.Safe(a), GC.Safe(b), ...) end

------------------------------------------------------------------------
-- Betűtípus (az Arial Narrow ismeri az ő / ű betűket)
------------------------------------------------------------------------
local FONT_MAIN = "Fonts\\ARIALN.TTF"

local function SetFont(obj, size, flags)
  local ok = obj:SetFont(FONT_MAIN, size, flags or "")
  if ok == false then obj:SetFont(STANDARD_TEXT_FONT, size, flags or "") end
end

local function NewText(parent, size, color, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  SetFont(fs, size)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetJustifyV("MIDDLE")
  fs:SetWordWrap(false)
  local c = color or C.text
  fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
  return fs
end

local function SetColor(fs, c, alpha)
  fs:SetTextColor(c[1], c[2], c[3], alpha or c[4] or 1)
end

local function ClassColor(class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if c then return c.r, c.g, c.b end
  return 0.9, 0.9, 0.9
end

------------------------------------------------------------------------
-- Lekerekített alakzat csíkokból
------------------------------------------------------------------------
local function BuildShape(f, r, inset, sub)
  local tex = {}
  local function new()
    local t = f:CreateTexture(nil, "BACKGROUND", nil, sub)
    tex[#tex + 1] = t
    return t
  end
  r = math.max(0, math.floor(r))

  local mid = new()
  mid:SetPoint("TOPLEFT", f, "TOPLEFT", inset, -(inset + r))
  mid:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, inset + r)

  for i = 0, r - 1 do
    local dy = r - i - 0.5
    local off = inset + math.floor((r - math.sqrt(r * r - dy * dy)) + 0.5)

    local top = new()
    top:SetPoint("TOPLEFT", f, "TOPLEFT", off, -(inset + i))
    top:SetPoint("TOPRIGHT", f, "TOPRIGHT", -off, -(inset + i))
    top:SetHeight(1)

    local bot = new()
    bot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", off, inset + i)
    bot:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -off, inset + i)
    bot:SetHeight(1)
  end
  return tex
end

-- Lekerekített háttér (és opcionális 1 px-es keret) rárakása egy keretre
function UI.Skin(f, r, fill, edge)
  f.fillTex = BuildShape(f, edge and (r - 1) or r, edge and 1 or 0, 1)
  if edge then f.edgeTex = BuildShape(f, r, 0, 0) end

  function f:SetFillColor(cr, cg, cb, ca)
    local t = self.fillTex
    for i = 1, #t do t[i]:SetColorTexture(cr, cg, cb, ca) end
  end
  function f:SetEdgeColor(cr, cg, cb, ca)
    local t = self.edgeTex
    if not t then return end
    for i = 1, #t do t[i]:SetColorTexture(cr, cg, cb, ca) end
  end

  f:SetFillColor(fill[1], fill[2], fill[3], fill[4])
  if edge then f:SetEdgeColor(edge[1], edge[2], edge[3], edge[4]) end
  return f
end

------------------------------------------------------------------------
-- Finom (animált) hover
------------------------------------------------------------------------
local function lerpColor(a, b, t)
  return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t,
         a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t
end

local function HoverStep(self, dt)
  local d = self.ht - self.hp
  if math.abs(d) < 0.02 then
    self.hp = self.ht
    self:ApplyColor()
    self:SetScript("OnUpdate", nil)
    return
  end
  self.hp = self.hp + d * math.min(1, dt * 16)
  self:ApplyColor()
end

function UI.Hoverable(btn)
  btn.hp, btn.ht = 0, 0
  btn.baseC = btn.baseC or C.row
  btn.hoverC = btn.hoverC or C.rowHover
  function btn:ApplyColor()
    self:SetFillColor(lerpColor(self.baseC, self.hoverC, self.hp))
  end
  btn:HookScript("OnEnter", function(self)
    self.ht = 1
    self:SetScript("OnUpdate", HoverStep)
  end)
  btn:HookScript("OnLeave", function(self)
    self.ht = 0
    self:SetScript("OnUpdate", HoverStep)
  end)
end

function UI.NewButton(parent, w, h, text, opts)
  opts = opts or {}
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  UI.Skin(b, opts.radius or 6, opts.base or C.btn)
  b.baseC  = opts.base or C.btn
  b.hoverC = opts.hover or C.btnHover
  b.label = NewText(b, opts.size or 13, opts.color or C.text, "CENTER")
  b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.label:SetText(text or "")
  UI.Hoverable(b)
  b:ApplyColor()
  return b
end

------------------------------------------------------------------------
-- Virtuális lista saját görgetősávval
------------------------------------------------------------------------
function UI.NewList(parent, rowW, pitch, nRows, rowH, createRow, updateRow, step)
  local list = CreateFrame("Frame", nil, parent)
  list:SetSize(rowW + 12, pitch * nRows)
  list.rows, list.data, list.offset, list.nRows = {}, {}, 0, nRows
  step = step or 2

  for i = 1, nRows do
    local row = createRow(list)
    row:SetSize(rowW, rowH)
    row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(i - 1) * pitch)
    list.rows[i] = row
  end

  local track = CreateFrame("Frame", nil, list)
  track:SetWidth(6)
  track:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, 0)
  track:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", 0, 0)
  UI.Skin(track, 3, { 1, 1, 1, 0.05 })

  local thumb = CreateFrame("Button", nil, track)
  thumb:SetWidth(6)
  UI.Skin(thumb, 3, { 1, 1, 1, 0.22 })
  thumb:HookScript("OnEnter", function(s) s:SetFillColor(1, 0.48, 0.10, 0.9) end)
  thumb:HookScript("OnLeave", function(s)
    if not s.dragging then s:SetFillColor(1, 1, 1, 0.22) end
  end)
  list.track, list.thumb = track, thumb

  local trackH = pitch * nRows

  local function maxOffset() return math.max(0, #list.data - nRows) end

  local function layoutThumb()
    local total = #list.data
    if total <= nRows then
      track:Hide()
      return
    end
    track:Show()
    local th = math.max(24, trackH * nRows / total)
    local y = 0
    if maxOffset() > 0 then y = (list.offset / maxOffset()) * (trackH - th) end
    thumb:SetHeight(th)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOP", track, "TOP", 0, -y)
  end

  function list:Refresh()
    for i = 1, nRows do
      updateRow(self.rows[i], self.data[self.offset + i], self.offset + i)
    end
    layoutThumb()
  end

  function list:SetOffset(o)
    o = math.max(0, math.min(maxOffset(), math.floor(o + 0.5)))
    if o ~= self.offset then
      self.offset = o
      self:Refresh()
    else
      layoutThumb()
    end
  end

  function list:SetData(data, reset)
    self.data = data or {}
    if reset then self.offset = 0 end
    if self.offset > maxOffset() then self.offset = maxOffset() end
    self:Refresh()
  end

  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(self, delta)
    self:SetOffset(self.offset - delta * step)
  end)

  thumb:SetScript("OnMouseDown", function(self, button)
    if button ~= "LeftButton" then return end
    local _, cy = GetCursorPosition()
    local scale = self:GetEffectiveScale()
    self.grab = self:GetTop() - cy / scale
    self.dragging = true
    self:SetScript("OnUpdate", function(s)
      local _, cy2 = GetCursorPosition()
      local top = cy2 / s:GetEffectiveScale() + s.grab
      local y = track:GetTop() - top
      local span = trackH - s:GetHeight()
      if span > 0 then list:SetOffset((y / span) * maxOffset()) end
    end)
  end)
  thumb:SetScript("OnMouseUp", function(self)
    self.dragging = false
    self:SetScript("OnUpdate", nil)
    if not self:IsMouseOver() then self:SetFillColor(1, 1, 1, 0.22) end
  end)

  return list
end

------------------------------------------------------------------------
-- Szakma-beolvasás kattintás előkészítése (secure gombokhoz)
-- Egy kattintás = egy szakma megnyitása; az addon beolvassa és bezárja.
------------------------------------------------------------------------
local function PrepareScan(self, down, attr)
  local useDown = type(GetCVarBool) == "function" and GetCVarBool("ActionButtonUseKeyDown") or false
  if (down and true or false) ~= (useDown and true or false) then return end
  if InCombatLockdown() then
    self:SetAttribute(attr, nil)
    GC.Print(L.SCAN_COMBAT)
    return
  end
  local p, idx, total = GC.NextStepProfession()
  if not p then
    self:SetAttribute(attr, nil)
    GC.scannedSession = {}
    if total == 0 then GC.Print(L.SCAN_NONE) else GC.Print(L.SCAN_ALL_DONE) end
    return
  end
  self:SetAttribute(attr, GC.SpellNameFor(p))
  GC.StepScanBegin(p, idx, total)
end

------------------------------------------------------------------------
-- Whisper
------------------------------------------------------------------------
local function OpenChat(text)
  local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or _G.ChatFrame_OpenChat
  if type(open) == "function" then
    open(text)
    return
  end
  local eb = _G.ChatEdit_ChooseBoxForSend and _G.ChatEdit_ChooseBoxForSend()
  if eb and _G.ChatEdit_ActivateChat then
    _G.ChatEdit_ActivateChat(eb)
    eb:SetText(text)
  end
end

-- recipeId nélkül általános üzenet; recept esetén mindig linkkel
function UI.Whisper(name, recipeId)
  if name == GC.me then
    GC.Print(L.WHISPER_SELF)
    return
  end
  local ci = GC.Crafters()[name]
  if ci and ci.own then
    GC.Print(string.format(L.WHISPER_OWN, name))
    return
  end
  local info = GC.roster[name]
  if not (info and info.online) then
    GC.Print(string.format(L.WHISPER_OFFLINE, name))
    return
  end
  local text
  if recipeId then
    local ref = GC.RecipeItemLink(recipeId) or ("[" .. GC.RecipeNameSafe(recipeId) .. "]")
    text = string.format(L.WHISPER_RECIPE, name, ref)
  else
    text = string.format(L.WHISPER_GENERIC, name)
  end
  OpenChat(text)
end

------------------------------------------------------------------------
-- Bal oldali sorok (receptek)
------------------------------------------------------------------------
local function CreateRecipeRow(parent)
  local row = CreateFrame("Button", nil, parent)
  UI.Skin(row, 6, C.row)
  row.baseC, row.hoverC = C.row, C.rowHover
  UI.Hoverable(row)

  row.bar = row:CreateTexture(nil, "ARTWORK")
  row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -8)
  row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 6, 8)
  row.bar:SetWidth(3)

  row.name = NewText(row, 14, C.text)
  row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 18, -5)
  row.name:SetSize(250, 16)

  row.sub = NewText(row, 11, C.dim)
  row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 18, -21)
  row.sub:SetSize(250, 13)

  row.count = NewText(row, 12, C.green, "RIGHT")
  row.count:SetPoint("RIGHT", row, "RIGHT", -10, 0)
  row.count:SetSize(100, 16)

  row:SetScript("OnClick", function(self)
    if self.entry then UI.SelectRecipe(self.entry) end
  end)
  row:HookScript("OnEnter", function(self)
    local e = self.entry
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local ok = GameTooltip.SetSpellByID and pcall(GameTooltip.SetSpellByID, GameTooltip, e.id)
    if not ok then
      GameTooltip:ClearLines()
      TipLine(e.name, 1, 1, 1)
    end
    GameTooltip:Show()
  end)
  row:HookScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

local function CrafterPreview(e)
  local list = GC.EntryCrafters(e)
  local names = {}
  for i = 1, math.min(3, #list) do names[#names + 1] = list[i].name end
  local s = table.concat(names, ", ")
  if #list > 3 then s = s .. " " .. string.format(L.MORE, #list - 3) end
  return s
end

local function UpdateRecipeRow(row, e)
  if not e then
    row.entry = nil
    row:Hide()
    return
  end
  row:Show()
  row.entry = e

  local selected = (UI.selectedKey == e.key .. ":" .. e.id)
  if selected then
    row.baseC, row.hoverC = C.rowSel, C.rowSelHov
  else
    row.baseC, row.hoverC = C.row, C.rowHover
  end
  row:ApplyColor()

  row.name:SetText(e.name)
  row.sub:SetText(CrafterPreview(e))
  if e.own then
    -- valamelyik saját karakterednek megvan: kék
    row.bar:SetColorTexture(C.blue[1], C.blue[2], C.blue[3], 1)
    SetColor(row.name, C.text)
    row.count:SetText(L.OWN_HAVE)
    SetColor(row.count, C.blue)
  elseif (e.onlineCount or 0) > 0 then
    row.bar:SetColorTexture(C.green[1], C.green[2], C.green[3], 1)
    SetColor(row.name, C.text)
    row.count:SetText(string.format(L.ONLINE_COUNT, e.onlineCount))
    SetColor(row.count, C.green)
  else
    row.bar:SetColorTexture(0.30, 0.32, 0.36, 1)
    SetColor(row.name, C.dim)
    row.count:SetText(L.NO_ONLINE)
    SetColor(row.count, C.gray)
  end
end

------------------------------------------------------------------------
-- Jobb oldali sorok (craftolók)
------------------------------------------------------------------------
local function CreateCrafterRow(parent)
  local row = CreateFrame("Button", nil, parent)
  UI.Skin(row, 6, C.row)
  row.baseC, row.hoverC = C.row, C.rowHover
  UI.Hoverable(row)

  row.bar = row:CreateTexture(nil, "ARTWORK")
  row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -9)
  row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 6, 9)
  row.bar:SetWidth(3)

  row.name = NewText(row, 14, C.text)
  row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 18, -6)
  row.name:SetSize(170, 16)

  row.info = NewText(row, 11, C.dim)
  row.info:SetPoint("TOPLEFT", row, "TOPLEFT", 18, -23)
  row.info:SetSize(170, 13)

  row.state = NewText(row, 12, C.gray, "RIGHT")
  row.state:SetPoint("RIGHT", row, "RIGHT", -12, 0)
  row.state:SetSize(80, 16)

  row.whisper = UI.NewButton(row, 82, 26, L.WHISPER,
    { radius = 5, base = C.accentBtn, hover = C.accentHov, size = 12 })
  row.whisper:SetPoint("RIGHT", row, "RIGHT", -8, 0)
  row.whisper:SetScript("OnClick", function(self)
    local r = self:GetParent()
    if r.crafter and UI.selectedEntry then UI.Whisper(r.crafter.name, UI.selectedEntry.id) end
  end)

  row:SetScript("OnClick", function(self)
    local c = self.crafter
    if c and c.online and not c.isSelf and UI.selectedEntry then
      UI.Whisper(c.name, UI.selectedEntry.id)
    end
  end)
  row:HookScript("OnEnter", function(self)
    local c = self.crafter
    if not (c and c.online and not c.isSelf) then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    TipLine(L.WHISPER, 1, 0.48, 0.1)
    TipLine(L.WHISPER_TIP, 0.9, 0.9, 0.9, true)
    GameTooltip:Show()
  end)
  row:HookScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

local function UpdateCrafterRow(row, c)
  if not c then
    row.crafter = nil
    row:Hide()
    return
  end
  row:Show()
  row.crafter = c

  local label = c.name
  if c.isSelf then label = label .. L.YOU end
  if c.online then
    if c.status == 1 then label = label .. L.AFK
    elseif c.status == 2 then label = label .. L.DND end
  end
  row.name:SetText(label)

  local r, g, b = ClassColor(c.class)
  if (c.max or 0) > 0 then
    row.info:SetText(string.format("%d/%d", c.skill or 0, c.max))
  else
    row.info:SetText("")
  end

  if c.own or c.isSelf then
    -- SAJÁT KARAKTER (te is): kék, NEM kattintható, whisper nincs
    row.name:SetTextColor(r, g, b, 1)
    SetColor(row.info, C.dim)
    row.bar:SetColorTexture(C.blue[1], C.blue[2], C.blue[3], 1)
    row.baseC, row.hoverC = C.own, C.own
    row:EnableMouse(false)
    row.whisper:Hide()
    row.state:SetText(c.isSelf and L.STATE_YOU or L.STATE_OWN)
    SetColor(row.state, C.blue)
  elseif c.online then
    -- ONLINE: zöld, kattintható
    row.name:SetTextColor(r, g, b, 1)
    SetColor(row.info, C.dim)
    row.bar:SetColorTexture(C.green[1], C.green[2], C.green[3], 1)
    row.baseC, row.hoverC = C.online, C.onlineHov
    row:EnableMouse(true)
    row.whisper:Show()
    row.state:SetText("")
  else
    -- OFFLINE: szürke, NEM kattintható
    row.name:SetTextColor(0.5, 0.5, 0.54, 1)
    SetColor(row.info, C.gray)
    row.bar:SetColorTexture(0.30, 0.32, 0.36, 1)
    row.baseC, row.hoverC = C.offline, C.offline
    row:EnableMouse(false)
    row.whisper:Hide()
    row.state:SetText(L.STATE_OFFLINE)
    SetColor(row.state, C.gray)
  end
  row.hp, row.ht = 0, 0
  row:SetScript("OnUpdate", nil)
  row:ApplyColor()
end

------------------------------------------------------------------------
-- Crafter-csempék ("dominók") egy szakmához: soronként 4 csempe
------------------------------------------------------------------------
local TILES_PER_ROW, TILE_W, TILE_H, TILE_GAP = 4, 178, 86, 12

local function CreateCrafterTile(parent, i)
  local t = CreateFrame("Button", nil, parent)
  t:SetSize(TILE_W, TILE_H)
  t:SetPoint("TOPLEFT", parent, "TOPLEFT", (i - 1) * (TILE_W + TILE_GAP), 0)
  UI.Skin(t, 10, C.online, C.edge)
  t.baseC, t.hoverC = C.online, C.onlineHov
  UI.Hoverable(t)
  t:ApplyColor()

  t.dot = t:CreateTexture(nil, "ARTWORK")
  t.dot:SetPoint("TOPLEFT", t, "TOPLEFT", 6, -12)
  t.dot:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 6, 12)
  t.dot:SetWidth(3)
  t.dot:SetColorTexture(C.green[1], C.green[2], C.green[3], 1)

  t.name = NewText(t, 14, C.text)
  t.name:SetPoint("TOPLEFT", t, "TOPLEFT", 16, -10)
  t.name:SetSize(152, 16)

  t.level = NewText(t, 12, C.text)
  t.level:SetPoint("TOPLEFT", t, "TOPLEFT", 16, -30)
  t.level:SetSize(152, 14)

  t.barBg = t:CreateTexture(nil, "ARTWORK")
  t.barBg:SetPoint("TOPLEFT", t, "TOPLEFT", 16, -52)
  t.barBg:SetSize(150, 4)
  t.barBg:SetColorTexture(1, 1, 1, 0.10)

  t.barFill = t:CreateTexture(nil, "OVERLAY")
  t.barFill:SetPoint("TOPLEFT", t, "TOPLEFT", 16, -52)
  t.barFill:SetHeight(4)
  t.barFill:SetColorTexture(C.green[1], C.green[2], C.green[3], 1)

  t.rec = NewText(t, 11, C.dim)
  t.rec:SetPoint("TOPLEFT", t, "TOPLEFT", 16, -62)
  t.rec:SetSize(152, 13)

  t:HookScript("OnEnter", function(self)
    self:SetEdgeColor(C.accent[1], C.accent[2], C.accent[3], 1)
  end)
  t:HookScript("OnLeave", function(self)
    self:SetEdgeColor(C.edge[1], C.edge[2], C.edge[3], C.edge[4])
  end)
  t:SetScript("OnClick", function(self)
    if self.crafter then UI.OpenPlayer(self.crafter.name) end
  end)
  return t
end

local function CreateTileRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row.tiles = {}
  for i = 1, TILES_PER_ROW do row.tiles[i] = CreateCrafterTile(row, i) end
  return row
end

-- A saját karakter (te is) csempéje kék, az offline crafteré szürke; mindegyik
-- kattintható: a receptjei megnézhetők, whisper-lehetőség a játékos nézetben
-- csak online guildtagnak jelenik meg.
local function FillCrafterTile(t, c)
  t.crafter = c
  t:Show()

  local label = c.name
  if c.isSelf then label = label .. L.YOU end
  if c.online then
    if c.status == 1 then label = label .. L.AFK
    elseif c.status == 2 then label = label .. L.DND end
  end
  t.name:SetText(label)
  if c.own or c.isSelf then
    t.name:SetTextColor(ClassColor(c.class))
    SetColor(t.level, C.text)
    t.dot:SetColorTexture(C.blue[1], C.blue[2], C.blue[3], 1)
    t.barFill:SetColorTexture(C.blue[1], C.blue[2], C.blue[3], 1)
    t.baseC, t.hoverC = C.own, C.ownHov
  elseif c.online then
    t.name:SetTextColor(ClassColor(c.class))
    SetColor(t.level, C.text)
    t.dot:SetColorTexture(C.green[1], C.green[2], C.green[3], 1)
    t.barFill:SetColorTexture(C.green[1], C.green[2], C.green[3], 1)
    t.baseC, t.hoverC = C.online, C.onlineHov
  else
    t.name:SetTextColor(0.5, 0.5, 0.54, 1)
    SetColor(t.level, C.gray)
    t.dot:SetColorTexture(0.30, 0.32, 0.36, 1)
    t.barFill:SetColorTexture(0.30, 0.32, 0.36, 1)
    t.baseC, t.hoverC = C.offline, C.offlineHov
  end

  local frac = 0
  if (c.max or 0) > 0 then
    t.level:SetText(string.format(L.TILE_LEVEL, c.skill or 0, c.max))
    frac = math.min(1, (c.skill or 0) / c.max)
  else
    t.level:SetText(L.TILE_LEVEL_UNK)
  end
  if frac > 0 then
    t.barFill:SetWidth(math.max(2, 150 * frac))
    t.barFill:Show()
  else
    t.barFill:Hide()
  end
  local fmt = L.TILE_RECIPES_OFF
  if c.own or c.isSelf then fmt = L.TILE_RECIPES_OWN
  elseif c.online then fmt = L.TILE_RECIPES end
  t.rec:SetText(string.format(fmt, c.count or 0))

  t.hp, t.ht = 0, 0
  t:SetScript("OnUpdate", nil)
  t:ApplyColor()
end

local function UpdateTileRow(row, chunk)
  if not chunk then
    row:Hide()
    return
  end
  row:Show()
  for i = 1, TILES_PER_ROW do
    local t, c = row.tiles[i], chunk[i]
    if c then
      FillCrafterTile(t, c)
    else
      t.crafter = nil
      t:Hide()
    end
  end
end

------------------------------------------------------------------------
-- Egy játékos receptjei: kategória-fejlécek + receptsorok
------------------------------------------------------------------------
local function CreatePlayerRow(parent)
  local row = CreateFrame("Button", nil, parent)
  UI.Skin(row, 6, C.row)
  row.baseC, row.hoverC = C.row, C.rowHover
  UI.Hoverable(row)

  row.arrow = row:CreateTexture(nil, "ARTWORK")
  row.arrow:SetSize(14, 14)
  row.arrow:SetPoint("LEFT", row, "LEFT", 10, 0)

  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(24, 24)
  row.icon:SetPoint("LEFT", row, "LEFT", 14, 0)
  row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  row.name = NewText(row, 14, C.text)
  row.hint = NewText(row, 12, C.gray, "RIGHT")
  row.hint:SetPoint("RIGHT", row, "RIGHT", -12, 0)
  row.hint:SetSize(110, 16)

  row:SetScript("OnClick", function(self)
    local d = self.data
    if not d then return end
    if d.header then
      UI.collapsed = UI.collapsed or {}
      UI.collapsed[d.cat] = (not UI.collapsed[d.cat]) or nil
      UI.Refresh()
    elseif self.canWhisper and UI.playerName then
      UI.Whisper(UI.playerName, d.id)
    end
  end)
  row:HookScript("OnEnter", function(self)
    local d = self.data
    if not d then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if d.header then
      TipLine(L.CAT_TOGGLE_TIP, 0.9, 0.9, 0.9, true)
    else
      local ok = GameTooltip.SetSpellByID and pcall(GameTooltip.SetSpellByID, GameTooltip, d.id)
      if not ok then
        GameTooltip:ClearLines()
        TipLine(d.name, 1, 1, 1)
      end
      if self.canWhisper then TipLine(L.PLAYER_HINT, 1, 0.48, 0.1) end
    end
    GameTooltip:Show()
  end)
  row:HookScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

local function SpellIcon(id)
  local tex
  if C_Spell and C_Spell.GetSpellTexture then
    local ok, r = pcall(C_Spell.GetSpellTexture, id)
    if ok then tex = r end
  elseif type(_G.GetSpellTexture) == "function" then
    local ok, r = pcall(_G.GetSpellTexture, id)
    if ok then tex = r end
  end
  return tex
end

local function UpdatePlayerRow(row, d)
  if not d then
    row.data = nil
    row:Hide()
    return
  end
  row:Show()
  row.data = d

  row.name:ClearAllPoints()
  if d.header then
    row.baseC, row.hoverC = C.head, C.headHover
    row.icon:Hide()
    row.arrow:Show()
    row.arrow:SetTexture(d.closed and "Interface\\Buttons\\UI-PlusButton-Up"
                                   or "Interface\\Buttons\\UI-MinusButton-Up")
    row.name:SetPoint("LEFT", row, "LEFT", 32, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", -120, 0)
    row.name:SetText(d.cat)
    SetColor(row.name, C.accent)
    row.hint:SetText(string.format(L.TILE_RECIPES, d.n))
    SetColor(row.hint, C.dim)
    row.canWhisper = false
  else
    row.arrow:Hide()
    local tex = SpellIcon(d.id)
    if tex then
      row.icon:SetTexture(tex)
      row.icon:Show()
    else
      row.icon:Hide()
    end
    row.name:SetPoint("LEFT", row, "LEFT", 48, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", -120, 0)
    row.name:SetText(d.name)
    local can = UI.playerOnline and (UI.playerName ~= GC.me)
    row.canWhisper = can and true or false
    if can then
      row.baseC, row.hoverC = C.row, C.rowHover
      SetColor(row.name, C.text)
      row.hint:SetText(L.WHISPER)
      SetColor(row.hint, C.green)
    else
      row.baseC, row.hoverC = C.row, C.row
      SetColor(row.name, UI.playerOnline and C.text or C.dim)
      row.hint:SetText("")
    end
  end
  row.hp, row.ht = 0, 0
  row:SetScript("OnUpdate", nil)
  row:ApplyColor()
end

------------------------------------------------------------------------
-- Szakmacsempék (főképernyő)
------------------------------------------------------------------------
local function CreateTile(parent, key, x, y)
  local t = CreateFrame("Button", nil, parent)
  t:SetSize(170, 120)
  t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  UI.Skin(t, 12, C.tile, C.edge)
  t.baseC, t.hoverC = C.tile, C.tileHover
  UI.Hoverable(t)
  t:ApplyColor()

  t.icon = t:CreateTexture(nil, "ARTWORK")
  t.icon:SetSize(48, 48)
  t.icon:SetPoint("TOP", t, "TOP", 0, -14)
  t.icon:SetTexture(PROF_ICONS[key])
  t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  t.name = NewText(t, 15, C.text, "CENTER")
  t.name:SetPoint("TOP", t, "TOP", 0, -70)
  t.name:SetSize(160, 18)
  t.name:SetText(GC.ProfName(key))

  t.sub = NewText(t, 11, C.dim, "CENTER")
  t.sub:SetPoint("TOP", t, "TOP", 0, -92)
  t.sub:SetSize(160, 14)

  t:HookScript("OnEnter", function(self)
    self:SetEdgeColor(C.accent[1], C.accent[2], C.accent[3], 1)
  end)
  t:HookScript("OnLeave", function(self)
    self:SetEdgeColor(C.edge[1], C.edge[2], C.edge[3], C.edge[4])
  end)
  t:SetScript("OnClick", function() UI.OpenProfession(key) end)
  return t
end

------------------------------------------------------------------------
-- Nézetváltás / frissítés
------------------------------------------------------------------------
local function GuildText()
  if GC.guildName then return string.format(L.GUILD_DB, GC.guildName) end
  if IsInGuild() then return L.GUILD_LOADING end
  return L.NOT_IN_GUILD
end

function UI.UpdateHideButton()
  local b = UI.hideBtn
  if not b then return end
  if GC.db.ui.hideOffline then
    b.label:SetText(L.OFFLINE_HIDDEN)
    SetColor(b.label, C.accent)
  else
    b.label:SetText(L.OFFLINE_SHOWN)
    SetColor(b.label, C.text)
  end
end

function UI.SetHideOffline(hide)
  GC.db.ui.hideOffline = hide and true or false
  UI.UpdateHideButton()
  UI.resetScroll = true
  UI.Refresh()
end

-- A keresőmező átrendezése főképernyő / lista nézet szerint
function UI.LayoutSearch(home)
  if UI.layoutHome == home then return end
  UI.layoutHome = home
  local sb, eb, f = UI.searchBox, UI.search, UI.frame
  sb:ClearAllPoints()
  if home then
    sb:SetSize(560, 46)
    sb:SetPoint("TOP", f, "TOP", 0, -158)
    SetFont(eb, 17)
    SetFont(UI.placeholder, 17)
  else
    sb:SetPoint("TOPLEFT", f, "TOPLEFT", 120, -58)
    sb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -58)
    sb:SetHeight(36)
    SetFont(eb, 14)
    SetFont(UI.placeholder, 14)
  end
end

function UI.UpdatePlaceholder()
  local key = UI.profKey
  if UI.playerName then
    UI.placeholder:SetText(string.format(L.SEARCH_HINT_PLAYER, UI.playerName))
  elseif key then
    UI.placeholder:SetText(string.format(L.SEARCH_HINT_PROF, GC.ProfName(key)))
  else
    UI.placeholder:SetText(L.SEARCH_HINT_HOME)
  end
end

-- Melyik nézetet kell mutatni?
--   home     – szakmacsempék
--   crafters – egy szakma online craftoló-csempéi
--   player   – egy játékos receptjei (kategóriák szerint)
--   search   – receptkereső lista (jobbra a craftolókkal)
function UI.UpdateView()
  local text = UI.searchText or ""
  local mode
  if UI.profKey and UI.playerName then
    mode = "player"
  elseif UI.profKey == nil and text == "" then
    mode = "home"
  elseif UI.profKey and text == "" then
    mode = "crafters"
  else
    mode = "search"
  end
  UI.mode = mode
  UI.home = (mode == "home")
  UI.LayoutSearch(UI.home)
  UI.UpdatePlaceholder()

  UI.homeView:SetShown(mode == "home")
  UI.crafterView:SetShown(mode == "crafters")
  UI.playerView:SetShown(mode == "player")
  UI.listView:SetShown(mode == "search")
  UI.backBtn:SetShown(mode ~= "home")
  if UI.home then
    UI.logo:Show(); UI.logoSub:Show()
  else
    UI.logo:Hide(); UI.logoSub:Hide()
  end

  -- Az offline-kapcsoló a játékos nézetben nem számít (egyetlen játékos)
  if UI.hideBtn then
    local active = (mode ~= "player")
    UI.hideBtn:SetAlpha(active and 1 or 0.35)
    UI.hideBtn:EnableMouse(active)
  end
end

local function ClearSearchBox()
  UI.searchText = ""
  UI.search:SetText("")           -- OnTextChanged frissít
end

function UI.OpenProfession(key)
  UI.profKey, UI.playerName = key, nil
  UI.selectedKey, UI.selectedEntry = nil, nil
  UI.resetScroll, UI.rightReset = true, true
  ClearSearchBox()
  UI.UpdateView()
  UI.Refresh()
  UI.search:SetFocus()
end

function UI.OpenPlayer(name)
  if not UI.profKey then return end
  UI.playerName = name
  UI.collapsed = {}
  UI.resetScroll = true
  ClearSearchBox()
  UI.UpdateView()
  UI.Refresh()
  UI.search:SetFocus()
end

function UI.GoHome()
  UI.profKey, UI.playerName = nil, nil
  UI.selectedKey, UI.selectedEntry = nil, nil
  UI.resetScroll, UI.rightReset = true, true
  ClearSearchBox()
  UI.search:ClearFocus()
  UI.UpdateView()
  UI.Refresh()
end

-- Egy lépés vissza: játékos -> szakma csempéi -> főképernyő
function UI.GoBack()
  if UI.playerName then
    UI.playerName = nil
  elseif UI.profKey and (UI.searchText or "") ~= "" then
    -- csak a keresést töröljük: vissza a szakma csempéihez
  else
    UI.profKey = nil
  end
  UI.selectedKey, UI.selectedEntry = nil, nil
  UI.resetScroll, UI.rightReset = true, true
  ClearSearchBox()
  UI.search:ClearFocus()
  UI.UpdateView()
  UI.Refresh()
end

function UI.SelectRecipe(entry)
  UI.selectedKey = entry.key .. ":" .. entry.id
  UI.selectedEntry = entry
  UI.leftList:Refresh()
  UI.RefreshRight(true)
end

function UI.RefreshRight(reset)
  local e = UI.selectedEntry
  if not e then
    UI.rightTitle:SetText(L.PICK_RECIPE)
    SetColor(UI.rightTitle, C.dim)
    UI.rightSub:SetText("")
    UI.rightList:SetData({}, true)
    UI.rightEmpty:Hide()
    return
  end

  local crafters = GC.EntryCrafters(e)
  local nAll, nOn = #crafters, 0
  for _, c in ipairs(crafters) do if c.online then nOn = nOn + 1 end end
  if GC.db.ui.hideOffline then
    -- a saját karakterek az offline-rejtéstől függetlenül látszanak
    local only = {}
    for _, c in ipairs(crafters) do if c.online or c.own then only[#only + 1] = c end end
    crafters = only
  end

  UI.rightTitle:SetText(e.name)
  SetColor(UI.rightTitle, C.accent)
  UI.rightSub:SetText(string.format(L.RIGHT_SUB, GC.ProfName(e.key), nAll, nOn))
  UI.rightList:SetData(crafters, reset)
  if #crafters == 0 then UI.rightEmpty:Show() else UI.rightEmpty:Hide() end
end

function UI.RefreshHome()
  local hide = GC.db.ui.hideOffline
  for key, tile in pairs(UI.tiles) do
    local nR, _, nO = GC.ProfStats(key, hide)
    tile.sub:SetText(string.format(hide and L.TILE_SUB_ONLINE or L.TILE_SUB, nR, nO))
  end
end

function UI.RefreshCrafters()
  local key = UI.profKey
  local showOff = not GC.db.ui.hideOffline
  local list, offline = GC.ProfCrafters(key, showOff)

  UI.crIcon:SetTexture(PROF_ICONS[key])
  local nOn, nOwn = 0, 0
  for _, c in ipairs(list) do
    if c.online then nOn = nOn + 1
    elseif c.own then nOwn = nOwn + 1 end
  end
  local head = string.format(L.CRAFTERS_HEAD, GC.ProfName(key), nOn)
  if nOwn > 0 then head = head .. string.format(L.CRAFTERS_HEAD_OWN, nOwn) end
  if showOff and offline > 0 then head = head .. string.format(L.CRAFTERS_HEAD_OFF, offline) end
  UI.crHead:SetText(head)

  local rows = {}
  for i = 1, #list, TILES_PER_ROW do
    local chunk = {}
    for j = i, math.min(i + TILES_PER_ROW - 1, #list) do chunk[#chunk + 1] = list[j] end
    rows[#rows + 1] = chunk
  end
  UI.tileList:SetData(rows, UI.resetScroll)
  UI.resetScroll = false

  if #list == 0 then
    local msg = showOff and L.CRAFTERS_NONE_ALL or L.CRAFTERS_NONE
    if offline > 0 then msg = msg .. "  " .. string.format(L.CRAFTERS_OFFLINE, offline) end
    UI.crEmpty:SetText(msg)
    UI.crEmpty:Show()
    UI.crHint:SetText("")
  else
    UI.crEmpty:Hide()
    UI.crHint:SetText(offline > 0 and showOff and L.CRAFTERS_HINT_OFF or L.CRAFTERS_HINT)
  end
end

function UI.RefreshPlayer()
  local name, key = UI.playerName, UI.profKey
  local ci = GC.Crafters()[name]
  local m = ci and ci.member
  local rec = m and m.profs and m.profs[key]
  if not rec then
    -- a játékos adata eltűnt (pl. Guild váltás): vissza a csempékhez
    UI.playerName = nil
    UI.UpdateView()
    UI.Refresh()
    return
  end

  local r = GC.roster[name]
  local online = GC.IsOnline(name)
  local ownAlt = ci.own and name ~= GC.me
  UI.playerOnline = online

  local label = name
  if name == GC.me then label = label .. L.YOU end
  UI.plName:SetText(label)
  UI.plName:SetTextColor(ClassColor((r and r.class) or m.class))

  local rows, matched, total = GC.PlayerRecipeRows(name, key, UI.searchText, UI.collapsed)
  local skill, max = rec.skill or 0, rec.max or 0
  if (UI.searchText or "") ~= "" then
    UI.plSub:SetText(string.format(L.PLAYER_SUB_FILT, GC.ProfName(key), skill, max, matched, total))
  else
    UI.plSub:SetText(string.format(L.PLAYER_SUB, GC.ProfName(key), skill, max, total))
  end

  if ownAlt then
    UI.plState:SetText(L.PLAYER_OWN)
    SetColor(UI.plState, C.blue)
  elseif online then
    UI.plState:SetText(L.PLAYER_ONLINE)
    SetColor(UI.plState, C.green)
  else
    UI.plState:SetText(L.PLAYER_OFFLINE)
    SetColor(UI.plState, C.gray)
  end
  UI.plMsg:SetShown(online and name ~= GC.me)

  UI.playerList:SetData(rows, UI.resetScroll)
  UI.resetScroll = false
  if #rows == 0 then UI.plEmpty:Show() else UI.plEmpty:Hide() end
end

function UI.Refresh()
  local f = UI.frame
  if not f or not f:IsShown() or not GC.db then return end

  UI.guildLabel:SetText(GuildText())
  local nC, nO = GC.GuildStats()
  UI.status:SetText(string.format(L.STATUS, nC, nO))

  if UI.mode == "home" then
    UI.RefreshHome()
    return
  elseif UI.mode == "crafters" then
    UI.RefreshCrafters()
    return
  elseif UI.mode == "player" then
    UI.RefreshPlayer()
    return
  end

  local recipes = GC.FilterRecipes(UI.profKey, UI.searchText, GC.db.ui.hideOffline)

  -- A kiválasztott recept újrakeresése (az index újraépülhetett)
  local found
  if UI.selectedKey then
    for _, e in ipairs(recipes) do
      if e.key .. ":" .. e.id == UI.selectedKey then found = e break end
    end
  end
  local reset = UI.rightReset
  if not found then
    found = recipes[1]
    UI.selectedKey = found and (found.key .. ":" .. found.id) or nil
    reset = true
  end
  UI.selectedEntry = found
  UI.rightReset = false

  local head = UI.profKey and GC.ProfName(UI.profKey) or L.ALL_PROFS
  UI.listHeader:SetText(string.format(L.LIST_HEADER, head, #recipes))

  if #recipes == 0 then
    local msg = L.NO_RESULTS
    if (UI.searchText or "") == "" and UI.profKey then msg = L.EMPTY_PROF end
    UI.leftEmpty:SetText(msg)
    UI.leftEmpty:Show()
  else
    UI.leftEmpty:Hide()
  end

  UI.leftList:SetData(recipes, UI.resetScroll)
  UI.resetScroll = false
  UI.RefreshRight(reset)
end

------------------------------------------------------------------------
-- Főablak
------------------------------------------------------------------------
-- Más fájlok (Setup.lua) is használják ezeket
UI.C, UI.NewText, UI.SetFont, UI.SetColor = C, NewText, SetFont, SetColor
UI.PrepareScan = PrepareScan

function UI.Create()
  local f = CreateFrame("Frame", "GuildCraftFrame", UIParent)
  UI.frame = f
  f:SetSize(FRAME_W, FRAME_H)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:Hide()
  UI.Skin(f, 14, C.bg, C.edge)

  local pos = GC.db.ui.pos
  if pos then
    f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
  end
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    GC.db.ui.pos = { p, rp, x, y }
  end)
  table.insert(UISpecialFrames, "GuildCraftFrame") -- ESC bezárja

  -- Fejléc
  local title = NewText(f, 18, C.accent)
  SetFont(title, 18, "OUTLINE")
  title:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -14)
  title:SetSize(110, 22)
  title:SetText(L.TITLE)

  UI.guildLabel = NewText(f, 12, C.dim)
  UI.guildLabel:SetPoint("LEFT", title, "RIGHT", 8, -1)
  UI.guildLabel:SetSize(420, 16)

  local line = f:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(1, 1, 1, 0.06)
  line:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -46)
  line:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -46)
  line:SetHeight(1)

  local close = UI.NewButton(f, 26, 26, "×", { radius = 6, base = C.none, hover = C.closeHov, size = 20 })
  close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -10)
  close:SetScript("OnClick", function() f:Hide() end)
  close:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    TipLine(L.CLOSE, 1, 1, 1)
    GameTooltip:Show()
  end)
  close:HookScript("OnLeave", function() GameTooltip:Hide() end)

  -- Főképernyő: logó + csempék
  UI.logo = NewText(f, 40, C.accent, "CENTER")
  SetFont(UI.logo, 40, "OUTLINE")
  UI.logo:SetPoint("TOP", f, "TOP", 0, -66)
  UI.logo:SetSize(500, 48)
  UI.logo:SetText(L.TITLE)

  UI.logoSub = NewText(f, 14, C.dim, "CENTER")
  UI.logoSub:SetPoint("TOP", f, "TOP", 0, -118)
  UI.logoSub:SetSize(500, 18)
  UI.logoSub:SetText(L.SUBTITLE)

  local homeView = CreateFrame("Frame", nil, f)
  homeView:SetAllPoints(f)
  UI.homeView = homeView

  UI.tiles = {}
  local gridW = 4 * 170 + 3 * 16
  local x0 = math.floor((FRAME_W - gridW) / 2)
  for i, key in ipairs(GC.PROF_ORDER) do
    local col = (i - 1) % 4
    local row = math.floor((i - 1) / 4)
    UI.tiles[key] = CreateTile(homeView, key, x0 + col * (170 + 16), -236 - row * (120 + 14))
  end

  -- Lista nézet: bal panel (receptek)
  local listView = CreateFrame("Frame", nil, f)
  listView:SetAllPoints(f)
  listView:Hide()
  UI.listView = listView

  local leftPanel = CreateFrame("Frame", nil, listView)
  leftPanel:SetSize(430, 420)
  leftPanel:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -106)
  UI.Skin(leftPanel, 10, C.panel)

  UI.listHeader = NewText(leftPanel, 13, C.dim)
  UI.listHeader:SetPoint("TOPLEFT", leftPanel, "TOPLEFT", 14, -9)
  UI.listHeader:SetSize(400, 16)

  UI.leftList = UI.NewList(leftPanel, 400, ROW_PITCH_L, ROWS_L, ROW_H_L,
    CreateRecipeRow, UpdateRecipeRow, 2)
  UI.leftList:SetPoint("TOPLEFT", leftPanel, "TOPLEFT", 6, -30)
  UI.leftList:SetWidth(412)

  UI.leftEmpty = NewText(leftPanel, 13, C.dim, "CENTER")
  UI.leftEmpty:SetPoint("CENTER", leftPanel, "CENTER", 0, 0)
  UI.leftEmpty:SetSize(380, 18)
  UI.leftEmpty:Hide()

  -- Jobb panel (craftolók)
  local rightPanel = CreateFrame("Frame", nil, listView)
  rightPanel:SetSize(346, 420)
  rightPanel:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -106)
  UI.Skin(rightPanel, 10, C.panel)

  UI.rightTitle = NewText(rightPanel, 16, C.accent)
  SetFont(UI.rightTitle, 16, "OUTLINE")
  UI.rightTitle:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", 14, -10)
  UI.rightTitle:SetSize(318, 20)

  UI.rightSub = NewText(rightPanel, 11, C.dim)
  UI.rightSub:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", 14, -32)
  UI.rightSub:SetSize(318, 14)

  UI.rightList = UI.NewList(rightPanel, 318, ROW_PITCH_R, ROWS_R, ROW_H_R,
    CreateCrafterRow, UpdateCrafterRow, 1)
  UI.rightList:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", 6, -56)
  UI.rightList:SetWidth(330)

  UI.rightEmpty = NewText(rightPanel, 13, C.dim, "CENTER")
  UI.rightEmpty:SetPoint("CENTER", rightPanel, "CENTER", 0, -20)
  UI.rightEmpty:SetSize(320, 18)
  UI.rightEmpty:SetText(L.NO_CRAFTER)
  UI.rightEmpty:Hide()

  -- Crafter-csempék nézet (egy szakma online craftolói)
  local crafterView = CreateFrame("Frame", nil, f)
  crafterView:SetAllPoints(f)
  crafterView:Hide()
  UI.crafterView = crafterView

  local crPanel = CreateFrame("Frame", nil, crafterView)
  crPanel:SetSize(788, 420)
  crPanel:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -106)
  UI.Skin(crPanel, 10, C.panel)

  UI.crIcon = crPanel:CreateTexture(nil, "ARTWORK")
  UI.crIcon:SetSize(28, 28)
  UI.crIcon:SetPoint("TOPLEFT", crPanel, "TOPLEFT", 14, -9)
  UI.crIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  UI.crHead = NewText(crPanel, 16, C.accent)
  SetFont(UI.crHead, 16, "OUTLINE")
  UI.crHead:SetPoint("TOPLEFT", crPanel, "TOPLEFT", 52, -9)
  UI.crHead:SetSize(500, 18)

  UI.crHint = NewText(crPanel, 11, C.dim)
  UI.crHint:SetPoint("TOPLEFT", crPanel, "TOPLEFT", 52, -29)
  UI.crHint:SetSize(600, 14)

  UI.tileList = UI.NewList(crPanel, 752, TILE_H + 4, 4, TILE_H, CreateTileRow, UpdateTileRow, 1)
  UI.tileList:SetPoint("TOPLEFT", crPanel, "TOPLEFT", 12, -52)
  UI.tileList:SetWidth(764)

  UI.crEmpty = NewText(crPanel, 14, C.dim, "CENTER")
  UI.crEmpty:SetPoint("CENTER", crPanel, "CENTER", 0, 0)
  UI.crEmpty:SetSize(700, 20)
  UI.crEmpty:Hide()

  -- Játékos-nézet (kategorizált receptek)
  local playerView = CreateFrame("Frame", nil, f)
  playerView:SetAllPoints(f)
  playerView:Hide()
  UI.playerView = playerView

  local plPanel = CreateFrame("Frame", nil, playerView)
  plPanel:SetSize(788, 420)
  plPanel:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -106)
  UI.Skin(plPanel, 10, C.panel)

  UI.plName = NewText(plPanel, 17, C.text)
  SetFont(UI.plName, 17, "OUTLINE")
  UI.plName:SetPoint("TOPLEFT", plPanel, "TOPLEFT", 16, -9)
  UI.plName:SetSize(330, 20)

  UI.plSub = NewText(plPanel, 12, C.dim)
  UI.plSub:SetPoint("TOPLEFT", plPanel, "TOPLEFT", 16, -31)
  UI.plSub:SetSize(500, 14)

  UI.plMsg = UI.NewButton(plPanel, 130, 26, L.PLAYER_MSG,
    { radius = 6, base = C.accentBtn, hover = C.accentHov, size = 12 })
  UI.plMsg:SetPoint("TOPRIGHT", plPanel, "TOPRIGHT", -14, -10)
  UI.plMsg:SetScript("OnClick", function()
    if UI.playerName then UI.Whisper(UI.playerName) end
  end)

  UI.plState = NewText(plPanel, 12, C.green, "RIGHT")
  UI.plState:SetPoint("RIGHT", UI.plMsg, "LEFT", -12, 0)
  UI.plState:SetSize(100, 16)

  UI.playerList = UI.NewList(plPanel, 760, 36, 10, 32, CreatePlayerRow, UpdatePlayerRow, 2)
  UI.playerList:SetPoint("TOPLEFT", plPanel, "TOPLEFT", 8, -54)
  UI.playerList:SetWidth(772)

  UI.plEmpty = NewText(plPanel, 13, C.dim, "CENTER")
  UI.plEmpty:SetPoint("CENTER", plPanel, "CENTER", 0, -10)
  UI.plEmpty:SetSize(600, 18)
  UI.plEmpty:SetText(L.PLAYER_NO_RECIPE)
  UI.plEmpty:Hide()

  -- Keresőmező (Google-szerű)
  local sb = CreateFrame("Frame", nil, f)
  UI.searchBox = sb
  UI.Skin(sb, 16, C.input, C.edge)

  local mag = sb:CreateTexture(nil, "OVERLAY")
  mag:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
  mag:SetSize(16, 16)
  mag:SetPoint("LEFT", sb, "LEFT", 14, 0)
  mag:SetVertexColor(0.7, 0.72, 0.78, 1)

  local eb = CreateFrame("EditBox", nil, sb)
  eb:SetPoint("TOPLEFT", sb, "TOPLEFT", 40, -2)
  eb:SetPoint("BOTTOMRIGHT", sb, "BOTTOMRIGHT", -34, 2)
  eb:SetAutoFocus(false)
  eb:SetMaxLetters(40)
  SetFont(eb, 17)
  eb:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
  UI.search = eb
  UI.searchText = ""

  local ph = NewText(sb, 17, C.dim)
  ph:SetPoint("LEFT", sb, "LEFT", 40, 0)
  ph:SetPoint("RIGHT", sb, "RIGHT", -34, 0)
  UI.placeholder = ph

  eb:SetScript("OnTextChanged", function(self)
    local t = self:GetText() or ""
    UI.searchText = t
    if t == "" then ph:Show() else ph:Hide() end
    UI.resetScroll, UI.rightReset = true, true
    UI.UpdateView()
    GC.Debounce("uisearch", 0.12, UI.Refresh)
  end)
  eb:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
    if self:GetText() == "" then f:Hide() end
  end)
  eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  eb:SetScript("OnEditFocusGained", function() sb:SetEdgeColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
  eb:SetScript("OnEditFocusLost", function() sb:SetEdgeColor(C.edge[1], C.edge[2], C.edge[3], C.edge[4]) end)

  local clear = UI.NewButton(sb, 22, 22, "×", { radius = 6, base = C.none, hover = C.closeHov, size = 17 })
  clear:SetPoint("RIGHT", sb, "RIGHT", -8, 0)
  clear:SetScript("OnClick", function() eb:SetText(""); eb:ClearFocus() end)

  -- Vissza gomb (csak lista nézetben)
  local back = UI.NewButton(f, 96, 36, L.BACK, { radius = 8, base = C.input, size = 14 })
  back:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -58)
  back:SetScript("OnClick", UI.GoBack)
  back:Hide()
  UI.backBtn = back

  -- Lábléc: állapot + gombok
  UI.status = NewText(f, 12, C.dim)
  UI.status:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 22, 20)
  UI.status:SetSize(260, 14)

  local sync = UI.NewButton(f, 110, 28, L.SYNC, { radius = 7, size = 13 })
  sync:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 12)
  sync:SetScript("OnClick", function() GC.Comm.ManualSync() end)
  sync:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    TipLine(L.SYNC, 1, 0.48, 0.1)
    TipLine(L.SYNC_TIP, 0.9, 0.9, 0.9, true)
    GameTooltip:Show()
  end)
  sync:HookScript("OnLeave", function() GameTooltip:Hide() end)

  local tog = UI.NewButton(f, 150, 28, "", { radius = 7, base = C.input, size = 13 })
  tog:SetPoint("RIGHT", sync, "LEFT", -8, 0)
  UI.hideBtn = tog
  tog:SetScript("OnClick", function() UI.SetHideOffline(not GC.db.ui.hideOffline) end)
  tog:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    TipLine(L.OFFLINE_TIP, 0.9, 0.9, 0.9, true)
    GameTooltip:Show()
  end)
  tog:HookScript("OnLeave", function() GameTooltip:Hide() end)
  UI.UpdateHideButton()

  -- Beolvasás: biztonságos (secure) gomb – a kattintás megnyit egy szakmát,
  -- amit az addon beolvas és bezár. Szakmánként egy kattintás.
  -- FONTOS: a secure gomb NEM lehet a főablak gyereke, mert akkor a főablak
  -- is védetté válik, és harc közben nem lehetne elrejteni (nem záródna be).
  -- Ezért az UIParent-hez tartozik, és csak "ráhorgonyozzuk" az ablakra.
  local scan = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate,SecureHandlerStateTemplate")
  UI.scanBtn = scan
  scan:SetFrameStrata("FULLSCREEN")
  scan:SetSize(100, 28)
  scan:SetPoint("RIGHT", tog, "LEFT", -8, 0)
  UI.Skin(scan, 7, C.btn)
  scan.baseC, scan.hoverC = C.btn, C.btnHover
  scan.label = NewText(scan, 13, C.text, "CENTER")
  scan.label:SetPoint("CENTER", scan, "CENTER", 0, 0)
  scan.label:SetText(L.SCAN_BTN)
  UI.Hoverable(scan)
  scan:ApplyColor()
  scan:RegisterForClicks("AnyUp", "AnyDown")
  scan:SetAttribute("type", "spell")
  scan:SetScript("PreClick", function(self, _, down) PrepareScan(self, down, "spell") end)
  scan:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    TipLine(L.SCAN_BTN, 1, 0.48, 0.1)
    TipLine(L.SCAN_TIP, 0.9, 0.9, 0.9, true)
    GameTooltip:Show()
  end)
  scan:HookScript("OnLeave", function() GameTooltip:Hide() end)
  -- Harc kezdetén a biztonságos állapotvezérlő rejti el (kódból nem lehetne).
  -- Csak elrejt; a megjelenítést az ablak OnShow-ja / harc vége intézi,
  -- így zárt ablaknál soha nem marad kint a gomb.
  scan:SetAttribute("_onstate-gccombat", [[ if newstate == "1" then self:Hide() end ]])
  if RegisterStateDriver then
    RegisterStateDriver(scan, "gccombat", "[combat] 1; 0")
  end
  scan:Hide()

  local ver = NewText(f, 11, C.gray, "RIGHT")
  ver:SetPoint("RIGHT", scan, "LEFT", -12, 0)
  ver:SetSize(60, 14)
  ver:SetText("v" .. GC.VERSION)

  -- Kezdőállapot
  UI.home = true
  UI.layoutHome = nil
  UI.profKey = nil
  UI.UpdateView()

  f:SetScript("OnShow", function()
    if UI.scanBtn and not InCombatLockdown() then UI.scanBtn:Show() end
    GC.RequestRoster()
    if GC.db and GC.me and not GC.guildKey then GC.ResolveGuild() end
    UI.resetScroll, UI.rightReset = true, true
    UI.UpdateView()
    UI.Refresh()
    if not UI.ticker then
      UI.ticker = C_Timer.NewTicker(30, function() GC.RequestRoster() end)
    end
    if UI.home then C_Timer.After(0, function() UI.search:SetFocus() end) end
  end)
  f:SetScript("OnHide", function()
    if UI.scanBtn and not InCombatLockdown() then UI.scanBtn:Hide() end
    UI.search:ClearFocus()
    if UI.ticker then UI.ticker:Cancel(); UI.ticker = nil end
  end)
end

function UI.Toggle()
  if not UI.frame then return end
  if UI.frame:IsShown() then UI.frame:Hide() else UI.frame:Show() end
end

------------------------------------------------------------------------
-- Minitérkép gomb
------------------------------------------------------------------------
local function PositionMinimapButton(btn)
  local angle = math.rad(GC.db.minimap.angle or 215)
  local radius = (Minimap:GetWidth() / 2) + 5
  btn:ClearAllPoints()
  btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function MinimapDragUpdate(btn)
  local mx, my = Minimap:GetCenter()
  local cx, cy = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale()
  cx, cy = cx / scale, cy / scale
  GC.db.minimap.angle = math.deg(math.atan2(cy - my, cx - mx))
  PositionMinimapButton(btn)
end

function UI.CreateMinimapButton()
  local b = CreateFrame("Button", "GuildCraftMinimapButton", Minimap, "SecureActionButtonTemplate")
  UI.minimap = b
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("AnyUp", "AnyDown")
  b:SetAttribute("type2", "spell")   -- jobb kattintás: szakma megnyitása (beolvasáshoz)
  b:RegisterForDrag("LeftButton")

  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(22, 22)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetPoint("CENTER", b, "CENTER", 0, 1)

  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetSize(18, 18)
  icon:SetTexture("Interface\\Icons\\INV_Misc_Gear_01")
  icon:SetPoint("CENTER", b, "CENTER", 0, 1)
  if b.CreateMaskTexture and icon.AddMaskTexture then
    local mask = b:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask",
      "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
  end

  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)

  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  b:SetScript("PreClick", function(self, button, down)
    if button == "RightButton" then PrepareScan(self, down, "spell2") end
  end)
  -- FONTOS: HookScript, mert a SetScript felülírná a secure sablon saját OnClick-jét
  b:HookScript("OnClick", function(_, button, down)
    -- Bal kattintás: ablak (a jobb kattintást a secure rész kezeli)
    local useDown = type(GetCVarBool) == "function" and GetCVarBool("ActionButtonUseKeyDown") or false
    if button == "LeftButton" and (down and true or false) == (useDown and true or false) then
      UI.Toggle()
    end
  end)
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", MinimapDragUpdate)
    GameTooltip:Hide()
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    TipLine(L.MM_TITLE, 1, 0.48, 0.1)
    TipLine(L.MM_LEFT, 1, 1, 1)
    TipLine(L.MM_RIGHT, 1, 1, 1)
    TipLine(L.MM_DRAG, 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)

  PositionMinimapButton(b)
  if GC.db.minimap.hide then b:Hide() end
end

------------------------------------------------------------------------
-- Inicializálás és /gc parancs
------------------------------------------------------------------------
GC:On("PLAYER_LOGIN", function()
  UI.Create()
  UI.CreateMinimapButton()
end)

-- Harc kezdetekor az ablak automatikusan bezárul
GC:On("PLAYER_REGEN_DISABLED", function()
  if UI.frame and UI.frame:IsShown() then UI.frame:Hide() end
end)

-- Harc után: ha az ablak zárva van, a (korábban csak az állapotvezérlő által
-- megjelenített) beolvasás gombot is elrejtjük
GC:On("PLAYER_REGEN_ENABLED", function()
  if not (UI.scanBtn and UI.frame) then return end
  if UI.frame:IsShown() then UI.scanBtn:Show() else UI.scanBtn:Hide() end
end)

SLASH_GUILDCRAFT1 = "/gc"
SLASH_GUILDCRAFT2 = "/guildcraft"
SlashCmdList["GUILDCRAFT"] = function(msg)
  msg = string.lower(strtrim(msg or ""))
  local cmd, rest = string.match(msg, "^(%S*)%s*(.-)$")

  if cmd == "" then
    UI.Toggle()
  elseif cmd == "szinkron" or cmd == "sync" then
    GC.Comm.ManualSync()
  elseif cmd == "beolvas" or cmd == "scan" then
    if GC.tsOpen then
      GC.ScanProfession(true)
    else
      local n = GC.AutoScan(true)
      if n == nil then
        GC.Print(L.SCAN_USE_BUTTON)
      elseif n == 0 then
        GC.Print(L.AUTOSCAN_NONE)
      end
    end
  elseif cmd == "telepítő" or cmd == "telepito" or cmd == "setup" then
    GC.Setup.Show()
  elseif cmd == "minimap" then
    GC.db.minimap.hide = not GC.db.minimap.hide
    if GC.db.minimap.hide then
      UI.minimap:Hide()
      GC.Print(L.MM_HIDDEN)
    else
      UI.minimap:Show()
      GC.Print(L.MM_SHOWN)
    end
  elseif cmd == "debug" then
    local n, withData = 0, 0
    for _, m in pairs(GC.members or {}) do
      n = n + 1
      if next(m.profs) then withData = withData + 1 end
    end
    local rc = 0
    for _ in pairs(GC.roster) do rc = rc + 1 end
    GC.Print(string.format("v%s · nevem: %s · Guild: %s · névsor: %d fő (betöltve: %s)",
      GC.VERSION, tostring(GC.me), tostring(GC.guildKey), rc, tostring(GC.rosterLoaded)))
    GC.Print(string.format("Üzenetek – küldött: %d · fogadott: %d · utolsó: %s",
      GC.stats.sent, GC.stats.recv, GC.stats.last))
    GC.Print(string.format("Adatbázis (ez a Guild): %d tag, ebből %d szakmaadattal", n, withData))
    GC.Print(string.format(L.DEBUG_CATS, GC.CatSummary()))
    for name, m in pairs(GC.members or {}) do
      local parts = {}
      for key, rec in pairs(m.profs) do
        parts[#parts + 1] = string.format("%s=%d", key, rec.count or 0)
      end
      if #parts > 0 then
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffd27f" .. GC.Safe(name) .. "|r: " .. table.concat(parts, ", "))
      end
    end
  elseif cmd == "takarít" or cmd == "takarit" or cmd == "prune" then
    GC.PruneMembers(false)
  elseif cmd == "felejt" or cmd == "forget" then
    GC.ForgetOwnChar(rest)
  elseif cmd == "töröl" or cmd == "torol" or cmd == "reset" then
    if rest == "igen" then
      GC.db.guilds = {}
      GC.db.chars = {}
      GC.db.charNames = {}
      GC.db.members = nil
      wipe(GC.db.names)
      wipe(GC.db.links)
      GC.mine, GC.members, GC.guildKey = nil, nil, nil
      GC.EnsureMine()
      GC.ResolveGuild()
      GC.Print(L.RESET_DONE)
    else
      GC.Print(L.RESET_CONFIRM)
    end
  else
    GC.Print(L.HELP_HEADER)
    for _, line in ipairs(L.HELP) do
      DEFAULT_CHAT_FRAME:AddMessage("  |cffffd27f" .. GC.Safe(line) .. "|r")
    end
  end
end
