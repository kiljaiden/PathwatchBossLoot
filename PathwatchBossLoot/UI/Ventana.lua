--[[ Pathwatch Boss Loot - UI/Ventana.lua
     El diario de botín: Diario (instancias · jefes con su modelo 3D · botín con filtros, habilidades y misiones),
     Deseos, Buscador y Ajustes. Estilo Pathwatch (pizarra oscura y turquesa). ]]
local _, ns = ...
local B = ns.B
local UI = B.UI
local C = UI.C
local F = B.Filters
local M = B.MEDIA

local Win = {}

-- (1.1.2) letra de todas las ventanas y escala del diario (UI/Letra.lua, botón «Aa»): PathwatchBossLootDB.letra
local LT = ns.Letra
LT.hayBarras = true
LT:Init(function()
  if not B.db then return nil end
  B.db.letra = B.db.letra or {}
  return B.db.letra
end)
LT:Add("PathwatchBossLootFrame", { escala = true })
for _, n in ipairs({ "PathwatchBLMenu", "PathwatchBLDialog", "PathwatchBL_BotinMapa", "PathwatchBL_Aviso" }) do LT:Add(n) end
B.Window = Win
local f
local HEAD = 70

local EXPS = { { -1, "Todas las expansiones" }, { 2, "Wrath of the Lich King" }, { 1, "The Burning Crusade" }, { 0, "Clásico" } }
local KINDS = { { "", "Bandas y mazmorras" }, { "banda", "Bandas" }, { "mazmorra", "Mazmorras" } }
local QCOL = function(q) local r, g, b = GetItemQualityColor(q or 1); return r, g, b end

-------------------------------------------------------------------------------
-- Modelo 3D del jefe. En 3.3.5 SetCreature a veces pinta el modelo en blanco (sin texturas) o mal encuadrado si la
-- criatura aún no estaba cargada: se vuelve a poner unos fotogramas después. Si no hay modelo (naves, PNJ sin
-- cuerpo...), se ve el emblema de Pathwatch en su lugar.
-------------------------------------------------------------------------------
local function ModelReset(m)
  m:SetModelScale(1); m:SetPosition(0, 0, 0); m.z = 0; m:SetFacing(m.facing or 0.4)
  if m.portrait then pcall(m.SetCamera, m, 0) end   -- retrato (cara) para los jefes del mapa
end
function B:SetBossModel(m, npc)
  m.npc = npc
  if not m.fallback then
    local p = m:GetParent()
    m.fallback = p:CreateTexture(nil, "ARTWORK"); m.fallback:SetTexture(m.fallbackTex or (M .. "Logo"))
    if m.fallbackTex then m.fallback:SetTexCoord(0.08, 0.92, 0.08, 0.92); m.fallbackAlpha = 1 end
    m.fallback:SetPoint("CENTER", m); m.fallback:SetAlpha(m.fallbackAlpha or 0.35)
    m.loader = CreateFrame("Frame", nil, m)
    m.loader:SetScript("OnUpdate", function(self)
      self.n = self.n + 1
      if self.n == 2 or self.n == 8 or self.n == 20 then m:ClearModel(); pcall(m.SetCreature, m, m.npc); ModelReset(m) end
      if self.n >= 30 then
        local path = m.GetModel and m:GetModel()
        local ok = type(path) == "string" and path ~= ""
        UI.Shown(m.fallback, not ok); m:SetAlpha(ok and 1 or 0)
        self:Hide()
      end
    end)
  end
  local s = math.min(m:GetWidth(), m:GetHeight()) * 0.8
  m.fallback:SetSize(s, s)
  m.fallback:Hide(); m:SetAlpha(1)
  m:ClearModel()
  if npc and npc > 0 then
    pcall(m.SetCreature, m, npc); ModelReset(m)
    m.loader.n = 0; m.loader:Show()
  else
    m.loader:Hide(); m:SetAlpha(0); m.fallback:Show()
  end
end

local state = { view = "diario", exp = -1, kind = "", inst = nil, boss = 1, diff = nil, tab = "botin" }
Win.state = state

