-- SchurkenRota: zeigt die naechste Faehigkeit der Kampf-Schurken-Rotation (Classic).
-- Laeuft auf dem alten 1.12-Client (Lua 5.0) UND auf offiziellem Classic Era.
-- Hinweis Lua 5.0: kein '#', kein '%', kein string.match, keine '...' im Hauptteil.

-------------------------------------------------------------------------------
-- Einstellungen (hier kannst du anpassen)
-------------------------------------------------------------------------------
local CFG = {
  sndRefresh = 2,   -- Zerhaeckseln erneuern, wenn weniger als X Sekunden uebrig
  sndFullRefresh = 3, -- bei vollen Combopunkten Zerhaeckseln statt Ausweiden, wenn weniger als X s uebrig
  -- Ab so vielen Combopunkten Ausweiden, je nach Level (beim Leveln sterben
  -- Mobs schnell, da lohnen sich 5 Punkte nicht). Erste passende Zeile gilt.
  finisherByLevel = {
    { maxLevel = 19, cp = 3 },
    { maxLevel = 39, cp = 4 },
    { maxLevel = 99, cp = 5 },
  },
  executePct = 20,  -- Ziel unter X % Leben: sofort Ausweiden (ab 2 Combopunkten)
  sndMinPct  = 35,  -- Ziel unter X % Leben: kein Zerhaeckseln mehr (Mob stirbt eh)
  ssCost     = 45,  -- Ersatzwerte; wenn moeglich liest das Addon die echten Kosten aus
  evisCost   = 35,
  sndCost    = 25,
  ripCost    = 10,
  kickCost   = 25,
  kickMinCast = 0.3, -- erst treten, wenn der Zauber noch mind. X s laeuft (sonst zu spaet)
  size       = 52,  -- Groesse des Haupt-Icons
}

-------------------------------------------------------------------------------
-- Zauber-Daten (ID = Rang 1, Icon dient im 1.12-Client zur Erkennung)
-------------------------------------------------------------------------------
local SPELLS = {
  SS   = { id = 1752,  tex = "Interface\\Icons\\Spell_Shadow_RitualOfSacrifice",   label = "Finsterer Stoß" , ranks = { 1752, 1757, 1758, 1759, 1760, 8621, 11293, 11294 } },
  EVIS = { id = 2098,  tex = "Interface\\Icons\\Ability_Rogue_Eviscerate",         label = "Ausweiden" , ranks = { 2098, 6760, 6761, 6762, 8623, 8624, 11299, 11300 } },
  SND  = { id = 5171,  tex = "Interface\\Icons\\Ability_Rogue_SliceDice",          label = "Zerhäckseln" , ranks = { 5171, 6774 } },
  RIP  = { id = 14251, tex = "Interface\\Icons\\Ability_Warrior_Challange",        label = "Gegenstoß" , ranks = { 14251 } , cd = 6 },
  AR   = { id = 13750, tex = "Interface\\Icons\\Spell_Shadow_ShadowWordDominate",  label = "Adrenalinrausch" , ranks = { 13750 } , cd = 300 },
  KICK = { id = 1766,  tex = "Interface\\Icons\\Ability_Kick",                    label = "Tritt" , ranks = { 1766, 1767, 1768, 1769 } , cd = 10 },
  BF   = { id = 13877, tex = "Interface\\Icons\\Ability_Warrior_PunishingBlow",    label = "Klingenwirbel" , ranks = { 13877 } , cd = 120 },
}

-- Ist ein Wert "geheim" (WoW Forever im Kampf)? Dann darf man nicht damit rechnen.
local function IsSecretSafe(v)
  return issecretvalue ~= nil and issecretvalue(v) and true or false
end

-- Alter 1.12-Client hat weder GetSpellInfo noch C_Spell
local LEGACY = not (GetSpellInfo or (C_Spell and C_Spell.GetSpellName))

