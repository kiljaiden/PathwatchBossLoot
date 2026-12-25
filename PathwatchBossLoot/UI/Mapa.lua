--[[ Pathwatch Boss Loot - UI/Mapa.lua
     · Mapa del mundo (como lo hacía YssBossLoot, con código propio): cada jefe sale en el mapa de su instancia, en su
       planta, con su retrato 3D sobre un remolino que gira y el nombre encima. Muertos en tu bloqueo en gris con una
       marca; jefes con deseos con una estrella. Botín de los bichos a la derecha del mapa.
     · Clic en un jefe: el botín se abre ENCIMA del mapa, por dificultades (10, 25, 10 heroico, 25 heroico...), con
       flechas para pasar de jefe, filtro, «Diario» y «Ocultar botín». Clic en una dificultad: la amplía.
       Dentro de la instancia se abre directamente la dificultad en la que estás.
     · Abajo a la izquierda del mapa: «Mostrar jefes» y el botón «Botín» con todas las instancias.
     · Texto de los objetos: de qué jefe cae, en qué instancia y dificultad, la probabilidad y cuántas veces lo viste.
     · Avisos de la lista de deseos: al entrar, al poner al jefe de objetivo y cuando cae.
     · Botón del minimapa. ]]
local _, ns = ...
local B = ns.B
local UI = B.UI
local C = UI.C
local M = B.MEDIA

local function Shown(f, on) if on then f:Show() else f:Hide() end end
local function Rotate(tex, a)
  local c, s = math.cos(a), math.sin(a)
  local function p(x, y) return 0.5 + (x * c - y * s), 0.5 + (x * s + y * c) end
  local ulx, uly = p(-0.5, -0.5); local llx, lly = p(-0.5, 0.5); local urx, ury = p(0.5, -0.5); local lrx, lry = p(0.5, 0.5)
  tex:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
end
local function DiffLabel(i, d) for _, x in ipairs(B:DiffNames(i)) do if x[1] == d then return x[2] end end return "" end
local function HasWish(b, d) for _, it in ipairs(B:ParseLoot(b.botin and b.botin[d])) do if B:IsWished(it.id) then return true end end end

local overlay, pins, entrances = nil, {}, {}

-------------------------------------------------------------------------------
-- Botín encima del mapa
-------------------------------------------------------------------------------
local LP   -- el panel
local COLW, ROWH = 236, 26

local function ItemRow(parent)
  local r = CreateFrame("Button", nil, parent)
  r:SetSize(COLW - 6, ROWH - 2)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.hl = UI.Tex(r, "BACKGROUND", { 1, 1, 1 }, 0.07); r.hl:SetAllPoints(); r.hl:Hide()
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(22, 22); r.icon:SetPoint("LEFT", 1, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.qb = UI.Border(r.icon, C.line)
  r.star = r:CreateTexture(nil, "OVERLAY"); r.star:SetSize(12, 12); r.star:SetPoint("TOPLEFT", r.icon, "TOPLEFT", -4, 4)
  r.star:SetTexture("Interface\\COMMON\\ReputationStar"); r.star:SetTexCoord(0, 0.5, 0, 0.5)
  r.name = UI.Text(r, 11, C.text); r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0); r.name:SetPoint("RIGHT", -38, 0); r.name:SetJustifyH("LEFT")
  r.ch = UI.Text(r, 10, C.dim); r.ch:SetPoint("RIGHT", -2, 0); r.ch:SetJustifyH("RIGHT")
  r:SetScript("OnEnter", function(self)
    self.hl:Show()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("item:" .. self.id)
    GameTooltip:AddLine("Clic derecho: " .. (B:IsWished(self.id) and "quitar de" or "añadir a") .. " tus deseos", 0.55, 0.6, 0.66)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self, btn)
    if btn == "RightButton" then B:ToggleWish(self.id); LP:Fill(true) return end
    local _, link = GetItemInfo(self.id)
    if link then HandleModifiedItemClick(link) end
  end)
  return r
end

local function DiffPanel(i)
  local p = LP.sets[i]
  if p then return p end
  p = CreateFrame("Frame", nil, LP)
  p.bg = UI.Tex(p, "BACKGROUND", C.card, 0.55); p.bg:SetAllPoints()
  p.edge = UI.Border(p, C.line)
  p.head = CreateFrame("Button", nil, p); p.head:SetHeight(24); p.head:SetPoint("TOPLEFT"); p.head:SetPoint("TOPRIGHT")
  p.head.bg = UI.Tex(p.head, "BACKGROUND", C.cardHi, 0.9); p.head.bg:SetAllPoints()
  p.head.t = UI.Text(p.head, 13, C.text, "OUTLINE"); p.head.t:SetPoint("LEFT", 10, 0)
  p.head.n = UI.Text(p.head, 10, C.dim); p.head.n:SetPoint("RIGHT", -10, 0)
  p.head.hl = UI.Tex(p.head, "HIGHLIGHT", C.accent, 0.15); p.head.hl:SetAllPoints()
  p.head:SetScript("OnClick", function() LP.max = (LP.max ~= p.diff) and p.diff or nil; LP:Layout(true) end)
  p.head:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(LP.max == p.diff and "Clic: ver todas las dificultades" or "Clic: ampliar esta dificultad", 1, 1, 1); GameTooltip:Show() end)
  p.head:SetScript("OnLeave", function() GameTooltip:Hide() end)
  p.sf, p.child = UI.Scroll(p)
  p.sf:SetPoint("TOPLEFT", 4, -28); p.sf:SetPoint("BOTTOMRIGHT", -8, 4)
  p.rows = {}
  p.empty = UI.Text(p, 11, C.faint); p.empty:SetPoint("TOP", 0, -40); p.empty:SetText("Nada que mostrar con este filtro.")
  LP.sets[i] = p
  return p