-------------------------------------------------------------------------------
-- Filas de objeto (compartidas por el diario, el buscador y los deseos)
-------------------------------------------------------------------------------
local function ItemRow(r)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(28, 28); r.icon:SetPoint("LEFT", 6, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.n = UI.Text(r, 12, C.text); r.n:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, -1); r.n:SetPoint("RIGHT", -120, 0)
  r.s = UI.Text(r, 10, C.dim); r.s:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 1); r.s:SetPoint("RIGHT", -120, 0)
  r.ch = UI.Text(r, 12, C.accent); r.ch:SetPoint("RIGHT", -40, 4); r.ch:SetJustifyH("RIGHT")
  r.seen = UI.Text(r, 9, C.faint); r.seen:SetPoint("RIGHT", -40, -8); r.seen:SetJustifyH("RIGHT")
  r.star = CreateFrame("Button", nil, r); r.star:SetSize(22, 22); r.star:SetPoint("RIGHT", -10, 0)
  r.star.t = r.star:CreateTexture(nil, "ARTWORK"); r.star.t:SetAllPoints(); r.star.t:SetTexture("Interface\\COMMON\\ReputationStar"); r.star.t:SetTexCoord(0, 0.5, 0, 0.5)
  r.star:SetScript("OnClick", function() if r.id then B:ToggleWish(r.id) end end)
  r.star:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine("Lista de deseos"); GameTooltip:AddLine("Te avisa al entrar, al poner al jefe de objetivo y cuando cae.", 1, 1, 1, true); GameTooltip:Show() end)
  r.star:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r.bis = UI.Chip(r, "BiS", C.good); r.bis:SetPoint("RIGHT", r.ch, "LEFT", -8, 0); r.bis:Hide()
  r.onEnter = function(self)
    if not self.id then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink("item:" .. self.id); GameTooltip:Show()
    if IsShiftKeyDown() then GameTooltip_ShowCompareItem() end
  end
  r:SetScript("OnClick", function(self, btn)
    if not self.id then return end
    local _, link = GetItemInfo(self.id)
    if IsModifiedClick("DRESSUP") and link then DressUpItemLink(link) return end
    if IsModifiedClick("CHATLINK") and link then ChatEdit_InsertLink(link) return end
    if btn == "RightButton" then
      local src = self.src
      UI.Menu():Open(nil, {
        { text = link or ("Objeto " .. self.id), title = true },
        { text = B:IsWished(self.id) and "Quitar de mis deseos" or "Añadir a mis deseos", func = function() B:ToggleWish(self.id) end },
        { text = "Anunciar en el grupo", func = function()
          local where = src and (src.boss.nombreTxt .. " (" .. src.boss.inst.nombreTxt .. ")") or ""
          local ch = GetNumRaidMembers() > 0 and "RAID" or (GetNumPartyMembers() > 0 and "PARTY") or "SAY"
          SendChatMessage((link or self.id) .. (where ~= "" and (" — cae de " .. where) or ""), ch)
        end },
        { text = "Enlace de Wowhead", func = function() UI.CopyBox("Wowhead", "https://www.wowhead.com/wotlk/es/item=" .. self.id) end },
        { text = "Probar puesto (vestidor)", func = function() if link then DressUpItemLink(link) end end },
      })
    end
  end)
end

local function FillItemRow(r, e)
  local id = e.id
  r.id, r.src = id, e.src
  local name, link, q, ilvl, req, class, sub, equip, tex = B:Item(id)
  r.icon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
  if name then
    r.n:SetText(name); r.n:SetTextColor(QCOL(q))
    local slot = equip and equip ~= "" and _G[equip] or (class or "")
    r.s:SetText(((slot or "") .. ((sub and sub ~= "" and sub ~= slot) and ("  ·  " .. sub) or "") .. (ilvl and ilvl > 1 and ("  ·  nivel " .. ilvl) or "")) .. (e.extra and ("  ·  " .. e.extra) or ""))
  else
    r.n:SetText("Cargando objeto " .. id .. "..."); r.n:SetTextColor(C.dim[1], C.dim[2], C.dim[3]); r.s:SetText(e.extra or "")
  end
  r.ch:SetText(e.chance and (e.chance >= 100 and "100%" or ("%.1f%%"):format(e.chance)) or "")
  local seen = B:Seen(id)
  r.seen:SetText(seen > 0 and ("visto " .. seen .. (seen == 1 and " vez" or " veces")) or "")
  local w = B:IsWished(id)
  r.star.t:SetDesaturated(not w); r.star:SetAlpha(w and 1 or 0.45)
  local bis = _G.PathwatchRaidTools and _G.PathwatchRaidTools.BiS and _G.PathwatchRaidTools.BiS.Mine and _G.PathwatchRaidTools.BiS:Mine(id)
  UI.Shown(r.bis, bis and true or false)
end