-------------------------------------------------------------------------------
-- Hilfsfunktionen, die beide Clients abdecken
-------------------------------------------------------------------------------
local function SameTex(a, b)
  return type(a) == "string" and type(b) == "string" and string.lower(a) == string.lower(b)
end

-- Hoechsten wirklich gelernten Rang suchen (nil = noch nicht gelernt).
-- Absichtlich KEIN Blick ins Zauberbuch: dort stehen auch kuenftige,
-- ausgegraute Faehigkeiten, die man noch gar nicht hat.
local function FindKnownRank(s)
  local i
  for i = table.getn(s.ranks), 1, -1 do
    local id = s.ranks[i]
    if (IsPlayerSpell and IsPlayerSpell(id)) or (IsSpellKnown and IsSpellKnown(id)) then
      return id
    end
  end
  return nil
end

-- Spielernamen/Spellbook-Positionen einlesen
local function ScanSpells()
  local key, s
  for key, s in pairs(SPELLS) do s.book = nil end

  if LEGACY then
    -- 1.12: Zauberbuch durchgehen, ueber das Icon zuordnen.
    -- Hoechster Rang steht zuletzt und ueberschreibt niedrigere.
    local i = 1
    while true do
      local name = GetSpellName(i, BOOKTYPE_SPELL)
      if not name then break end
      local tex = GetSpellTexture(i, BOOKTYPE_SPELL)
      for key, s in pairs(SPELLS) do
        if SameTex(tex, s.tex) then s.book = i; s.name = name end
      end
      i = i + 1
    end
  else
    for key, s in pairs(SPELLS) do
      s.knownId = FindKnownRank(s)
      if C_Spell and C_Spell.GetSpellName then
        s.name = C_Spell.GetSpellName(s.id)
      else
        s.name = GetSpellInfo(s.id)
      end
    end
  end
end

local function Known(s)
  if LEGACY then return s.book ~= nil end
  return s.knownId ~= nil
end

-- Echte Energiekosten (ruecksichtigt Talente wie "Verb. Finsterer Stoss")
local function RealCost(s, fallback)
  if C_Spell and C_Spell.GetSpellPowerCost then
    local costs = C_Spell.GetSpellPowerCost(s.knownId or s.id)
    if costs and costs[1] and costs[1].cost then return costs[1].cost end
  end
  return fallback
end

local function Cost(s, fallback)
  local ok, c = pcall(RealCost, s, fallback)
  if ok and type(c) == "number" and not IsSecretSafe(c) then return c end
  return fallback
end

local function FinisherCP()
  local lvl = UnitLevel("player") or 60
  local i, row
  for i, row in ipairs(CFG.finisherByLevel) do
    if lvl <= row.maxLevel then return row.cp end
  end
  return 5
end

-- Leben des Ziels in Prozent. In WoW Forever ist das im Kampf oft "geheim"
-- (Addons duerfen damit nicht rechnen/vergleichen) -> dann 100 % annehmen.
local function IsSecret(v)
  return issecretvalue ~= nil and issecretvalue(v)
end

local function TargetPct()
  local ok, pct = pcall(function()
    local max, cur = UnitHealthMax("target"), UnitHealth("target")
    if IsSecret(max) or IsSecret(cur) then return 100 end
    max, cur = max or 0, cur or 0
    if max <= 0 then return 100 end
    local v = cur * 100 / max
    if v < 0 then v = 0 end      -- Vergleich: wirft, falls doch geheim
    return v
  end)
  if ok and type(pct) == "number" then return pct end
  return 100
end

-- Boss oder Elite? Dann normale Raid-Rota, keine Leveling-Abkuerzungen
local function IsBigTarget()
  local c = UnitClassification and UnitClassification("target")
  return c == "worldboss" or c == "elite" or c == "rareelite" or UnitLevel("target") == -1
end

-- Wann wurde ein Zauber zuletzt gewirkt? (eigenes Mitzaehlen, falls die
-- echte Abklingzeit im Kampf "geheim" ist)
local lastCast = {}

