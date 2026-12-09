--[[
  GuildCraft – Setup.lua
  Első indítási telepítő: lépésről lépésre végigvezeti a játékost
  (üdvözlés -> szakmák beolvasása -> Guild szinkron -> használat).

  * Az első betöltéskor magától megjelenik (egyszer); később: /gc telepítő
  * A Beolvasás gomb biztonságos (secure) gomb: NEM a telepítő ablak gyereke
    (különben az ablak védetté válne és harc közben nem lehetne bezárni),
    hanem az UIParent-hez tartozik, és a harc kezdetén elrejtődik.
  * Harc kezdetén a telepítő automatikusan bezárul (de nem számít befejezettnek).
]]

local ADDON_NAME, GC = ...
local L = GC.L
local UI = GC.UI
local Setup = {}
GC.Setup = Setup

------------------------------------------------------------------------
-- Szövegek
------------------------------------------------------------------------
L.SETUP_TITLE      = "GuildCraft telepítő"
L.SETUP_STEP       = "Lépés %d / %d"
L.SETUP_NEXT       = "Tovább"
L.SETUP_BACK       = "Vissza"
L.SETUP_SKIP       = "Kihagyás"
L.SETUP_FINISH     = "Befejezés"
L.SETUP_OPEN       = "GuildCraft megnyitása"
L.SETUP_SYNC_BTN   = "Szinkron kérése"

L.SETUP_T1 = "Üdv a GuildCraftban!"
L.SETUP_B1 = "Ez az addon megmutatja, hogy a Guild tagjai közül ki tud craftolni egy adott receptet, "
  .. "és egy kattintással whispert küld neki a recept item linkjével.\n\n"
  .. "A beállítás három rövid lépésből áll:\n"
  .. "  1. A saját szakmáid beolvasása\n"
  .. "  2. Szinkron a Guilddel\n"
  .. "  3. A használat gyors áttekintése\n\n"
  .. "Minden Guild adata külön tárolódik, így a több szerveren / Guildben használt karaktereid nem keverednek."

L.SETUP_T2 = "Szakmáid beolvasása"
L.SETUP_B2 = "Az addon a szakmáidat és a receptjeidet magától beolvassa, a szakmaablak megnyitása nélkül. "
  .. "Ha egy szakma mellett mégis az áll, hogy Még nincs beolvasva, kattints a Beolvasás gombra "
  .. "(szakmánként egy kattintás: megnyitja, beolvassa, bezárja)."
L.SETUP_SCAN_BTN   = "Beolvasás"
L.SETUP_ROW_DONE   = "Beolvasva (%d recept)"
L.SETUP_ROW_TODO   = "Még nincs beolvasva"
L.SETUP_NOPROF     = "Nem találtam szakmát ezen a karakteren. Ha később tanulsz egyet, futtasd újra: /gc telepítő"
L.SETUP_ALLDONE    = "Minden szakmád be van olvasva, mehetsz tovább."
L.SETUP_REMAINING  = "Még hátra van: %d szakma. Kattints a Beolvasás gombra."

L.SETUP_T3 = "Szinkron a Guilddel"
L.SETUP_B3 = "Most kérd el a Guild többi tagjának adatait. Csak azokat látod, akik szintén használják a GuildCraftot, "
  .. "és már beolvasták a szakmáikat. Később bármikor újra rákattinthatsz a Szinkron gombra az ablak alján."
L.SETUP_GUILD      = "Guild: %s"
L.SETUP_CRAFTERS   = "Craftolók az adatbázisban: %d   ·   Online: %d"
L.SETUP_SYNC_SENT  = "Szinkron kérés elküldve. Pár másodperc múlva megjelennek a többiek."
L.SETUP_SYNC_HINT  = "Kattints a gombra a szinkron elindításához."
L.SETUP_NOGUILD    = "Nem vagy Guild tag, ezért a szinkron nem érhető el. Ezt a lépést kihagyhatod."

L.SETUP_T4 = "Kész! Így használd"
L.SETUP_B4 = "  - Bal kattintás a minitérkép ikonon: megnyílik az ablak. Válassz szakmát, majd egy online craftolót, "
  .. "és kattints a receptre: a chat megnyílik a kész whisperrel.\n\n"
  .. "  - Jobb kattintás az ikonon: a szakmáid újraolvasása (kattintásonként egy szakma).\n\n"
  .. "  - Belépéskor az addon magától beolvassa a szakmáidat, új recept megtanulásakor pedig elmenti "
  .. "és megosztja a Guilddel.\n\n"
  .. "  - Harc kezdetén az ablak magától bezárul.\n\n"
  .. "  - Parancsok: /gc (ablak), /gc szinkron, /gc telepítő (ez a varázsló újra), /gc segítség."