-------------------------------------------------------------------------------
-- Diario
-------------------------------------------------------------------------------
local function InstList()
  local q = (f.diario.search:GetText() or ""):lower()
  local rows = {}
  for _, i in ipairs(B.inst) do
    if (state.exp == -1 or i.exp == state.exp) and (state.kind == "" or i.tipo == state.kind) then
      local ok = q == "" or i.nombreTxt:lower():find(q, 1, true)
      if not ok then for _, b in ipairs(i.jefes) do if b.nombreTxt:lower():find(q, 1, true) then ok = true end end end
      if ok then rows[#rows + 1] = i end
    end
  end
  return rows
end

local function BuildDiario(v)
  -- instancias
  local left = UI.Card(v); left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(280)
  v.search = UI.Edit(left, 252, 24, "Buscar instancia o jefe..."); v.search:SetPoint("TOPLEFT", 14, -12)
  v.search.onChange = function() Win:FillDiario() end
  v.exp = UI.Choice(left, 252, EXPS, function() return state.exp end, function(x) state.exp = x; Win:FillDiario() end); v.exp:SetPoint("TOPLEFT", 14, -42)
  v.kind = UI.Choice(left, 252, KINDS, function() return state.kind end, function(x) state.kind = x; Win:FillDiario() end); v.kind:SetPoint("TOPLEFT", 14, -70)
  v.inst = UI.List(left, 40, function(r)
    r.t = UI.Text(r, 12, C.text); r.t:SetPoint("TOPLEFT", 10, -6); r.t:SetPoint("RIGHT", -10, 0)
    r.s = UI.Text(r, 10, C.dim); r.s:SetPoint("BOTTOMLEFT", 10, 6); r.s:SetPoint("RIGHT", -60, 0)
    r.k = UI.Text(r, 10, C.good); r.k:SetPoint("BOTTOMRIGHT", -10, 6); r.k:SetJustifyH("RIGHT")
    r:SetScript("OnClick", function(self) state.inst = self.data; state.boss = 1; state.diff = nil; Win:FillDiario() end)
  end, function(r, i)
    r.t:SetText(i.nombreTxt)
    local lv = i.niveles and (i.niveles[1] .. "-" .. i.niveles[2]) or ""
    r.s:SetText((i.tipo == "banda" and "Banda" or "Mazmorra") .. "  ·  " .. lv)
    local d = B:CurrentDiff(i)
    local dead, total = 0, 0
    for _, b in ipairs(i.jefes) do if not b.limpieza then total = total + 1; if B:Killed(i, d, b.npc) then dead = dead + 1 end end end
    r.k:SetText(dead > 0 and (dead .. "/" .. total) or "")
    r:SetSelected(i == state.inst)
  end)
  v.inst:SetPoint("TOPLEFT", 14, -104); v.inst:SetPoint("BOTTOMRIGHT", -18, 12)

  -- jefes
  local mid = UI.Card(v); mid:SetPoint("TOPLEFT", left, "TOPRIGHT", 12, 0); mid:SetPoint("BOTTOMLEFT", left, "BOTTOMRIGHT", 12, 0); mid:SetWidth(270)
  v.iname = UI.Text(mid, 15, C.text); v.iname:SetPoint("TOPLEFT", 14, -12); v.iname:SetPoint("RIGHT", -12, 0)
  v.iinfo = UI.Text(mid, 10, C.dim); v.iinfo:SetPoint("TOPLEFT", v.iname, "BOTTOMLEFT", 0, -4); v.iinfo:SetPoint("RIGHT", -12, 0)
  v.diffs = {}
  v.map = UI.Button(mid, "Ver en el mapa", 120, 22, "ghost", function()
    local i = state.inst
    if i and i.mapaMundo and not InCombatLockdown() then ShowUIPanel(WorldMapFrame); SetMapByID(i.mapaMundo) end
  end)
  v.map:SetPoint("TOPLEFT", 14, -78)
  v.bosses = UI.List(mid, 34, function(r)
    r.num = UI.Text(r, 11, C.faint); r.num:SetPoint("LEFT", 8, 0); r.num:SetWidth(18)
    r.t = UI.Text(r, 12, C.text); r.t:SetPoint("LEFT", 28, 0); r.t:SetPoint("RIGHT", -44, 0)
    r.ok = r:CreateTexture(nil, "OVERLAY"); r.ok:SetSize(14, 14); r.ok:SetPoint("RIGHT", -24, 0); r.ok:SetTexture("Interface\\RAIDFRAME\\ReadyCheck-Ready")
    r.w = r:CreateTexture(nil, "OVERLAY"); r.w:SetSize(14, 14); r.w:SetPoint("RIGHT", -6, 0); r.w:SetTexture("Interface\\COMMON\\ReputationStar"); r.w:SetTexCoord(0, 0.5, 0, 0.5)
    r:SetScript("OnClick", function(self) state.boss = self.index; Win:FillDiario() end)
  end, function(r, b, idx)
    r.num:SetText(b.limpieza and "" or idx)
    r.t:SetText(b.nombreTxt); r.t:SetTextColor(b.limpieza and C.dim[1] or C.text[1], b.limpieza and C.dim[2] or C.text[2], b.limpieza and C.dim[3] or C.text[3])
    local d = state.diff or B:CurrentDiff(b.inst)
    UI.Shown(r.ok, not b.limpieza and B:Killed(b.inst, d, b.npc))
    local wish = false
    for _, it in ipairs(B:ParseLoot(b.botin and b.botin[d])) do if B:IsWished(it.id) then wish = true end end
    UI.Shown(r.w, wish)
    r:SetSelected(idx == state.boss)
  end)
  v.bosses:SetPoint("TOPLEFT", 14, -108); v.bosses:SetPoint("BOTTOMRIGHT", -18, 12)

  -- jefe: modelo, pestañas y contenido
  local right = UI.Card(v); right:SetPoint("TOPLEFT", mid, "TOPRIGHT", 12, 0); right:SetPoint("BOTTOMRIGHT")
  v.right = right
  local model = CreateFrame("PlayerModel", nil, right)
  model:SetPoint("TOPLEFT", 12, -12); model:SetSize(170, 170)
  model.bg = UI.Tex(right, "BACKGROUND", C.input, 1); model.bg:SetPoint("TOPLEFT", model); model.bg:SetPoint("BOTTOMRIGHT", model)
  model:EnableMouse(true); model:EnableMouseWheel(true)
  model:SetScript("OnMouseDown", function(self) self.rot = GetCursorPosition() end)
  model:SetScript("OnMouseUp", function(self)
    self.rot = nil
    -- los modelos no tienen doble clic en 3.3.5: se mira el tiempo entre dos clics
    local t = GetTime()
    if self.lastUp and t - self.lastUp < 0.35 then self.lastUp = nil; B:SetBossModel(self, self.npc) else self.lastUp = t end
  end)
  model:SetScript("OnUpdate", function(self) if self.rot then local x = GetCursorPosition(); self:SetFacing((self:GetFacing() or 0) + (x - self.rot) / 60); self.rot = x end end)
  model:SetScript("OnMouseWheel", function(self, d) self.z = math.max(-12, math.min(2, (self.z or 0) + d * 0.4)); self:SetPosition(self.z, 0, 0) end)
  model:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine("Modelo del jefe", 1, 1, 1)
    GameTooltip:AddLine("Arrastra para girarlo · rueda para acercar o alejar · doble clic para volver a centrarlo.", 0.6, 0.65, 0.7, true)
    GameTooltip:Show()
  end)
  model:SetScript("OnLeave", function() GameTooltip:Hide() end)
  v.model = model
  v.bname = UI.Text(right, 17, C.text); v.bname:SetPoint("TOPLEFT", model, "TOPRIGHT", 14, -4); v.bname:SetPoint("RIGHT", -14, 0)
  v.binfo = UI.Text(right, 10, C.dim); v.binfo:SetPoint("TOPLEFT", v.bname, "BOTTOMLEFT", 0, -4); v.binfo:SetPoint("RIGHT", -14, 0)
  v.tabs = {}
  local prev
  for _, t in ipairs({ { "botin", "Botín" }, { "habilidades", "Habilidades" }, { "misiones", "Misiones" } }) do
    local b = UI.Button(right, t[2], 90, 24, "ghost", function() state.tab = t[1]; Win:FillDiario() end)
    UI.Fit(b, 24, 80)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", model, "TOPRIGHT", 14, -52) end
    v.tabs[t[1]] = b; prev = b
  end
  -- filtros
  local fl = CreateFrame("Frame", nil, right); fl:SetPoint("TOPLEFT", model, "TOPRIGHT", 14, -84); fl:SetPoint("RIGHT", -14, 0); fl:SetHeight(84)
  v.filters = fl
  local db = B.db.loot
  local function chg() Win:FillDiario() end
  local function cell(b, row, col)
    b:ClearAllPoints()
    if col == 1 then b:SetPoint("TOPLEFT", 0, -row * 28); b:SetPoint("RIGHT", fl, "CENTER", -3, 0)
    else b:SetPoint("TOPLEFT", fl, "TOP", 3, -row * 28); b:SetPoint("RIGHT") end
  end
  fl.slot = UI.Choice(fl, 120, F.SLOTS, function() return db.slot end, function(x) db.slot = x; chg() end); cell(fl.slot, 0, 1)
  fl.armor = UI.Choice(fl, 120, F.ARMOR, function() return db.armor end, function(x) db.armor = x; chg() end); cell(fl.armor, 0, 2)
  fl.stat = UI.Choice(fl, 120, F.STATS, function() return db.stat end, function(x) db.stat = x; chg() end); cell(fl.stat, 1, 1)
  fl.q = UI.Choice(fl, 120, F.QUALITY, function() return db.minQuality end, function(x) db.minQuality = x; chg() end); cell(fl.q, 1, 2)
  fl.use = UI.Switch(fl, db.onlyUsable, function(on) db.onlyUsable = on; chg() end); fl.use:SetPoint("TOPLEFT", 0, -60)
  fl.useT = UI.Text(fl, 10, C.dim); fl.useT:SetPoint("LEFT", fl.use, "RIGHT", 6, 0); fl.useT:SetText("Solo lo que puedo usar (armadura y armas de mi clase)")
  v.items = UI.List(right, 40, ItemRow, FillItemRow)
  v.items:SetPoint("TOPLEFT", 12, -196); v.items:SetPoint("BOTTOMRIGHT", -18, 12)
  v.text = UI.Scroll(right)
  v.text:SetPoint("TOPLEFT", 12, -196); v.text:SetPoint("BOTTOMRIGHT", -18, 12)
  v.textFS = UI.Text(v.text.child, 11, C.text); v.textFS:SetPoint("TOPLEFT"); v.textFS:SetPoint("RIGHT"); v.textFS:SetJustifyV("TOP")