local function OwnCooldownLeft(s)
  if not s.cd or not lastCast[s] then return 0 end
  local left = lastCast[s] + s.cd - GetTime()
  if left < 0 then left = 0 end
  return left
end

-- Restliche Abklingzeit in Sekunden (globale Abklingzeit wird ignoriert)
local function RealCooldownLeft(s)
  local start, dur
  if LEGACY then
    if not s.book then return 999 end
    start, dur = GetSpellCooldown(s.book, BOOKTYPE_SPELL)
  elseif C_Spell and C_Spell.GetSpellCooldown then
    local info = C_Spell.GetSpellCooldown(s.knownId or s.id)
    if info then start, dur = info.startTime, info.duration end
  else
    start, dur = GetSpellCooldown(s.name or s.id)
  end
  if not start or start == 0 or not dur or dur <= 1.5 then return 0 end
  local left = start + dur - GetTime()
  if left < 0 then left = 0 end
  return left
end

local function CooldownLeft(s)
  local ok, left = pcall(RealCooldownLeft, s)
  if ok and type(left) == "number" then return left end
  return OwnCooldownLeft(s)
end

-- Nur fuer Gegenstoss (erst nach einer Parade nutzbar). 1.12 kann das nicht pruefen.
local function RealUsable(s)
  if C_Spell and C_Spell.IsSpellUsable then return C_Spell.IsSpellUsable(s.knownId or s.id) and true end
  if IsUsableSpell and s.name then return IsUsableSpell(s.name) and true end
  return false
end

local function Usable(s)
  local ok, u = pcall(RealUsable, s)
  return ok and u == true
end

-- Restzeit von Zerhaeckseln auf dem Spieler
local function SndLeft()
  if LEGACY then
    local i = 0
    while i < 32 do
      local idx = GetPlayerBuff(i, "HELPFUL")
      if not idx or idx < 0 then break end
      if SameTex(GetPlayerBuffTexture(idx), SPELLS.SND.tex) then
        return GetPlayerBuffTimeLeft(idx) or 0
      end
      i = i + 1
    end
    return 0
  end

  local i
  for i = 1, 40 do
    local name, spellId, expires
    if C_UnitAuras and C_UnitAuras.GetBuffDataByIndex then
      local a = C_UnitAuras.GetBuffDataByIndex("player", i)
      if not a then break end
      name, spellId, expires = a.name, a.spellId, a.expirationTime
    else
      local n, _, _, _, _, e, _, _, _, id = UnitBuff("player", i)
      if not n then break end
      name, spellId, expires = n, id, e
    end
    if name == SPELLS.SND.name or spellId == SPELLS.SND.id then
      if not expires or expires == 0 then return 99 end
      local left = expires - GetTime()
      if left < 0 then left = 0 end
      return left
    end
  end
  return 0
end

local function Energy()
  if UnitPower then return UnitPower("player", 3) end
  return UnitMana("player")
end

local function ComboPoints()
  local cp = 0
  -- 1.12 ignoriert die Argumente, neuere Clients brauchen sie
  if GetComboPoints then cp = GetComboPoints("player", "target") or 0 end
  -- Neuere Clients: Combopunkte als Ressource (Typ 4)
  if cp == 0 and UnitPower and not LEGACY then
    local p = UnitPower("player", 4)
    if type(p) == "number" and p > 0 then cp = p end
  end
  return cp
end

-------------------------------------------------------------------------------
-- Die Rotation: liefert (Zauber, Energiekosten)
-------------------------------------------------------------------------------
-- Wirkt das Ziel gerade einen unterbrechbaren Zauber? Liefert Restzeit oder nil.
-- (Der alte 1.12-Client kennt UnitCastingInfo nicht -> dort kein Tritt-Hinweis.)
local function RealTargetCastLeft()
  if not UnitCastingInfo then return nil end
  local name, _, _, _, endMs, _, _, notInterruptible = UnitCastingInfo("target")
  if not name and UnitChannelInfo then
    local _
    name, _, _, _, endMs, _, notInterruptible = UnitChannelInfo("target")
  end
  if name == nil then return nil end
  -- Geheime Werte: "unterbrechbar?" unbekannt -> trotzdem Tritt vorschlagen,
  -- Restzeit unbekannt -> so tun, als liefe der Zauber noch 1 Sekunde.
  if not IsSecretSafe(notInterruptible) and notInterruptible then return nil end
  if endMs == nil or IsSecretSafe(endMs) then return 1 end
  return endMs / 1000 - GetTime()