local TOTAL = 4
local W, H = 540, 420

------------------------------------------------------------------------
-- Segédek
------------------------------------------------------------------------
local function C() return UI.C end

local function PlayerProfs()
  if GC.PlayerProfessions then return GC.PlayerProfessions() end
  return {}
end

local function IsDone(key)
  local rec = GC.mine and GC.mine.profs and GC.mine.profs[key]
  return rec and (rec.count or 0) > 0 and rec or nil
end

local function SyncScanButton()
  local s = Setup.scan
  if not s or InCombatLockdown() then return end
  local f = Setup.frame
  if f and f:IsShown() and Setup.step == 2 then s:Show() else s:Hide() end
end

------------------------------------------------------------------------
-- Megjelenítés
------------------------------------------------------------------------
function Setup.Render()
  local f = Setup.frame
  if not f then return end
  local col = C()
  local step = Setup.step

  Setup.stepLabel:SetText(string.format(L.SETUP_STEP, step, TOTAL))
  for i = 1, TOTAL do
    local t = Setup.segs[i]
    if i <= step then
      t:SetColorTexture(col.accent[1], col.accent[2], col.accent[3], 1)
    else
      t:SetColorTexture(1, 1, 1, 0.10)
    end
  end

  Setup.title:SetText(L["SETUP_T" .. step])
  Setup.body:SetText(L["SETUP_B" .. step])
  Setup.body:SetHeight(step == 4 and 230 or (step == 2 and 84 or 120))

  -- minden lépés-specifikus elem alaphelyzetbe
  for i = 1, 5 do
    Setup.rows[i].name:Hide(); Setup.rows[i].state:Hide()
  end
  Setup.info1:SetText(""); Setup.info2:SetText("")
  Setup.action:Hide()

  -- az állapot-sorok helye lépésenként
  Setup.info1:ClearAllPoints()
  Setup.info2:ClearAllPoints()
  Setup.note:ClearAllPoints()
  if step == 3 then
    Setup.info1:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -236)
    Setup.info2:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -262)
    Setup.note:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -290)
  else
    Setup.info1:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -296)
    Setup.info2:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -326)
    Setup.note:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -352)
  end

  -- gombok
  Setup.skip:SetShown(step < TOTAL)
  Setup.back:SetShown(step > 1)
  Setup.next.label:SetText(step == TOTAL and L.SETUP_FINISH or L.SETUP_NEXT)

  if step == 2 then
    -- Ablak nélküli beolvasás (ha a belépéskori már lefutott, csak a pótlás)
    if GC.AutoScan then GC.AutoScan() end
  elseif step == 3 then
    if IsInGuild() then
      Setup.action.label:SetText(L.SETUP_SYNC_BTN)
      Setup.action:Show()
      Setup.action.fn = function()
        if GC.Comm.ManualSync() then Setup.syncSent = true end
        Setup.Live()
      end
    end
  elseif step == 4 then
    Setup.action.label:SetText(L.SETUP_OPEN)
    Setup.action:Show()
    Setup.action.fn = function() Setup.Finish(true) end
  end

  SyncScanButton()
  Setup.Live()
end