end

function Win:FillDiario()
  local v = f.diario
  if not B.loaded then return end
  local list = InstList()
  if not state.inst or not B.byId[state.inst.id] then
    state.inst = B:InstanceHere() or list[1]
  end
  v.inst:SetData(list)
  local i = state.inst
  if not i then return end
  v.iname:SetText(i.nombreTxt)
  v.iinfo:SetText((i.tipo == "banda" and "Banda" or "Mazmorra") .. (i.niveles and ("  ·  niveles " .. i.niveles[1] .. "-" .. i.niveles[2]) or ""))
  -- dificultades
  state.diff = state.diff or B.db.diffMemory[i.id] or B:CurrentDiff(i)
  for _, b in ipairs(v.diffs) do b:Hide() end
  local prev
  for k, d in ipairs(B:DiffNames(i)) do
    local b = v.diffs[k] or UI.Button(v.iname:GetParent(), "", 60, 22, "ghost")
    v.diffs[k] = b
    b.text:SetText(d[2]); UI.Fit(b, 16, 50)
    b:SetActive(d[1] == state.diff)
    b:SetScript("OnClick", function() state.diff = d[1]; B.db.diffMemory[i.id] = d[1]; Win:FillDiario() end)
    b:ClearAllPoints(); if prev then b:SetPoint("LEFT", prev, "RIGHT", 3, 0) else b:SetPoint("TOPLEFT", 14, -50) end
    b:Show(); prev = b
  end
  UI.Enabled(v.map, i.mapaMundo ~= nil)
  v.bosses:SetData(i.jefes)
  if state.boss > #i.jefes then state.boss = 1 end
  local b = i.jefes[state.boss]
  if not b then return end
  v.bname:SetText(b.nombreTxt)
  local d = state.diff
  local dn = ""
  for _, x in ipairs(B:DiffNames(i)) do if x[1] == d then dn = x[2] end end
  v.binfo:SetText(i.nombreTxt .. "  ·  " .. dn .. (B:Killed(i, d, b.npc) and "  ·  |cff5cdb75muerto en este bloqueo|r" or ""))
  if v.model.npc ~= b.npc or not v.model.loaded then v.model.loaded = true; B:SetBossModel(v.model, b.npc) end
  for k, t in pairs(v.tabs) do t:SetActive(k == state.tab) end
  UI.Shown(v.filters, state.tab == "botin"); UI.Shown(v.items, state.tab == "botin"); UI.Shown(v.text, state.tab ~= "botin")
  if state.tab == "botin" then
    v.filters.slot:Refresh(); v.filters.armor:Refresh(); v.filters.stat:Refresh(); v.filters.q:Refresh(); v.filters.use:SetChecked(B.db.loot.onlyUsable)
    local rows = {}
    local flt = { minQuality = B.db.loot.minQuality, onlyUsable = B.db.loot.onlyUsable, slot = B.db.loot.slot, stat = B.db.loot.stat, armor = B.db.loot.armor, search = "" }
    for _, it in ipairs(B:ParseLoot(b.botin and b.botin[d])) do
      if F:Pass(it.id, flt) then rows[#rows + 1] = { id = it.id, chance = it.chance, src = { boss = b, diff = d } } end
    end
    table.sort(rows, function(x, y) local wx, wy = B:IsWished(x.id), B:IsWished(y.id); if wx ~= wy then return wx end; return x.chance > y.chance end)
    v.items:SetData(rows)
    v.items:SetEmpty("Nada con estos filtros en esta dificultad.")
  elseif state.tab == "habilidades" then
    local list = B.raw.habilidades[b.npc] or ""
    local lines = {}
    for id in list:gmatch("%d+") do
      local name, _, icon = GetSpellInfo(tonumber(id))
      if name then lines[#lines + 1] = ("|T%s:18:18:0:0|t  |cffffffff%s|r  |cff8c99a8(%s)|r"):format(icon or "", name, id) end
    end
    v.textFS:SetText(#lines > 0 and table.concat(lines, "\n\n") or "|cff8c99a8Sin habilidades conocidas para este jefe.|r")
    v.text:SetContentHeight(v.textFS:GetStringHeight() + 10)
  else
    local qs = B.raw.misiones[i.id] or B.raw.misiones[i.mapa] or {}
    local lines = {}
    for _, qq in ipairs(qs) do
      local fac = qq.f == "A" and "|cff3f8cffAlianza|r" or (qq.f == "H" and "|cffff4040Horda|r" or "Ambas")
      lines[#lines + 1] = ("|cffffd100%s|r  |cff8c99a8(nivel %s, desde %s · %s)|r\n%s"):format(B:Name(qq.name), qq.lvl or "?", qq.min or "?", fac, B:Name(qq.obj) or "")
    end
    v.textFS:SetText(#lines > 0 and table.concat(lines, "\n\n") or "|cff8c99a8No hay misiones para esta instancia.|r")
    v.text:SetContentHeight(v.textFS:GetStringHeight() + 10)
  end
end

-------------------------------------------------------------------------------
-- Deseos
-------------------------------------------------------------------------------
local function BuildDeseos(v)
  local c = UI.Card(v, "Mi lista de deseos", "Interface\\COMMON\\ReputationStar"); c:SetAllPoints()
  local bs = UI.ButtonRow(c, {
    { "Anunciar mis deseos de esta instancia", "primary", function()
      local here = B:InstanceHere()
      if not here then B:Print("no estás en una instancia.") return end
      local t = {}
      for id in pairs(B.db.deseos) do for _, s in ipairs(B.byItem[id] or {}) do if s.boss.inst == here then local _, l = GetItemInfo(id); t[#t + 1] = l or id end end end
      if #t == 0 then B:Print("no tienes deseos aquí.") return end
      local ch = GetNumRaidMembers() > 0 and "RAID" or (GetNumPartyMembers() > 0 and "PARTY") or "SAY"
      SendChatMessage("Busco: " .. table.concat(t, " "), ch)
    end },
    { "Vaciar", "danger", function() UI.Confirm("¿Vaciar tu lista de deseos?", function() wipe(B.db.deseos); Win:Fill() end) end },
  }, 26)
  bs[1]:SetPoint("TOPRIGHT", c, "TOPRIGHT", -16 - bs[2]:GetWidth() - 6, -8)
  v.list = UI.List(c, 40, ItemRow, FillItemRow)
  v.list:SetPoint("TOPLEFT", 14, -44); v.list:SetPoint("BOTTOMRIGHT", -18, 12)
  v.list:SetEmpty("Lista vacía. Marca la estrella de un objeto en el diario o en el buscador.")
end
function Win:FillDeseos()
  local rows = {}
  for id in pairs(B.db.deseos) do
    local src = B.byItem[id] and B.byItem[id][1]
    local extra = src and (src.boss.nombreTxt .. " · " .. src.boss.inst.nombreTxt) or "origen desconocido"
    rows[#rows + 1] = { id = id, chance = src and src.chance, src = src, extra = extra }
  end
  table.sort(rows, function(a, b) return (a.extra or "") < (b.extra or "") end)
  f.deseos.list:SetData(rows)
end

-------------------------------------------------------------------------------
-- Buscador
-------------------------------------------------------------------------------
local function BuildBuscador(v)
  local c = UI.Card(v); c:SetAllPoints()
  v.q = UI.Edit(c, 260, 26, "Nombre del objeto (al menos 3 letras)..."); v.q:SetPoint("TOPLEFT", 14, -12)
  v.q.onChange = function() if v.t then v.t:Cancel() end; v.t = B:After(0.4, function() Win:FillBuscador() end) end
  local db = B.db.loot
  local function chg() Win:FillBuscador() end
  v.slot = UI.Choice(c, 150, F.SLOTS, function() return db.slot end, function(x) db.slot = x; chg() end); v.slot:SetPoint("LEFT", v.q, "RIGHT", 8, 0)
  v.armor = UI.Choice(c, 130, F.ARMOR, function() return db.armor end, function(x) db.armor = x; chg() end); v.armor:SetPoint("LEFT", v.slot, "RIGHT", 6, 0)
  v.stat = UI.Choice(c, 150, F.STATS, function() return db.stat end, function(x) db.stat = x; chg() end); v.stat:SetPoint("LEFT", v.armor, "RIGHT", 6, 0)
  v.exp = UI.Choice(c, 170, EXPS, function() return state.exp end, function(x) state.exp = x; chg() end); v.exp:SetPoint("TOPLEFT", 14, -44)
  v.use = UI.Switch(c, db.onlyUsable, function(on) db.onlyUsable = on; chg() end); v.use:SetPoint("LEFT", v.exp, "RIGHT", 12, 0)
  v.useT = UI.Text(c, 10, C.dim); v.useT:SetPoint("LEFT", v.use, "RIGHT", 5, 0); v.useT:SetText("Lo puedo usar")
  v.count = UI.Text(c, 10, C.dim); v.count:SetPoint("TOPRIGHT", -16, -50)
  v.list = UI.List(c, 40, ItemRow, FillItemRow)
  v.list:SetPoint("TOPLEFT", 14, -78); v.list:SetPoint("BOTTOMRIGHT", -18, 12)
  v.list:SetEmpty("Escribe un nombre o elige ranura, armadura o estadística.\nLos objetos que el juego aún no conoce se cargan poco a poco.")
end
function Win:FillBuscador()
  local v = f.buscador
  local q = v.q:GetText() or ""
  local db = B.db.loot
  if #q < 3 and db.slot == "" and db.stat == "" and db.armor == "" then v.list:SetData({}); v.count:SetText("") return end
  local flt = { minQuality = math.max(2, db.minQuality), onlyUsable = db.onlyUsable, slot = db.slot, stat = db.stat, armor = db.armor, search = #q >= 3 and q or "" }
  local rows, n, missing, queued = {}, 0, 0, 0
  for id, srcs in pairs(B.byItem) do
    local s = srcs[1]
    local known = GetItemInfo(id)
    if not known and (state.exp == -1 or s.boss.inst.exp == state.exp) then
      missing = missing + 1
      if queued < 40 then B:Item(id); queued = queued + 1 end    -- se cargan poco a poco
    end
    if known and (state.exp == -1 or s.boss.inst.exp == state.exp) and F:Pass(id, flt) then
      local dn = ""
      for _, x in ipairs(B:DiffNames(s.boss.inst)) do if x[1] == s.diff then dn = x[2] end end
      rows[#rows + 1] = { id = id, chance = s.chance, src = s, extra = s.boss.nombreTxt .. " · " .. s.boss.inst.nombreTxt .. " (" .. dn .. ")" }
      n = n + 1
      if n >= 300 then break end
    end
  end
  table.sort(rows, function(a, b) local _, _, qa, la = GetItemInfo(a.id); local _, _, qb, lb = GetItemInfo(b.id); return (la or 0) > (lb or 0) end)
  v.list:SetData(rows)
  v.count:SetText(#rows .. " resultados" .. (n >= 300 and " (hay más: afina la búsqueda)" or "") .. (missing > 0 and ("  ·  " .. missing .. " objetos aún cargándose") or ""))
end

-------------------------------------------------------------------------------
-- Ajustes
-------------------------------------------------------------------------------
local function BuildAjustes(v)
  local c = UI.Card(v, "Ajustes", "Interface\\Icons\\INV_Misc_Gear_01"); c:SetAllPoints()
  local y = -46
  local function tog(title, desc, get, set)
    local t = UI.Toggle(c, title, desc, get, set)
    t:SetPoint("TOPLEFT", 16, y); t:SetPoint("RIGHT", c, "CENTER", -20, 0); y = y - t:GetHeight() - 8
    v.t = v.t or {}; v.t[#v.t + 1] = t
  end
  local db = B.db
  tog("«Cae de» en el texto de los objetos", "Jefe, instancia, dificultad y probabilidad.", function() return db.tooltip end, function(x) db.tooltip = x end)
  tog("Cuántas veces lo has visto caer", nil, function() return db.tooltipSeen end, function(x) db.tooltipSeen = x end)
  tog("Jefes en el mapa", "Retratos de los jefes en los mapas de las instancias del mapa del mundo; clic para ver su botín encima del mapa.", function() return db.map.skulls end, function(x) db.map.skulls = x; B:Fire("MAP") end)
  local ic = UI.Choice(c, 200, { { "logro", "Icono de logro del jefe" }, { "cara", "Cara del jefe en 3D" }, { "bolsa", "Bolsa de botín" } }, function() return db.map.icon or "logro" end, function(x) db.map.icon = x; B:Fire("MAP") end)
  local icl = UI.Label(c, "Jefes en el mapa como"); icl:SetPoint("TOPLEFT", c, "TOP", 20, -100); ic:SetPoint("TOPLEFT", c, "TOP", 20, -116)
  tog("Remolino que gira detrás de los jefes", nil, function() return db.map.portal end, function(x) db.map.portal = x; B:Fire("MAP") end)
  tog("Nombres encima de los jefes", nil, function() return db.map.labels end, function(x) db.map.labels = x; B:Fire("MAP") end)
  tog("Marcar a los jefes ya muertos", nil, function() return db.map.killed end, function(x) db.map.killed = x; B:Fire("MAP") end)
  tog("Avisar al entrar si aquí caen mis deseos", nil, function() return db.alerts.enterInstance end, function(x) db.alerts.enterInstance = x end)
  tog("Avisar al poner de objetivo a un jefe con mis deseos", nil, function() return db.alerts.target end, function(x) db.alerts.target = x end)
  tog("Avisar cuando cae uno de mis deseos", nil, function() return db.alerts.drop end, function(x) db.alerts.drop = x end)
  tog("Sonido en los avisos", nil, function() return db.alerts.sound end, function(x) db.alerts.sound = x end)
  tog("Botón en el minimapa", nil, function() return not db.minimap.hide end, function(x) db.minimap.hide = not x; if B.Minimap then B.Minimap() end end)
  local l = UI.Label(c, "Tamaño de los jefes en el mapa"); l:SetPoint("TOPLEFT", c, "TOP", 20, -46)
  local s = UI.Slider(c, 200, 30, 72, 1, db.map.size, function(x) db.map.size = x; B:Fire("MAP") end); s:SetPoint("TOPLEFT", c, "TOP", 20, -64)
  local logo = c:CreateTexture(nil, "ARTWORK"); logo:SetTexture(M .. "LogoCompleto"); logo:SetSize(300, 300)
  logo:SetPoint("BOTTOM", c, "BOTTOMRIGHT", -190, 40)
  local cr = UI.Text(c, 10, C.dim); cr:SetPoint("BOTTOMLEFT", 16, 14); cr:SetPoint("RIGHT", -16, 0)
  cr:SetText("Creado por Don Arequipa - Líder de la Comunidad Wargames. Ideas de YssBossLoot (Yssaril); código y arte propios. Datos de botín de AzerothCore 3.3.5 (GPL).")
end

-------------------------------------------------------------------------------
-- Ventana
-------------------------------------------------------------------------------
local VIEWS = { { "diario", "Diario", "Interface\\Icons\\INV_Misc_Book_09" }, { "deseos", "Deseos", "Interface\\Icons\\INV_Misc_Gift_05" },
                { "buscador", "Buscador", "Interface\\Icons\\INV_Misc_Spyglass_03" }, { "ajustes", "Ajustes", "Interface\\Icons\\INV_Misc_Gear_01" } }
local function Build()
  f = CreateFrame("Frame", "PathwatchBossLootFrame", UIParent)
  f:SetFrameStrata("HIGH"); f:SetToplevel(true); f:SetClampedToScreen(true); f:SetMovable(true); f:SetResizable(true)
  f:SetMinResize(1000, 600); f:SetMaxResize(1600, 1100); f:EnableMouse(true); f:Hide()
  tinsert(UISpecialFrames, "PathwatchBossLootFrame")
  f.bg = UI.Tex(f, "BACKGROUND", C.bg, 0.98); f.bg:SetAllPoints(); f.edge = UI.Border(f, C.lineHi); UI.Shadow(f, 16)
  local h = CreateFrame("Frame", nil, f); h:SetPoint("TOPLEFT", 1, -1); h:SetPoint("TOPRIGHT", -1, -1); h:SetHeight(HEAD)
  h:EnableMouse(true); h:RegisterForDrag("LeftButton")
  h:SetScript("OnDragStart", function() f:StartMoving() end)
  h:SetScript("OnDragStop", function() f:StopMovingOrSizing(); Win:Save() end)
  h.art = h:CreateTexture(nil, "BACKGROUND"); h.art:SetTexture(M .. "Hero"); h.art:SetAllPoints()
  h.line = UI.Tex(h, "ARTWORK", C.accent, 0.8); h.line:SetHeight(1); h.line:SetPoint("BOTTOMLEFT"); h.line:SetPoint("BOTTOMRIGHT")
  h.logo = h:CreateTexture(nil, "ARTWORK"); h.logo:SetTexture(M .. "Logo"); h.logo:SetSize(52, 52); h.logo:SetPoint("LEFT", 12, 0)
  h.title = UI.Text(h, 20, C.text); h.title:SetPoint("TOPLEFT", h.logo, "TOPRIGHT", 10, -6); h.title:SetText("Pathwatch Boss Loot")
  h.sub = UI.Text(h, 10, C.accent); h.sub:SetPoint("TOPLEFT", h.title, "BOTTOMLEFT", 1, -4); h.sub:SetText("DIARIO DE BOTÍN  ·  82 INSTANCIAS")
  h.close = UI.Button(h, "X", 30, 30, "ghost", function() f:Hide() end); h.close:SetPoint("RIGHT", -12, 0)
  h.aa = LT:Button(h, { acento = C.accent, texto = C.text, tenue = C.dim, fondo = { 0.06, 0.07, 0.09 } }, true, "Letra y tamaño del diario")
  h.aa:SetSize(34, 30); h.aa:SetPoint("RIGHT", h.close, "LEFT", -6, 0)
  f.tabs = {}
  local prev
  for i = #VIEWS, 1, -1 do
    local vdef = VIEWS[i]
    local b = UI.Button(h, vdef[2], 100, 30, "ghost", function() Win:Show(vdef[1]) end)
    b:SetIcon(vdef[3], 18); UI.Fit(b, 30, 96)
    if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0) else b:SetPoint("RIGHT", h.aa, "LEFT", -12, 0) end
    f.tabs[vdef[1]] = b; prev = b
  end
  local body = CreateFrame("Frame", nil, f); body:SetPoint("TOPLEFT", 14, -(HEAD + 12)); body:SetPoint("BOTTOMRIGHT", -14, 14)
  f.body = body
  for _, vdef in ipairs(VIEWS) do
    local v = CreateFrame("Frame", nil, body); v:SetAllPoints(); v:Hide()
    f[vdef[1]] = v
  end
  BuildDiario(f.diario); BuildDeseos(f.deseos); BuildBuscador(f.buscador); BuildAjustes(f.ajustes)
  local grip = CreateFrame("Button", nil, f); grip:SetSize(14, 14); grip:SetPoint("BOTTOMRIGHT", -3, 3)
  grip.t = UI.Tex(grip, "OVERLAY", C.lineHi, 1); grip.t:SetPoint("BOTTOMRIGHT"); grip.t:SetSize(10, 2)
  grip.t2 = UI.Tex(grip, "OVERLAY", C.lineHi, 1); grip.t2:SetPoint("BOTTOMRIGHT"); grip.t2:SetSize(2, 10)
  grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); Win:Save() end)
  local w = B.db.win
  f:SetSize(w.w or 1100, w.h or 700)
  if w.p then f:SetPoint(w.p, UIParent, w.rp, w.x, w.y) else f:SetPoint("CENTER") end
end

function Win:Save()
  local w = B.db.win
  w.w, w.h = math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5)
  local p, _, rp, x, y = f:GetPoint(1); w.p, w.rp, w.x, w.y = p, rp, x, y
end

function Win:Fill()
  if not f or not f:IsShown() then return end
  if state.view == "diario" then self:FillDiario()
  elseif state.view == "deseos" then self:FillDeseos()
  elseif state.view == "buscador" then self:FillBuscador()
  elseif state.view == "ajustes" then for _, t in ipairs(f.ajustes.t or {}) do t:Refresh() end end
end

function Win:Show(view)
  state.view = view or state.view
  for k, b in pairs(f.tabs) do b:SetActive(k == state.view) end
  for _, vdef in ipairs(VIEWS) do UI.Shown(f[vdef[1]], vdef[1] == state.view) end
  self:Fill()
end

--- Abre el diario (opcional: instancia, jefe o texto de búsqueda)
function Win:Open(inst, boss, search)
  if not B:Load() then B:Print("los datos se cargan al salir de combate.") return end
  if not f then Build() end
  f:Show()
  if inst then state.inst = inst; state.boss = boss or 1; state.diff = nil; state.view = "diario" end
  if search then f.diario.search:SetText(search) end
  self:Show(state.view)
end
function Win:Toggle() if f and f:IsShown() then f:Hide() else self:Open() end end
function Win:OpenBoss(b) self:Open(b.inst, b.index) end

B:Listen("ITEM", function() if f and f:IsShown() then if Win.pending then Win.pending:Cancel() end; Win.pending = B:After(0.3, function() Win:Fill() end) end end)
B:Listen("WISH", function() Win:Fill() end)
B:Listen("KILL", function() Win:Fill() end)
function Win:SetSearch(t) if f and t and t ~= "" then f.buscador.q:SetText(t); self:FillBuscador() end end