end

local function TargetCastLeft()
  local ok, left = pcall(RealTargetCastLeft)
  if ok then return left end
  return nil
end

-- Wie viele Combopunkte braucht es fuer Ausweiden, und ist es jetzt soweit?
-- Gleiche Regeln wie die Rota: Level-Stufen, Bosse immer 5, fast tote Mobs ab 2.
local function FinisherState(cp)
  local big = IsBigTarget()
  local need = big and 5 or FinisherCP()
  local ready = cp >= need or (not big and cp >= 2 and TargetPct() < CFG.executePct)
  return need, ready
end

local function NextSpell(cp, energy, snd)
  -- 0) Ziel zaubert -> Tritt hat Vorrang vor allem anderen
  local castLeft = TargetCastLeft()
  if castLeft and castLeft > CFG.kickMinCast and Known(SPELLS.KICK)
     and CooldownLeft(SPELLS.KICK) == 0 then
    return SPELLS.KICK, Cost(SPELLS.KICK, CFG.kickCost)
  end

  local big      = IsBigTarget()
  local pct      = TargetPct()
  local finisher = big and 5 or FinisherCP()
  -- Zerhaeckseln nur, wenn gelernt und das Ziel nicht ohnehin gleich stirbt
  local useSnd   = Known(SPELLS.SND) and (big or pct >= CFG.sndMinPct)

  -- 1) Ziel fast tot -> sofort Ausweiden (nicht bei Bossen)
  if not big and cp >= 2 and pct < CFG.executePct and Known(SPELLS.EVIS) then
    return SPELLS.EVIS, Cost(SPELLS.EVIS, CFG.evisCost)
  end
  -- 2) Zerhaeckseln fehlt oder laeuft gleich aus
  if useSnd and cp >= 1 and snd < CFG.sndRefresh then
    return SPELLS.SND, Cost(SPELLS.SND, CFG.sndCost)
  end
  -- 3) Volle Combopunkte: laeuft Zerhaeckseln bald aus, lieber lang erneuern
  if useSnd and cp >= finisher and snd < CFG.sndFullRefresh then
    return SPELLS.SND, Cost(SPELLS.SND, CFG.sndCost)
  end
  -- 4) Genug Combopunkte -> Ausweiden
  if cp >= finisher and Known(SPELLS.EVIS) then
    return SPELLS.EVIS, Cost(SPELLS.EVIS, CFG.evisCost)
  end
  -- 5) Gegenstoss nach Parade (Talent)
  if Known(SPELLS.RIP) and Usable(SPELLS.RIP) and CooldownLeft(SPELLS.RIP) == 0 then
    return SPELLS.RIP, Cost(SPELLS.RIP, CFG.ripCost)
  end
  -- 6) Combopunkte aufbauen
  return SPELLS.SS, Cost(SPELLS.SS, CFG.ssCost)
end

-------------------------------------------------------------------------------
-- Oberflaeche
-------------------------------------------------------------------------------
local f = CreateFrame("Frame", "SchurkenRotaFrame", UIParent)
f:SetWidth(CFG.size + 80)
f:SetHeight(CFG.size + 34)
f:SetPoint("CENTER", UIParent, "CENTER", 0, -160)
f:SetMovable(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")

local bg = f:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints(f)
if bg.SetColorTexture then bg:SetColorTexture(0, 0, 0, 0.35) else bg:SetTexture(0, 0, 0, 0.35) end

local icon = f:CreateTexture(nil, "ARTWORK")
icon:SetWidth(CFG.size); icon:SetHeight(CFG.size)
icon:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -4)
icon:SetTexture(SPELLS.SS.tex)