-- Élő állapot (szakmák / Guild adatok), félmásodpercenként frissül
function Setup.Live()
  local f = Setup.frame
  if not f or not f:IsShown() then return end
  local col = C()
  local step = Setup.step

  if step == 2 then
    local list = PlayerProfs()
    local todo = 0
    for i = 1, 5 do
      local row, p = Setup.rows[i], list[i]
      if p then
        local rec = IsDone(p.key)
        row.name:SetText(GC.ProfName(p.key))
        row.name:Show(); row.state:Show()
        if rec then
          row.state:SetText(string.format(L.SETUP_ROW_DONE, rec.count or 0))
          row.state:SetTextColor(col.green[1], col.green[2], col.green[3], 1)
        else
          todo = todo + 1
          row.state:SetText(L.SETUP_ROW_TODO)
          row.state:SetTextColor(col.gray[1], col.gray[2], col.gray[3], 1)
        end
      end
    end
    if #list == 0 then
      Setup.info1:SetText(L.SETUP_NOPROF)
      Setup.info1:SetTextColor(col.dim[1], col.dim[2], col.dim[3], 1)
    elseif todo == 0 then
      Setup.info1:SetText(L.SETUP_ALLDONE)
      Setup.info1:SetTextColor(col.green[1], col.green[2], col.green[3], 1)
    else
      Setup.info1:SetText(string.format(L.SETUP_REMAINING, todo))
      Setup.info1:SetTextColor(col.accent[1], col.accent[2], col.accent[3], 1)
    end
  elseif step == 3 then
    if IsInGuild() then
      local nC, nO = GC.GuildStats()
      Setup.info1:SetText(GC.guildName and string.format(L.SETUP_GUILD, GC.guildName) or L.GUILD_LOADING)
      Setup.info1:SetTextColor(col.text[1], col.text[2], col.text[3], 1)
      Setup.info2:SetText(string.format(L.SETUP_CRAFTERS, nC, nO))
      Setup.info2:SetTextColor(col.dim[1], col.dim[2], col.dim[3], 1)
      Setup.note:SetText(Setup.syncSent and L.SETUP_SYNC_SENT or L.SETUP_SYNC_HINT)
      Setup.note:SetTextColor(col.green[1], col.green[2], col.green[3], Setup.syncSent and 1 or 0.6)
      Setup.note:Show()
      return
    else
      Setup.info1:SetText(L.SETUP_NOGUILD)
      Setup.info1:SetTextColor(col.dim[1], col.dim[2], col.dim[3], 1)
    end
  end
  Setup.note:Hide()
end

------------------------------------------------------------------------
-- Lépések
------------------------------------------------------------------------
function Setup.Go(step)
  Setup.step = math.max(1, math.min(TOTAL, step))
  Setup.Render()
end

function Setup.Finish(openMain)
  if GC.db then GC.db.ui.setupDone = true end
  if Setup.frame then Setup.frame:Hide() end
  if openMain and UI.frame and not InCombatLockdown() and not UI.frame:IsShown() then
    UI.frame:Show()
  end
end

function Setup.Show()
  if InCombatLockdown() then
    GC.Print(L.SCAN_COMBAT)
    return
  end
  if not GC.db or not UI.NewButton then return end
  if not Setup.frame then Setup.Create() end
  Setup.syncSent = false
  Setup.step = 1
  Setup.frame:Show()
  Setup.Render()
end