end

local function BuildLoot()
  LP = CreateFrame("Frame", "PathwatchBL_BotinMapa", overlay)
  LP:SetAllPoints(overlay); LP:SetFrameLevel(overlay:GetFrameLevel() + 30); LP:EnableMouse(true); LP:EnableMouseWheel(true)
  LP:SetScript("OnMouseWheel", function() end)
  LP:Hide()
  LP.bg = UI.Tex(LP, "BACKGROUND", { 0, 0, 0 }, 0.82); LP.bg:SetAllPoints()
  LP.edge = UI.Border(LP, C.accentDim)
  LP.title = UI.Text(LP, 22, C.text, "OUTLINE"); LP.title:SetPoint("TOP", 0, -10)
  LP.sub = UI.Text(LP, 11, C.dim); LP.sub:SetPoint("TOP", LP.title, "BOTTOM", 0, -3)
  LP.prev = UI.Button(LP, "<", 30, 30, "ghost", function() LP:Step(-1) end); LP.prev:SetPoint("TOPLEFT", 10, -10); LP.prev.tip = { "Jefe anterior" }
  LP.next = UI.Button(LP, ">", 30, 30, "ghost", function() LP:Step(1) end); LP.next:SetPoint("LEFT", LP.prev, "RIGHT", 4, 0); LP.next.tip = { "Jefe siguiente" }
  LP.close = UI.Button(LP, "x", 26, 26, "flat", function() LP:Close() end); LP.close:SetPoint("TOPRIGHT", -8, -8)
  LP.diario = UI.Button(LP, "Diario", 70, 24, "ghost", function() local b = LP.b; LP:Close(true); B.Window:OpenBoss(b) end)
  LP.diario:SetPoint("RIGHT", LP.close, "LEFT", -6, 0); LP.diario.tip = { "Diario", "Abre al jefe en el diario: modelo, habilidades, misiones y todos los filtros." }
  LP.filter = UI.Button(LP, "Filtro", 70, 24, "ghost", function(self)
    local db = B.db.loot
    local items = { { text = "Calidad", title = true } }
    for _, q in ipairs(B.Filters.QUALITY) do items[#items + 1] = { text = q[2], checked = db.minQuality == q[1], func = function() db.minQuality = q[1]; LP:Fill(true) end } end
    items[#items + 1] = { text = "Más", title = true }
    items[#items + 1] = { text = "Solo lo que puedo usar", checked = db.onlyUsable, func = function() db.onlyUsable = not db.onlyUsable; LP:Fill(true) end }
    items[#items + 1] = { text = "Probabilidad de caída", checked = db.showChance, func = function() db.showChance = not db.showChance; LP:Fill(true) end }
    UI.Menu():Open(self, items)
  end)
  LP.filter:SetPoint("RIGHT", LP.diario, "LEFT", -6, 0)
  LP.hide = UI.Button(LP, "Ocultar botín", 120, 24, "primary", function() LP:Close() end); LP.hide:SetPoint("BOTTOM", 0, 8)
  -- consulta de objetos al servidor
  LP.bar = CreateFrame("StatusBar", nil, LP); LP.bar:SetSize(220, 12); LP.bar:SetPoint("BOTTOMLEFT", 12, 14)
  LP.bar:SetStatusBarTexture(M .. "Bar"); LP.bar:SetStatusBarColor(C.accent[1], C.accent[2], C.accent[3])
  LP.bar.bg = UI.Tex(LP.bar, "BACKGROUND", C.input, 1); LP.bar.bg:SetAllPoints()
  LP.bar.t = UI.Text(LP.bar, 9, C.text, "OUTLINE"); LP.bar.t:SetPoint("CENTER")
  LP.sets = {}

  -- abrir y cerrar con zum desde el jefe
  LP:SetScript("OnUpdate", function(self, el)
    if not self.anim then return end
    local a = self.anim
    a.t = math.min(1, a.t + el / 0.3)
    local k = a.out and (1 - a.t) or a.t
    k = 1 - (1 - k) * (1 - k)
    local sc = 0.05 + 0.95 * k
    self:SetScale(sc); self:SetAlpha(math.sqrt(k))
    self:ClearAllPoints()
    self:SetPoint("CENTER", overlay, "CENTER", a.x * (1 - k) / sc, a.y * (1 - k) / sc)
    self:SetSize(overlay:GetWidth(), overlay:GetHeight())
    if a.t >= 1 then
      self.anim = nil
      self:SetScale(1); self:SetAlpha(1); self:ClearAllPoints(); self:SetAllPoints(overlay)
      if a.out then self:Hide() end
    end
  end)

  function LP:Open(b, fromX, fromY)
    self.b, self.inst = b, b.inst
    self.max = nil
    local here = B:InstanceHere()
    if here == b.inst then self.max = B:CurrentDiff(b.inst) end
    self:Fill()
    self:Show()
    self.anim = { t = 0, x = (fromX or 0), y = (fromY or 0) }
  end
  function LP:Close(now)
    if now or not self:IsShown() then self.anim = nil; self:Hide() return end
    local x, y = self.anim and self.anim.x or 0, self.anim and self.anim.y or 0
    self.anim = { t = 0, out = true, x = self.fromX or x, y = self.fromY or y }
  end
  function LP:Step(d)
    local list = self.inst.jefes
    local k = self.b.index + d
    if k < 1 or k > #list then return end
    self.b = list[k]; self.max = self.max
    self:Fill()
  end

  function LP:Fill(keep)
    local b, i = self.b, self.inst
    if not b then return end
    self.title:SetText(b.nombreTxt)
    local total = 0
    for _, x in ipairs(i.jefes) do if not x.limpieza then total = total + 1 end end
    self.sub:SetText(i.nombreTxt .. (b.limpieza and "" or ("  ·  jefe " .. b.index .. " de " .. total)))
    UI.Enabled(self.prev, b.index > 1); UI.Enabled(self.next, b.index < #i.jefes)
    local db = B.db.loot
    local flt = { minQuality = db.minQuality, onlyUsable = db.onlyUsable, slot = "", stat = "", armor = "", search = "" }
    local pending, asked = 0, 0
    self.used = {}
    for k, dn in ipairs(B:DiffNames(i)) do
      local d = dn[1]
      local p = DiffPanel(k)
      p.diff = d
      local list = {}
      for _, it in ipairs(B:ParseLoot(b.botin and b.botin[d])) do
        local name = B:Item(it.id, true)
        if not name then pending = pending + 1 end
        asked = asked + 1
        if B.Filters:Pass(it.id, flt) then list[#list + 1] = it end
      end
      table.sort(list, function(x, y) local wx, wy = B:IsWished(x.id), B:IsWished(y.id); if wx ~= wy then return wx end; return x.chance > y.chance end)
      p.list = list
      local killed = B:Killed(i, d, b.npc)
      p.head.t:SetText(dn[2] .. (killed and "  |cff5cdb75(muerto)|r" or ""))
      p.head.n:SetText(#list .. " objetos")
      self.used[#self.used + 1] = p
    end
    for k = #self.used + 1, #self.sets do self.sets[k]:Hide() end
    Shown(self.bar, pending > 0)
    if pending > 0 then self.bar:SetMinMaxValues(0, asked); self.bar:SetValue(asked - pending); self.bar.t:SetText(("Consultando objetos al servidor: %d/%d"):format(asked - pending, asked)) end
    self:Layout()
  end

  function LP:Layout()
    local W, H = overlay:GetWidth(), overlay:GetHeight()
    local top, bottom, pad = 58, 42, 8
    local sets = self.used or {}
    local n = #sets
    local cur = B:CurrentDiff(self.inst)
    local vis = {}
    for _, p in ipairs(sets) do if not self.max or p.diff == self.max then vis[#vis + 1] = p else p:Hide() end end
    local cols = (#vis >= 2) and 2 or 1
    local rows = math.ceil(#vis / cols)
    local pw = (W - pad * (cols + 1)) / cols
    local ph = (H - top - bottom - pad * (rows - 1)) / rows
    for k, p in ipairs(vis) do
      local c, r = (k - 1) % cols, math.floor((k - 1) / cols)
      p:ClearAllPoints(); p:SetSize(pw, ph); p:SetPoint("TOPLEFT", pad + c * (pw + pad), -top - r * (ph + pad))
      p.edge:SetColor(p.diff == cur and C.accent or C.line)
      p.head.bg:SetVertexColor((p.diff == cur and C.accentDim or C.cardHi)[1], (p.diff == cur and C.accentDim or C.cardHi)[2], (p.diff == cur and C.accentDim or C.cardHi)[3], 0.9)
      p:Show()
      -- objetos en columnas
      local ncol = math.max(1, math.floor((pw - 12) / COLW))
      for idx, it in ipairs(p.list) do
        local row = p.rows[idx] or ItemRow(p.child); p.rows[idx] = row
        row.id = it.id
        local name, _, q, _, _, _, _, _, tex = B:Item(it.id)
        row.icon:SetTexture(tex or GetItemIcon(it.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
        if name then
          local rr, gg, bb = GetItemQualityColor(q or 1)
          row.name:SetText(name); row.name:SetTextColor(rr, gg, bb); row.qb:SetColor({ rr, gg, bb })
        else
          row.name:SetText("Cargando..."); row.name:SetTextColor(C.faint[1], C.faint[2], C.faint[3]); row.qb:SetColor(C.line)
        end
        row.ch:SetText(B.db.loot.showChance and (it.chance >= 100 and "100%" or (it.chance >= 1 and ("%.0f%%"):format(it.chance) or ("%.1f%%"):format(it.chance))) or "")
        Shown(row.star, B:IsWished(it.id))
        local c2, r2 = (idx - 1) % ncol, math.floor((idx - 1) / ncol)
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", c2 * COLW, -r2 * ROWH); row:Show()
      end
      for idx = #p.list + 1, #p.rows do p.rows[idx]:Hide() end
      p.sf:SetContentHeight(math.ceil(#p.list / ncol) * ROWH)
      Shown(p.empty, #p.list == 0)
    end
  end
end

B:Listen("ITEM", function()
  if LP and LP:IsShown() and not LP.pending then
    LP.pending = true
    B:After(0.25, function() LP.pending = nil; if LP:IsShown() then LP:Fill(true) end end)
  end
end)
B:Listen("WISH", function() if LP and LP:IsShown() then LP:Fill(true) end end)

function B:OpenMapLoot(b, pin)
  if not overlay then return end
  if not LP then BuildLoot() end
  local x, y = 0, 0
  if pin then
    local px, py = pin:GetCenter()
    local ox, oy = overlay:GetCenter()
    if px and ox then x, y = px - ox, py - oy end
  end
  LP.fromX, LP.fromY = x, y
  LP:Open(b, x, y)
end
function B:HideCard() end   -- (compatibilidad: ya no hay tarjeta flotante)

-------------------------------------------------------------------------------
-- Retratos de los jefes en el mapa del mundo
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
-- Miniatura de cada jefe: su icono de logro del juego (Achievement_Boss_...). Se buscan solos en los logros y
-- estadísticas del cliente (el jefe sale en el nombre o la descripción); y si no, una lista propia por id de PNJ.
-------------------------------------------------------------------------------
local BAG = "Interface\\Icons\\INV_Misc_Bag_10"
local KNOWN = {
  -- Ciudadela de la Corona de Hielo
  [36612] = "LordMarrowgar", [36855] = "LadyDeathwhisper", [37813] = "Saurfang", [36626] = "Festergutrotface", [36627] = "Festergutrotface",
  [36678] = "ProfPutricide", [37970] = "PrinceTaldaram", [37972] = "PrinceTaldaram", [37973] = "PrinceTaldaram", [37955] = "LanaThel",
  [36789] = "ShadeOfEranikus", [36853] = "Sindragosa", [36597] = "LichKing",
  -- Naxxramas
  [15956] = "Anubrekhan", [15953] = "GrandWidowFaerlina", [15952] = "Maexxna", [15954] = "NothThePlaguebringer", [15936] = "HeiganTheUnclean",
  [16011] = "Loatheb", [16061] = "InstructorRazuvious", [16060] = "GothikTheHarvester", [16064] = "FourHorsemen", [16062] = "FourHorsemen",
  [16063] = "FourHorsemen", [16065] = "FourHorsemen", [30549] = "FourHorsemen", [16028] = "Patchwerk", [15931] = "Grobbulus", [15932] = "Gluth",
  [15928] = "Thaddius", [15989] = "Sapphiron", [15990] = "KelThuzad_01",
  -- Ulduar
  [33113] = "FlameLeviathan_01", [33118] = "Ignis_01", [33186] = "Razorscale", [33293] = "XT002Deconstructor_01", [32867] = "TheIronCouncil_01",
  [32927] = "TheIronCouncil_01", [32857] = "TheIronCouncil_01", [32930] = "Kologarn_01", [33515] = "Auriaya_01", [32845] = "Hodir_01",
  [32865] = "Thorim", [32906] = "Freya_01", [33350] = "Mimiron_01", [33432] = "Mimiron_01", [33271] = "GeneralVezax_01", [33288] = "YoggSaron_01",
  [32871] = "AlgalonTheObserver_01",
  -- otras
  [10184] = "Onyxia", [11502] = "Ragnaros", [11583] = "Nefarion", [15727] = "CThun", [22917] = "Illidan", [25315] = "KilJaedan",
}
local iconOf, scanned = {}, false
local function Scan()
  scanned = true
  local byName = {}
  for _, i in ipairs(B.inst) do for _, b in ipairs(i.jefes) do if not b.limpieza and b.nombreTxt then byName[#byName + 1] = b end end end
  local function look(cat)
    for k = 1, (GetCategoryNumAchievements(cat) or 0) do
      local _, name, _, _, _, _, _, desc, _, icon = GetAchievementInfo(cat, k)
      if icon and icon:lower():find("achievement_boss", 1, true) then
        local text = ((name or "") .. " " .. (desc or "")):lower()
        for _, b in ipairs(byName) do
          if not iconOf[b] and #b.nombreTxt > 3 and text:find(b.nombreTxt:lower(), 1, true) then iconOf[b] = icon end
        end
      end
    end
  end
  for _, cat in ipairs(GetCategoryList and GetCategoryList() or {}) do pcall(look, cat) end
  for _, cat in ipairs(GetStatisticsCategoryList and GetStatisticsCategoryList() or {}) do pcall(look, cat) end
end
local probe = UIParent:CreateTexture(nil, "BACKGROUND"); probe:Hide()
local function BossIcon(b)
  if b.limpieza then return BAG end
  if not scanned then Scan() end
  if iconOf[b] ~= nil then return iconOf[b] or nil end
  local k = b.npc and KNOWN[b.npc]
  if k then
    local path = "Interface\\Icons\\Achievement_Boss_" .. k
    if probe:SetTexture(path) then iconOf[b] = path; return path end
  end
  iconOf[b] = false
end
B.BossIcon = BossIcon

local function Pin(i)
  local p = pins[i]
  if p then return p end
  p = CreateFrame("Button", nil, overlay)
  p:SetFrameLevel(overlay:GetFrameLevel() + 2)
  p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  p.swirl = p:CreateTexture(nil, "BACKGROUND"); p.swirl:SetTexture(M .. "Remolino"); p.swirl:SetPoint("CENTER"); p.swirl:SetBlendMode("ADD")
  p.disc = p:CreateTexture(nil, "BORDER"); p.disc:SetTexture(M .. "Circle"); p.disc:SetPoint("CENTER"); p.disc:SetVertexColor(0.03, 0.03, 0.05, 0.75)
  p.model = CreateFrame("PlayerModel", nil, p); p.model:SetPoint("CENTER"); p.model:EnableMouse(false); p.model.portrait = true; p.model.facing = 0
  p.icon = p:CreateTexture(nil, "ARTWORK"); p.icon:SetPoint("CENTER"); p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  p.frame = p:CreateTexture(nil, "OVERLAY"); p.frame:SetTexture(M .. "Ring"); p.frame:SetPoint("CENTER")
  p.top = CreateFrame("Frame", nil, p); p.top:SetAllPoints(); p.top:SetFrameLevel(p.model:GetFrameLevel() + 2)
  p.name = UI.Text(p.top, 11, C.text, "OUTLINE"); p.name:SetPoint("BOTTOM", p, "TOP", 0, 2)
  p.num = UI.Text(p.top, 10, C.text, "OUTLINE"); p.num:SetPoint("BOTTOMRIGHT", 2, -2)
  p.ok = p.top:CreateTexture(nil, "OVERLAY"); p.ok:SetTexture("Interface\\RAIDFRAME\\ReadyCheck-Ready"); p.ok:SetSize(16, 16); p.ok:SetPoint("TOPRIGHT", 4, 4)
  p.star = p.top:CreateTexture(nil, "OVERLAY"); p.star:SetTexture("Interface\\COMMON\\ReputationStar"); p.star:SetTexCoord(0, 0.5, 0, 0.5); p.star:SetSize(16, 16); p.star:SetPoint("TOPLEFT", -4, 4)
  p:SetScript("OnEnter", function(self)
    self.hover = true
    local b, d = self.b, B:CurrentDiff(self.b.inst)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(b.nombreTxt, C.accent[1], C.accent[2], C.accent[3])
    GameTooltip:AddLine(b.inst.nombreTxt .. "  ·  " .. DiffLabel(b.inst, d), 1, 1, 1)
    if not b.limpieza and B:Killed(b.inst, d, b.npc) then GameTooltip:AddLine("Muerto en tu bloqueo", 0.36, 0.86, 0.46) end
    local n, w = 0, 0
    for _, it in ipairs(B:ParseLoot(b.botin and b.botin[d])) do n = n + 1; if B:IsWished(it.id) then w = w + 1 end end
    GameTooltip:AddLine(n .. " objetos" .. (w > 0 and ("  ·  |cffffd200" .. w .. " de tus deseos|r") or ""), 0.8, 0.82, 0.86)
    GameTooltip:AddLine("Clic: ver el botín · Clic derecho: el diario", 0.55, 0.6, 0.66)
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function(self) self.hover = nil; GameTooltip:Hide() end)
  p:SetScript("OnClick", function(self, btn)
    GameTooltip:Hide()
    if btn == "RightButton" then B.Window:OpenBoss(self.b) else B:OpenMapLoot(self.b, self) end
  end)
  pins[i] = p
  return p
end

local function Entrance(i)
  local e = entrances[i]
  if e then return e end
  e = CreateFrame("Button", nil, overlay)
  e:SetSize(22, 22); e:SetFrameLevel(overlay:GetFrameLevel() + 2)
  e.t = e:CreateTexture(nil, "ARTWORK"); e.t:SetAllPoints(); e.t:SetTexture("Interface\\Icons\\INV_Misc_Key_14"); e.t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  e.edge = e:CreateTexture(nil, "OVERLAY"); e.edge:SetTexture(M .. "Ring"); e.edge:SetPoint("TOPLEFT", -3, 3); e.edge:SetPoint("BOTTOMRIGHT", 3, -3); e.edge:SetVertexColor(0.25, 0.86, 0.78)
  e:SetScript("OnEnter", function(self)
    local i2 = self.inst
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(i2.nombreTxt, 0.25, 0.86, 0.78)
    GameTooltip:AddLine((i2.tipo == "banda" and "Banda" or "Mazmorra") .. (i2.niveles and ("  ·  niveles " .. i2.niveles[1] .. "-" .. i2.niveles[2]) or ""), 1, 1, 1)
    local n = 0
    for _, b in ipairs(i2.jefes) do if not b.limpieza then n = n + 1 end end
    GameTooltip:AddLine(n .. " jefes. Clic: ver su mapa con los jefes. Clic derecho: el diario.", 0.6, 0.65, 0.7, true)
    GameTooltip:Show()
  end)
  e:SetScript("OnLeave", function() GameTooltip:Hide() end)
  e:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  e:SetScript("OnClick", function(self, btn)
    if btn ~= "RightButton" and self.inst.mapaMundo then SetMapByID(self.inst.mapaMundo) else B.Window:Open(self.inst) end
  end)
  entrances[i] = e
  return e
end

local function StylePin(p, b, d, s)
  local dead = not b.limpieza and B.db.map.killed and B:Killed(b.inst, d, b.npc)
  local wish = B.db.map.wishMark and HasWish(b, d)
  p:SetSize(s, s)
  p.swirl:SetSize(s * 1.9, s * 1.9)
  p.disc:SetSize(s * 1.02, s * 1.02)
  p.icon:SetSize(s * 0.8, s * 0.8); p.frame:SetSize(s * 1.02, s * 1.02)
  if dead then p.swirl:SetVertexColor(0.5, 0.5, 0.5, 0.5)
  elseif wish then p.swirl:SetVertexColor(1, 0.8, 0.25, 0.95)
  elseif b.limpieza then p.swirl:SetVertexColor(0.3, 0.75, 1, 0.8)
  else p.swirl:SetVertexColor(1, 0.35, 0.2, 0.9) end
  -- qué se ve: icono de logro del jefe, su cara en 3D o una bolsa de botín (y si falta uno, el siguiente)
  local mode = B.db.map.icon or "logro"
  local icon = (mode == "logro") and BossIcon(b) or nil
  if mode == "bolsa" or b.limpieza then icon = BAG end
  local face = not icon and b.npc and b.npc > 0
  p.model:SetSize(s * 0.8, s * 0.8)
  p.model.fallbackTex = BAG
  Shown(p.model, face)
  if face and p.model.npc ~= b.npc then B:SetBossModel(p.model, b.npc) end
  if p.model.fallback then p.model.fallback:SetSize(s * 0.8, s * 0.8); if not face then p.model.fallback:Hide() end end
  if not face and not icon then icon = BAG end
  p.icon:SetTexture(icon or BAG); Shown(p.icon, icon ~= nil)
  p.icon:SetDesaturated(dead); p.icon:SetAlpha(dead and 0.6 or 1); p.model:SetAlpha(dead and 0.45 or 1)
  local fc = dead and { 0.5, 0.5, 0.5 } or (wish and { 1, 0.82, 0.3 } or { 0.9, 0.75, 0.5 })
  p.frame:SetVertexColor(fc[1], fc[2], fc[3], 1)
  Shown(p.ok, dead); Shown(p.star, wish)
  p.name:SetText(B.db.map.labels and b.nombreTxt or "")
  if dead then p.name:SetTextColor(0.6, 0.6, 0.6) else p.name:SetTextColor(1, 0.86, 0.6) end
  p.num:SetText(b.limpieza and "" or b.index)
end

local function UpdateMap()
  if not overlay then return end
  for _, p in ipairs(pins) do p:Hide() end
  for _, e in ipairs(entrances) do e:Hide() end
  local area = GetCurrentMapAreaID and (GetCurrentMapAreaID() - 1)    -- el juego da el id del DBC + 1
  local inst = B.loaded and area and B.byWmap[area]
  if overlay.toggle then overlay.toggle:SetChecked(B.db.map.skulls); Shown(overlay.toggle, inst ~= nil) end
  if LP and LP:IsShown() and LP.inst ~= inst then LP:Close(true) end
  if not B.loaded then return end
  local floor = GetCurrentMapDungeonLevel and GetCurrentMapDungeonLevel() or 0
  local w, h = overlay:GetWidth(), overlay:GetHeight()
  local scale = w / 1002
  local n = 0
  if inst and B.db.map.skulls then
    local d = B:CurrentDiff(inst)
    local s = math.max(24, (B.db.map.size or 44) * math.max(0.6, scale))
    for _, b in ipairs(inst.jefes) do
      if b.limpieza then
        n = n + 1
        local p = Pin(n); p.b = b
        StylePin(p, b, d, s * 0.85)
        p:ClearAllPoints(); p:SetPoint("RIGHT", overlay, "RIGHT", -s * 1.1, 0)
        p:Show()
      else
        for _, pos in ipairs(b.pos or {}) do
          if pos[1] == floor or (floor == 0 and pos[1] == 1) then
            n = n + 1
            local p = Pin(n); p.b = b
            StylePin(p, b, d, s)
            p:ClearAllPoints(); p:SetPoint("CENTER", overlay, "TOPLEFT", pos[2] * w, -pos[3] * h)
            p:Show()
          end
        end
      end
    end
  end
  -- entradas de instancias en el mapa de zona
  local k = 0
  for _, i in ipairs(B.inst) do
    local e = i.entrada
    if e and e[1] == area then
      k = k + 1
      local pin = Entrance(k)
      pin.inst = i
      pin:ClearAllPoints(); pin:SetPoint("CENTER", overlay, "TOPLEFT", e[2] * w, -e[3] * h); pin:Show()
    end
  end
end
B.UpdateMap = UpdateMap

local function SetupMap()
  if overlay then return end
  if B.db.map.size and B.db.map.size < 34 then B.db.map.size = 44 end   -- antes eran calaveras pequeñas
  overlay = CreateFrame("Frame", "PathwatchBL_Mapa", WorldMapButton)
  overlay:SetAllPoints(WorldMapButton)
  overlay:SetFrameLevel(WorldMapButton:GetFrameLevel() + 6)
  -- el remolino gira
  local ang = 0
  overlay:SetScript("OnUpdate", function(_, el)
    if not B.db.map.portal then return end
    ang = ang - el * 0.9
    for _, p in ipairs(pins) do if p:IsShown() then Rotate(p.swirl, p.hover and ang * 2 or ang) end end
  end)
  -- abajo a la izquierda: mostrar jefes y botín de todas las instancias
  local tg = CreateFrame("CheckButton", nil, overlay, "OptionsBaseCheckButtonTemplate")
  tg:SetSize(22, 22); tg:SetPoint("BOTTOMLEFT", 6, 6); tg:SetFrameLevel(overlay:GetFrameLevel() + 20)
  tg.t = UI.Text(tg, 11, C.text, "OUTLINE"); tg.t:SetPoint("LEFT", tg, "RIGHT", 2, 1); tg.t:SetText("Mostrar jefes")
  tg:SetScript("OnClick", function(self) B.db.map.skulls = self:GetChecked() and true or false; UpdateMap() end)
  overlay.toggle = tg
  local btn = UI.Button(overlay, "Botín", 64, 20, "primary")
  btn:SetFrameLevel(overlay:GetFrameLevel() + 20)
  btn:SetPoint("BOTTOMLEFT", 6, 30)
  btn.tip = { "Pathwatch Boss Loot", "Ir al mapa de una instancia con sus jefes. Clic derecho: el diario." }
  btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  btn:SetScript("OnClick", function(self, mb)
    if mb == "RightButton" then B.Window:Open() return end
    if not B:Load() then return end
    local items = {}
    local here = B:InstanceHere()
    if here and here.mapaMundo then items[#items + 1] = { text = "Donde estoy: " .. here.nombreTxt, func = function() SetMapByID(here.mapaMundo) end } end
    for _, exp in ipairs({ { 2, "Wrath of the Lich King" } }) do
      items[#items + 1] = { text = exp[2], title = true }
      for _, i in ipairs(B.inst) do
        if i.exp == exp[1] and i.mapaMundo then
          items[#items + 1] = { text = i.nombreTxt, func = function() SetMapByID(i.mapaMundo) end }
        end
      end
    end
    items[#items + 1] = { text = "Clásico y TBC: en el diario (clic derecho)", title = true }
    UI.Menu():Open(nil, items)
  end)
  hooksecurefunc("WorldMapFrame_Update", UpdateMap)
  WorldMapFrame:HookScript("OnShow", function() if not B.loaded and not InCombatLockdown() then B:Load() end; UpdateMap() end)
  WorldMapFrame:HookScript("OnHide", function() if LP then LP:Close(true) end end)
  overlay:SetScript("OnSizeChanged", function() UpdateMap(); if LP and LP:IsShown() then LP:Layout() end end)
end
B:Listen("LOGIN", SetupMap)
B:Listen("DATA", function() if WorldMapFrame:IsShown() then UpdateMap() end end)
B:Listen("MAP", function() if WorldMapFrame:IsShown() then UpdateMap() end end)
B:Listen("KILL", function() if WorldMapFrame:IsShown() then UpdateMap() end end)
B:Listen("WISH", function() if WorldMapFrame:IsShown() then UpdateMap() end end)

-------------------------------------------------------------------------------
-- Texto de los objetos
-------------------------------------------------------------------------------
local function OnItem(tt)
  if not B.db or not B.db.tooltip or not B.loaded then return end
  local _, link = tt:GetItem()
  local id = link and tonumber(link:match("item:(%d+)"))
  local src = id and B.byItem[id]
  if not src then return end
  tt:AddLine(" ")
  local n = 0
  for _, s in ipairs(src) do
    n = n + 1
    if n > (B.db.tooltipMax or 4) then tt:AddLine(("  y %d sitios más"):format(#src - n + 1), 0.55, 0.6, 0.66); break end
    local dn = ""
    for _, x in ipairs(B:DiffNames(s.boss.inst)) do if x[1] == s.diff then dn = x[2] end end
    tt:AddDoubleLine((n == 1 and "Cae de: " or "         ") .. s.boss.nombreTxt, ("%s (%s)  %s"):format(s.boss.inst.nombreTxt, dn, s.chance >= 100 and "100%" or ("%.1f%%"):format(s.chance)),
      0.25, 0.86, 0.78, 0.8, 0.82, 0.86)
  end
  if B:IsWished(id) then tt:AddLine("★ En tu lista de deseos", 1, 0.82, 0.2) end
  local seen = B:Seen(id)
  if B.db.tooltipSeen and seen > 0 then tt:AddLine(("Lo has visto caer %d %s"):format(seen, seen == 1 and "vez" or "veces"), 0.6, 0.65, 0.7) end
  tt:Show()
end
GameTooltip:HookScript("OnTooltipSetItem", OnItem)
ItemRefTooltip:HookScript("OnTooltipSetItem", OnItem)

-------------------------------------------------------------------------------
-- Avisos de la lista de deseos
-------------------------------------------------------------------------------
local toast
local function Toast(title, text, icon, big)
  if not toast then
    toast = CreateFrame("Frame", "PathwatchBL_Aviso", UIParent)
    toast:SetSize(380, 70); toast:SetPoint("TOP", 0, -140); toast:SetFrameStrata("DIALOG"); toast:Hide()
    toast.bg = UI.Tex(toast, "BACKGROUND", C.bg, 0.95); toast.bg:SetAllPoints(); toast.edge = UI.Border(toast, C.accentDim)
    toast.stripe = UI.Tex(toast, "BORDER", C.accent, 1); toast.stripe:SetPoint("TOPLEFT"); toast.stripe:SetPoint("BOTTOMLEFT"); toast.stripe:SetWidth(3)
    toast.icon = toast:CreateTexture(nil, "ARTWORK"); toast.icon:SetSize(40, 40); toast.icon:SetPoint("LEFT", 14, 0); toast.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    toast.t = UI.Text(toast, 13, C.accent); toast.t:SetPoint("TOPLEFT", toast.icon, "TOPRIGHT", 10, 0); toast.t:SetPoint("RIGHT", -12, 0)
    toast.s = UI.Text(toast, 11, C.text); toast.s:SetPoint("TOPLEFT", toast.t, "BOTTOMLEFT", 0, -4); toast.s:SetPoint("RIGHT", -12, 0)
    toast:EnableMouse(true); toast:SetScript("OnMouseUp", function(self) self:Hide() end)
    toast:SetScript("OnUpdate", function(self, el) self.left = self.left - el; if self.left < 0.5 then self:SetAlpha(math.max(0, self.left / 0.5)) end; if self.left <= 0 then self:Hide() end end)
  end
  toast.t:SetText(title); toast.s:SetText(text)
  toast.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_Gift_05")
  toast:SetHeight(math.max(70, toast.s:GetStringHeight() + 40))
  toast.left = big and 10 or 7; toast:SetAlpha(1); toast:Show()
  if B.db.alerts.sound then PlaySoundFile(big and "Sound\\Interface\\LevelUp.wav" or "Sound\\Interface\\iQuestComplete.wav") end
end
B.Toast = Toast

local function WishesIn(filterFn)
  local out = {}
  for id in pairs(B.db.deseos) do
    for _, s in ipairs(B.byItem[id] or {}) do
      if filterFn(s) then local _, l = GetItemInfo(id); out[#out + 1] = l or ("objeto " .. id); break end
    end
  end
  return out
end

local lastInst
local function CheckInstance()
  if not B.db.alerts.enterInstance or not B.loaded then return end
  local i = B:InstanceHere()
  if not i or i == lastInst then lastInst = i return end
  lastInst = i
  local d = B:CurrentDiff(i)
  local list = WishesIn(function(s) return s.boss.inst == i and s.diff == d end)
  if #list > 0 then Toast(("Aquí caen %d de tus deseos"):format(#list), table.concat(list, ", "), "Interface\\Icons\\INV_Misc_Gift_05") end
end
B:On("PLAYER_ENTERING_WORLD", function() B:After(4, function() if not B.loaded then B:Load() end; CheckInstance() end) end)
B:On("ZONE_CHANGED_NEW_AREA", function() B:After(2, CheckInstance) end)

local lastTarget
B:On("PLAYER_TARGET_CHANGED", function()
  if not B.db.alerts.target or not B.loaded then return end
  local g = UnitGUID("target")
  if not g or g == lastTarget then return end
  local k = tonumber(g:sub(5, 5), 16)
  if not k or k % 8 ~= 3 then return end
  local b = B.byNpc[tonumber(g:sub(9, 12), 16)]
  if not b then return end
  lastTarget = g
  local d = B:CurrentDiff(b.inst)
  local list = WishesIn(function(s) return s.boss == b and s.diff == d end)
  if #list > 0 then Toast(b.nombreTxt .. " puede soltar tus deseos", table.concat(list, ", "), "Interface\\Icons\\Achievement_Boss_LichKing") end
end)

local dropSeen = {}
B:Listen("WISH_DROP", function(id, who, link, inLootWindow)
  if not B.db.alerts.drop then return end
  local key = id .. ":" .. math.floor(GetTime() / 30)
  if dropSeen[key] then return end
  dropSeen[key] = true
  local _, _, _, _, _, _, _, _, _, tex = GetItemInfo(id)
  Toast("¡Ha caído uno de tus deseos!", (link or id) .. (who and (" · se lo lleva " .. who) or " · en la ventana de botín: ¡tira!"), tex, true)
  B:Print("|cffffd200¡tu deseo ha caído!|r " .. (link or id) .. (who and (" → " .. who) or ""))
end)

-------------------------------------------------------------------------------
-- Botón del minimapa
-------------------------------------------------------------------------------
local mm
function B.Minimap()
  if not mm then
    mm = CreateFrame("Button", "PathwatchBL_Minimapa", Minimap)
    mm:SetSize(32, 32); mm:SetFrameStrata("MEDIUM"); mm:SetFrameLevel(8)
    mm:RegisterForClicks("LeftButtonUp", "RightButtonUp"); mm:RegisterForDrag("LeftButton")
    mm.bg = mm:CreateTexture(nil, "BACKGROUND"); mm.bg:SetTexture(M .. "Circle"); mm.bg:SetSize(26, 26); mm.bg:SetPoint("CENTER"); mm.bg:SetVertexColor(0.04, 0.05, 0.07)
    mm.icon = mm:CreateTexture(nil, "ARTWORK"); mm.icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10_Blue"); mm.icon:SetSize(20, 20); mm.icon:SetPoint("CENTER"); mm.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    mm.ring = mm:CreateTexture(nil, "OVERLAY"); mm.ring:SetTexture(M .. "Ring"); mm.ring:SetSize(30, 30); mm.ring:SetPoint("CENTER"); mm.ring:SetVertexColor(C.accent[1], C.accent[2], C.accent[3])
    mm:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local function pos()
      local a = math.rad(B.db.minimap.angle or 140); local r = Minimap:GetWidth() / 2 + 8
      mm:ClearAllPoints(); mm:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
    end
    mm.pos = pos
    mm:SetScript("OnClick", function(_, btn)
      if btn == "RightButton" then
        UI.Menu():Open(nil, {
          { text = "Pathwatch Boss Loot", title = true },
          { text = "Diario", func = function() B.Window:Open(); B.Window:Show("diario") end },
          { text = "Instancia actual", func = function() local i = B:Load() and B:InstanceHere(); if i then B.Window:Open(i) else B:Print("no estás en una instancia.") end end },
          { text = "Mis deseos", func = function() B.Window:Open(); B.Window:Show("deseos") end },
          { text = "Buscador", func = function() B.Window:Open(); B.Window:Show("buscador") end },
          { text = "Ajustes", func = function() B.Window:Open(); B.Window:Show("ajustes") end },
        })
      else B.Window:Toggle() end
    end)
    mm:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", function()
      local x, y = GetCursorPosition(); local s = Minimap:GetEffectiveScale(); local cx, cy = Minimap:GetCenter()
      B.db.minimap.angle = math.deg(math.atan2(y / s - cy, x / s - cx)); pos()
    end) end)
    mm:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    mm:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine("Pathwatch Boss Loot", C.accent[1], C.accent[2], C.accent[3])
      GameTooltip:AddLine("Clic: diario de botín", 1, 1, 1); GameTooltip:AddLine("Clic derecho: accesos", 1, 1, 1); GameTooltip:Show()
    end)
    mm:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  mm.pos()
  Shown(mm, not B.db.minimap.hide)
end
B:Listen("LOGIN", function() B.Minimap() end)

B:Slash({ "deseos" }, "abre tu lista de deseos", function() B.Window:Open(); B.Window:Show("deseos") end)
B:Slash({ "buscar" }, "<texto>  busca un objeto en todos los jefes", function(r) B.Window:Open(); B.Window:Show("buscador"); if B.Window.SetSearch then B.Window:SetSearch(r) end end)
B:Slash({ "aqui", "aquí" }, "abre la instancia en la que estás", function() local i = B:Load() and B:InstanceHere(); if i then B.Window:Open(i) else B:Print("no estás en una instancia.") end end)