local nameText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
nameText:SetPoint("TOPLEFT", icon, "TOPRIGHT", 6, 0)

local energyText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
energyText:SetPoint("TOPLEFT", nameText, "BOTTOMLEFT", 0, -3)

local sndText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
sndText:SetPoint("TOPLEFT", energyText, "BOTTOMLEFT", 0, -3)

-- Combopunkte als 5 Punkte unter dem Icon
local dots = {}
local d
for d = 1, 5 do
  -- Keine Grafikdatei (die alte ComboPoint-Grafik fehlt in neueren Clients):
  -- weisses Quadrat, das per SetVertexColor eingefaerbt wird.
  local t = f:CreateTexture(nil, "ARTWORK")
  t:SetWidth(10); t:SetHeight(10)
  if t.SetColorTexture then t:SetColorTexture(1, 1, 1, 1) else t:SetTexture(1, 1, 1, 1) end
  t:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", (d - 1) * 12, -4)
  dots[d] = t
end

-- Kleine Icons fuer Cooldowns (nur sichtbar, wenn bereit)
local function SmallIcon(s, xOff)
  local t = f:CreateTexture(nil, "ARTWORK")
  t:SetWidth(22); t:SetHeight(22)
  t:SetTexture(s.tex)
  t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", xOff, 4)
  return t
end
local arIcon = SmallIcon(SPELLS.AR, -30)
local bfIcon = SmallIcon(SPELLS.BF, -4)

-- Zwei Ansichten: "combo" = Icon + Name + Combopunkte, "voll" = zusaetzlich
-- Energie, Zerhaeckseln-Restzeit und Cooldown-Icons
local function ComboOnly()
  return not SchurkenRotaDB or SchurkenRotaDB.mode ~= "voll"
end

local function ApplyLayout()
  local full = not ComboOnly()
  local dotSize, gap = 10, 12
  if full then
    f:SetWidth(CFG.size + 80); f:SetHeight(CFG.size + 34)
    icon:Show(); nameText:Show(); energyText:Show(); sndText:Show()
  else
    dotSize, gap = 18, 22
    f:SetWidth(44 + 5 * gap + 8); f:SetHeight(48)
    icon:SetWidth(40); icon:SetHeight(40)
    icon:Show(); nameText:Show(); energyText:Hide(); sndText:Hide()
    arIcon:Hide(); bfIcon:Hide()
  end
  if full then icon:SetWidth(CFG.size); icon:SetHeight(CFG.size) end
  for d = 1, 5 do
    dots[d]:SetWidth(dotSize); dots[d]:SetHeight(dotSize)
    dots[d]:ClearAllPoints()
    if full then
      dots[d]:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", (d - 1) * gap, -4)
    else
      dots[d]:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 6 + (d - 1) * gap, 0)
    end
  end
end

-------------------------------------------------------------------------------
-- Aktualisierung
-------------------------------------------------------------------------------
local function HasEnemyTarget()
  return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")
end