------------------------------------------------------------------------
-- Ablak felépítése
------------------------------------------------------------------------
function Setup.Create()
  local col = C()
  local NewText, SetFont = UI.NewText, UI.SetFont

  local f = CreateFrame("Frame", "GuildCraftSetupFrame", UIParent)
  Setup.frame = f
  f:SetSize(W, H)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
  f:Hide()
  UI.Skin(f, 14, col.bg, col.edge)
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  table.insert(UISpecialFrames, "GuildCraftSetupFrame") -- ESC bezárja

  -- fejléc
  local head = NewText(f, 18, col.accent)
  SetFont(head, 18, "OUTLINE")
  head:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -16)
  head:SetSize(300, 22)
  head:SetText(L.SETUP_TITLE)

  Setup.stepLabel = NewText(f, 12, col.dim, "RIGHT")
  Setup.stepLabel:SetPoint("TOPRIGHT", f, "TOPRIGHT", -52, -20)
  Setup.stepLabel:SetSize(120, 16)

  local close = UI.NewButton(f, 26, 26, "×", { radius = 6, base = col.none, hover = col.closeHov, size = 20 })
  close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -12)
  close:SetScript("OnClick", function() f:Hide() end)

  -- lépés-sáv
  Setup.segs = {}
  local segW = (W - 44 - (TOTAL - 1) * 6) / TOTAL
  for i = 1, TOTAL do
    local t = f:CreateTexture(nil, "ARTWORK")
    t:SetSize(segW, 4)
    t:SetPoint("TOPLEFT", f, "TOPLEFT", 22 + (i - 1) * (segW + 6), -50)
    Setup.segs[i] = t
  end

  Setup.title = NewText(f, 20, col.text)
  SetFont(Setup.title, 20, "OUTLINE")
  Setup.title:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -68)
  Setup.title:SetSize(W - 44, 26)

  Setup.body = NewText(f, 14, col.text)
  Setup.body:SetWordWrap(true)
  Setup.body:SetJustifyV("TOP")
  Setup.body:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -104)
  Setup.body:SetSize(W - 44, 120)

  -- szakma-sorok (2. lépés)
  Setup.rows = {}
  for i = 1, 5 do
    local y = -190 - (i - 1) * 20
    local name = NewText(f, 14, col.text)
    name:SetPoint("TOPLEFT", f, "TOPLEFT", 34, y)
    name:SetSize(200, 18)
    local state = NewText(f, 13, col.gray, "RIGHT")
    state:SetPoint("TOPRIGHT", f, "TOPRIGHT", -34, y)
    state:SetSize(240, 18)
    Setup.rows[i] = { name = name, state = state }
  end

  Setup.info1 = NewText(f, 14, col.text)
  Setup.info1:SetWordWrap(true)
  Setup.info1:SetJustifyV("TOP")
  Setup.info1:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -296)
  Setup.info1:SetSize(W - 44, 28)

  Setup.info2 = NewText(f, 13, col.dim)
  Setup.info2:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -330)
  Setup.info2:SetSize(W - 44, 18)

  Setup.note = NewText(f, 12, col.green)
  Setup.note:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -352)
  Setup.note:SetSize(W - 44, 16)
  Setup.note:Hide()

  -- általános műveleti gomb (Szinkron / Megnyitás)
  local act = UI.NewButton(f, 230, 34, "", { radius = 8, base = col.accentBtn, hover = col.accentHov, size = 14 })
  act:SetPoint("BOTTOM", f, "BOTTOM", 0, 58)
  act:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
  act:Hide()
  Setup.action = act

  -- Beolvasás (secure) gomb: az UIParent-hez tartozik, nem az ablakhoz!
  local scan = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate,SecureHandlerStateTemplate")
  Setup.scan = scan
  scan:SetFrameStrata("FULLSCREEN")
  scan:SetSize(230, 34)
  scan:SetPoint("BOTTOM", f, "BOTTOM", 0, 58)
  UI.Skin(scan, 8, col.accentBtn)
  scan.baseC, scan.hoverC = col.accentBtn, col.accentHov
  scan.label = NewText(scan, 14, col.text, "CENTER")
  scan.label:SetPoint("CENTER", scan, "CENTER", 0, 0)
  scan.label:SetText(L.SETUP_SCAN_BTN)
  UI.Hoverable(scan)
  scan:ApplyColor()
  scan:RegisterForClicks("AnyUp", "AnyDown")
  scan:SetAttribute("type", "spell")
  scan:SetScript("PreClick", function(self, _, down) UI.PrepareScan(self, down, "spell") end)
  scan:SetAttribute("_onstate-gccombat", [[ if newstate == "1" then self:Hide() end ]])
  if RegisterStateDriver then RegisterStateDriver(scan, "gccombat", "[combat] 1; 0") end
  scan:Hide()

  -- lábléc
  Setup.next = UI.NewButton(f, 120, 32, L.SETUP_NEXT,
    { radius = 8, base = col.accentBtn, hover = col.accentHov, size = 14 })
  Setup.next:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 16)
  Setup.next:SetScript("OnClick", function()
    if Setup.step >= TOTAL then Setup.Finish(false) else Setup.Go(Setup.step + 1) end
  end)

  Setup.back = UI.NewButton(f, 100, 32, L.SETUP_BACK, { radius = 8, base = col.input, size = 14 })
  Setup.back:SetPoint("RIGHT", Setup.next, "LEFT", -8, 0)
  Setup.back:SetScript("OnClick", function() Setup.Go(Setup.step - 1) end)

  Setup.skip = UI.NewButton(f, 100, 32, L.SETUP_SKIP, { radius = 8, base = col.none, size = 13, color = col.dim })
  Setup.skip:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 16)
  Setup.skip:SetScript("OnClick", function() Setup.Finish(false) end)

  -- élő frissítés
  local acc = 0
  f:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc >= 0.5 then acc = 0; Setup.Live() end
  end)

  f:SetScript("OnShow", function() SyncScanButton() end)
  f:SetScript("OnHide", function()
    SyncScanButton()
    -- bezárás (X / ESC / Kihagyás) = a telepítő nem jön fel újra magától;
    -- a harc miatti automatikus bezárás viszont nem számít befejezésnek
    if not Setup.hiddenByCombat and GC.db then GC.db.ui.setupDone = true end
  end)
end

------------------------------------------------------------------------
-- Harc és automatikus indítás
------------------------------------------------------------------------
GC:On("PLAYER_REGEN_DISABLED", function()
  if Setup.frame and Setup.frame:IsShown() then
    Setup.hiddenByCombat = true
    Setup.frame:Hide()
    Setup.hiddenByCombat = false
  end
end)

GC:On("PLAYER_REGEN_ENABLED", function()
  SyncScanButton()
end)

GC:On("PLAYER_LOGIN", function()
  C_Timer.After(5, function()
    if GC.db and not GC.db.ui.setupDone and not InCombatLockdown() then
      Setup.Show()
    end
  end)
end)