local function Refresh()
  local db = SchurkenRotaDB
  local active = HasEnemyTarget()
  if not active and db and db.locked then f:Hide(); return end
  f:Show()

  local cp = ComboPoints()
  local ok, need, ready = pcall(FinisherState, cp)
  if not ok then need, ready = 5, cp >= 5 end
  for d = 1, 5 do
    if d <= cp and ready then
      dots[d]:SetVertexColor(0.2, 1, 0.2)       -- gruen: jetzt Ausweiden
    elseif d <= cp then
      dots[d]:SetVertexColor(1, 0.85, 0)        -- gelb: gesammelt
    elseif d <= need then
      dots[d]:SetVertexColor(0.4, 0.4, 0.4)     -- grau: fehlt noch bis Ausweiden
    else
      dots[d]:SetVertexColor(0.12, 0.12, 0.12)  -- dunkel: optional
    end
  end
  local energy = Energy()
  local okS, snd = pcall(SndLeft)
  if not okS or type(snd) ~= "number" then snd = 0 end
  local okN, spell, cost = pcall(NextSpell, cp, energy, snd)
  if not okN or not spell then
    -- Notfall: gleiche Regel wie die Punkte-Farbe
    if ready and Known(SPELLS.EVIS) then spell, cost = SPELLS.EVIS, CFG.evisCost
    else spell, cost = SPELLS.SS, CFG.ssCost end
  end

  icon:SetTexture(spell.tex)
  nameText:SetText(spell.name or spell.label)
  if spell == SPELLS.KICK then
    nameText:SetTextColor(1, 0.2, 0.2)     -- rot: unterbrechen!
  else
    nameText:SetTextColor(1, 0.82, 0)      -- normales Gelb
  end
  local okE, enough = pcall(function() return energy >= cost end)
  if okE and not enough then
    icon:SetVertexColor(0.4, 0.4, 0.4)    -- Energie sammeln
  else
    icon:SetVertexColor(1, 1, 1)          -- jetzt druecken
  end
  if ComboOnly() then return end   -- Rest der Anzeige nur im vollen Modus

  energyText:SetText(tostring(energy) .. " Energie")
  if snd > 0 then
    sndText:SetText(string.format("%s: %.1fs", SPELLS.SND.name or SPELLS.SND.label, snd))
  else
    sndText:SetText("|cffff4040" .. (SPELLS.SND.name or SPELLS.SND.label) .. " fehlt|r")
  end

  if Known(SPELLS.AR) and CooldownLeft(SPELLS.AR) == 0 then arIcon:Show() else arIcon:Hide() end
  if Known(SPELLS.BF) and CooldownLeft(SPELLS.BF) == 0 then bfIcon:Show() else bfIcon:Hide() end
end

-- OnUpdate auf einem eigenen Frame, damit es auch laeuft, wenn f versteckt ist
local ticker = CreateFrame("Frame")
local acc = 0
ticker:SetScript("OnUpdate", function(self, elapsed)
  acc = acc + (elapsed or arg1 or 0)
  if acc < 0.1 then return end
  acc = 0
  local ok, err = pcall(Refresh)
  if not ok and not ticker.reported then
    ticker.reported = true   -- nur einmal melden, nicht 10x pro Sekunde
    DEFAULT_CHAT_FRAME:AddMessage("|cffff4040SchurkenRota Fehler:|r " .. tostring(err))
  end
end)
ticker:Hide()   -- erst nach dem Laden starten

-------------------------------------------------------------------------------
-- Verschieben & Position speichern
-------------------------------------------------------------------------------
f:SetScript("OnDragStart", function(self)
  self = self or this
  if not SchurkenRotaDB.locked then self:StartMoving() end
end)
f:SetScript("OnDragStop", function(self)
  self = self or this
  self:StopMovingOrSizing()
  local point, _, relPoint, x, y = self:GetPoint()
  SchurkenRotaDB.point, SchurkenRotaDB.relPoint = point, relPoint
  SchurkenRotaDB.x, SchurkenRotaDB.y = x, y
end)

local function ApplyPosition()
  local db = SchurkenRotaDB
  if db.point then
    f:ClearAllPoints()
    f:SetPoint(db.point, UIParent, db.relPoint or db.point, db.x or 0, db.y or 0)
  end
  f:EnableMouse(not db.locked)
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
-- pcall: Ereignisse, die ein Client nicht kennt, werfen sonst einen Fehler
-- und stoppen das ganze Addon (z.B. LEARNED_SPELL_IN_TAB in WoW Forever).
local evName
for _, evName in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "UNIT_SPELLCAST_SUCCEEDED" }) do
  pcall(ev.RegisterEvent, ev, evName)
end
ev:SetScript("OnEvent", function(self, e, a1, a2, a3)
  e = e or event
  a1 = a1 or arg1
  if e == "UNIT_SPELLCAST_SUCCEEDED" then
    -- a1 = Einheit, a3 = Zauber-ID. Merkt sich, wann z.B. Tritt benutzt wurde.
    pcall(function()
      if a1 ~= "player" then return end
      local _, sp, r
      for _, sp in pairs(SPELLS) do
        for _, r in ipairs(sp.ranks) do
          if r == a3 then lastCast[sp] = GetTime() end
        end
      end
    end)
    return
  end
  if e == "ADDON_LOADED" and a1 == "SchurkenRota" then
    if not SchurkenRotaDB then SchurkenRotaDB = { locked = false } end
    ApplyPosition()
    ApplyLayout()
  elseif e == "PLAYER_ENTERING_WORLD" then
    local _, class = UnitClass("player")
    if class ~= "ROGUE" then f:Hide(); ticker:Hide(); return end
    ScanSpells()
    ticker:Show()
    if not f.announced then
      f.announced = true
      DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99SchurkenRota|r geladen. /rr test zeigt den Zustand.")
    end
  else
    ScanSpells()
  end
end)

-------------------------------------------------------------------------------
-- Befehle: /rr lock | unlock | combo | voll | reset
-------------------------------------------------------------------------------
SLASH_SCHURKENROTA1 = "/rr"
SLASH_SCHURKENROTA2 = "/schurkenrota"
SlashCmdList["SCHURKENROTA"] = function(msg)
  msg = string.lower(msg or "")
  if msg == "lock" then
    SchurkenRotaDB.locked = true
    DEFAULT_CHAT_FRAME:AddMessage("SchurkenRota: gesperrt (nur mit feindlichem Ziel sichtbar).")
  elseif msg == "unlock" then
    SchurkenRotaDB.locked = false
    DEFAULT_CHAT_FRAME:AddMessage("SchurkenRota: entsperrt, mit linker Maustaste verschieben.")
  elseif msg == "combo" then
    SchurkenRotaDB.mode = "combo"
    ApplyLayout()
    DEFAULT_CHAT_FRAME:AddMessage("SchurkenRota: nur Combopunkte.")
  elseif msg == "voll" then
    SchurkenRotaDB.mode = "voll"
    ApplyLayout()
    DEFAULT_CHAT_FRAME:AddMessage("SchurkenRota: komplette Rota-Anzeige.")
  elseif msg == "test" then
    local out = DEFAULT_CHAT_FRAME
    local cp = ComboPoints()
    local need, ready = FinisherState(cp)
    out:AddMessage("|cff33ff99SchurkenRota test|r")
    out:AddMessage("  Modus: " .. (ComboOnly() and "combo" or "voll") ..
                   ", gesperrt: " .. tostring(SchurkenRotaDB.locked) ..
                   ", Fenster sichtbar: " .. tostring(f:IsShown()) ..
                   ", Updates laufen: " .. tostring(ticker:IsShown()))
    out:AddMessage("  Level: " .. tostring(UnitLevel("player")) ..
                   ", feindl. Ziel: " .. tostring(HasEnemyTarget() and true or false))
    out:AddMessage("  Combopunkte: " .. cp .. " (Ausweiden ab " .. need .. ", bereit: " .. tostring(ready) .. ")")
    local k
    for _, k in ipairs({ "SS", "EVIS", "SND", "KICK", "RIP", "AR", "BF" }) do
      local sp = SPELLS[k]
      out:AddMessage("  " .. (sp.name or sp.label) .. ": " ..
                     (Known(sp) and "|cff00ff00gelernt|r" or "|cffff4040nicht gelernt|r"))
    end
  elseif msg == "reset" then
    SchurkenRotaDB.point = nil
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", 0, -160)
    DEFAULT_CHAT_FRAME:AddMessage("SchurkenRota: Position zurückgesetzt.")
  else
    DEFAULT_CHAT_FRAME:AddMessage("SchurkenRota: /rr test | lock | unlock | combo | voll | reset")
  end
  ApplyPosition()
end
