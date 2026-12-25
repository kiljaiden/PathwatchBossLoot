--[[ Pathwatch Boss Loot - UI/Extra.lua
     Menú desplegable, selector, diálogos (pregunta, confirmar, copiar/pegar), casilla de varias líneas
     y ventanitas flotantes con filas de barra (CD, monitores, cronómetro...). ]]
local _, ns = ...
local P = ns.P
local UI = P.UI
local C = UI.C
local WHITE = UI.WHITE

-------------------------------------------------------------------------------
-- Menú desplegable propio
-------------------------------------------------------------------------------
local menu
function UI.Menu()
  if menu then return menu end
  menu = CreateFrame("Frame", "PathwatchBLMenu", UIParent)
  menu:SetFrameStrata("FULLSCREEN_DIALOG")
  menu:SetClampedToScreen(true)
  menu.bg = UI.Tex(menu, "BACKGROUND", C.card, 0.99); menu.bg:SetAllPoints()
  menu.edge = UI.Border(menu, C.lineHi)
  UI.Shadow(menu, 8)
  menu.btns = {}
  menu:Hide(); menu:EnableMouse(true)
  tinsert(UISpecialFrames, "PathwatchBLMenu")
  local closer = CreateFrame("Button", nil, menu)
  closer:SetFrameStrata("FULLSCREEN"); closer:SetAllPoints(UIParent); closer:RegisterForClicks("AnyUp")
  closer:SetScript("OnClick", function() menu:Hide() end)
  function menu:Open(anchor, items)
    local w = 150
    for i, it in ipairs(items) do
      local b = self.btns[i]
      if not b then
        b = CreateFrame("Button", nil, self); b:SetHeight(20)
        b.hl = UI.Tex(b, "BACKGROUND", C.accent, 0.18); b.hl:SetAllPoints(); b.hl:Hide()
        b.check = b:CreateTexture(nil, "ARTWORK"); b.check:SetSize(6, 6); b.check:SetPoint("LEFT", 8, 0)
        b.check:SetTexture(P.MEDIA .. "Circle"); b.check:SetVertexColor(C.accent[1], C.accent[2], C.accent[3])
        b.t = UI.Text(b, 11, C.text); b.t:SetPoint("LEFT", 20, 0)
        b:SetScript("OnEnter", function(s) if not s.title then s.hl:Show() end end)
        b:SetScript("OnLeave", function(s) s.hl:Hide() end)
        self.btns[i] = b
      end
      b.title = it.title
      b.t:SetText(it.text or "")
      local c = it.title and C.faint or (it.color or C.text)
      b.t:SetTextColor(c[1], c[2], c[3])
      UI.Shown(b.check, it.checked)
      b:SetScript("OnClick", function() if it.title then return end self:Hide(); if it.func then it.func() end end)
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 20); b:SetPoint("RIGHT", -4, 0)
      b:Show()
      w = math.max(w, b.t:GetStringWidth() + 36)
    end
    for i = #items + 1, #self.btns do self.btns[i]:Hide() end
    self:SetSize(w, #items * 20 + 8)
    self:ClearAllPoints()
    if anchor and anchor.GetBottom and anchor:IsVisible() and anchor.GetObjectType and anchor:GetObjectType() == "Button" and not anchor.cursorMenu then
      self:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    else
      local x, y = GetCursorPosition()
      local s = UIParent:GetEffectiveScale()
      self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s + 6, y / s + 6)
    end
    self:Show(); closer:Show()
  end
  menu:SetScript("OnHide", function() closer:Hide() end)
  return menu
end

--- Selector: botón que abre el menú. choices = { {valor, texto}, ... }
function UI.Choice(parent, w, choices, get, set)
  local b = UI.Button(parent, "", w or 170, 24, "ghost")
  b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 9, 0); b.text:SetPoint("RIGHT", -20, 0); b.text:SetJustifyH("LEFT")
  b.arrow = UI.Text(b, 10, C.dim); b.arrow:SetPoint("RIGHT", -8, 0); b.arrow:SetText("v")
  local function label()
    local list = type(choices) == "function" and choices() or choices
    for _, c in ipairs(list) do if c[1] == get() then return c[2] end end
    return tostring(get() or "-")
  end
  function b:Refresh() self.text:SetText(label()) end
  b:SetScript("OnClick", function(self)
    local items = {}
    local list = type(choices) == "function" and choices() or choices
    for _, c in ipairs(list) do
      items[#items + 1] = { text = c[2], checked = c[1] == get(), func = function() set(c[1]); self:Refresh() end }
    end
    UI.Menu():Open(self, items)
  end)
  b:Refresh()
  return b
end

UI.CHANNELS = {
  { "NONE", "No avisar" }, { "SELF", "Solo a mí" }, { "GROUP", "Grupo o banda" }, { "RAID_WARNING", "Aviso de banda" },
  { "SAY", "Decir" }, { "YELL", "Gritar" },
}

-------------------------------------------------------------------------------
-- Diálogos
-------------------------------------------------------------------------------
local dlg
local function Dialog()
  if dlg then return dlg end
  dlg = CreateFrame("Frame", "PathwatchBLDialog", UIParent)
  dlg:SetFrameStrata("FULLSCREEN_DIALOG"); dlg:SetToplevel(true)
  dlg:SetSize(420, 150); dlg:SetPoint("CENTER", 0, 120)
  dlg:EnableMouse(true); dlg:SetMovable(true); dlg:RegisterForDrag("LeftButton")
  dlg:SetScript("OnDragStart", dlg.StartMoving); dlg:SetScript("OnDragStop", dlg.StopMovingOrSizing)
  dlg.bg = UI.Tex(dlg, "BACKGROUND", C.card, 0.99); dlg.bg:SetAllPoints()
  dlg.edge = UI.Border(dlg, C.lineHi)
  dlg.stripe = UI.Tex(dlg, "BORDER", C.accent, 1); dlg.stripe:SetPoint("TOPLEFT"); dlg.stripe:SetPoint("TOPRIGHT"); dlg.stripe:SetHeight(2)
  UI.Shadow(dlg, 12)
  dlg.title = UI.Text(dlg, 13, C.text); dlg.title:SetPoint("TOPLEFT", 16, -16); dlg.title:SetPoint("RIGHT", -16, 0)
  dlg.edit = UI.Edit(dlg, 388, 26); dlg.edit:SetPoint("TOPLEFT", 16, -48)
  dlg.sf = CreateFrame("ScrollFrame", "PathwatchBLDialogScroll", dlg, "UIPanelScrollFrameTemplate")
  dlg.sf:SetPoint("TOPLEFT", 16, -44); dlg.sf:SetPoint("BOTTOMRIGHT", -36, 50)
  dlg.sfbg = UI.Tex(dlg, "BORDER", C.input, 1); dlg.sfbg:SetPoint("TOPLEFT", dlg.sf, -4, 4); dlg.sfbg:SetPoint("BOTTOMRIGHT", dlg.sf, 26, -4)
  dlg.big = CreateFrame("EditBox", nil, dlg.sf)
  dlg.big:SetMultiLine(true); dlg.big:SetAutoFocus(false); dlg.big:SetFont(UI.FONT, 11, ""); dlg.big:SetWidth(360)
  dlg.big:SetTextColor(C.text[1], C.text[2], C.text[3])
  dlg.big:SetScript("OnEscapePressed", function() dlg:Hide() end)
  dlg.sf:SetScrollChild(dlg.big)
  dlg.ok = UI.Button(dlg, "Aceptar", 110, 28, "primary"); dlg.ok:SetPoint("BOTTOMRIGHT", -132, 14)
  dlg.cancel = UI.Button(dlg, "Cancelar", 110, 28, "ghost", function() dlg:Hide() end); dlg.cancel:SetPoint("BOTTOMRIGHT", -16, 14)
  dlg.edit:SetScript("OnEnterPressed", function() dlg.ok:Click() end)
  dlg.edit:SetScript("OnEscapePressed", function() dlg:Hide() end)
  tinsert(UISpecialFrames, "PathwatchBLDialog")
  return dlg
end

local function Mode(d, kind)
  UI.Shown(d.edit, kind == "prompt")
  UI.Shown(d.sf, kind == "box"); UI.Shown(d.sfbg, kind == "box")
  d:SetSize(kind == "box" and 520 or 420, kind == "box" and 340 or (kind == "prompt" and 124 or 100))
  d.big:SetWidth(kind == "box" and 460 or 360)
end

function UI.Prompt(title, value, onOk)
  local d = Dialog(); Mode(d, "prompt")
  d.title:SetText(title)
  d.edit:SetText(value or ""); d.edit:SetFocus(); d.edit:HighlightText()
  d.ok.text:SetText("Aceptar"); d.cancel:Show()
  d.ok:SetScript("OnClick", function() local t = d.edit:GetText(); d:Hide(); if onOk then onOk(t) end end)
  d:Show()
end

function UI.Confirm(title, onYes)
  local d = Dialog(); Mode(d, "confirm")
  d.title:SetText(title)
  d.ok.text:SetText("Sí"); d.cancel:Show()
  d.ok:SetScript("OnClick", function() d:Hide(); if onYes then onYes() end end)
  d:Show()
end

--- Sin onOk: texto para copiar. Con onOk: caja para pegar.
function UI.CopyBox(title, text, onOk, okLabel)
  local d = Dialog(); Mode(d, "box")
  d.title:SetText(title .. (onOk and "  |cff8c99a8(pega con Ctrl+V)|r" or "  |cff8c99a8(copia con Ctrl+C)|r"))
  d.big:SetText(text or ""); d.big:SetFocus(); d.big:HighlightText()
  if onOk then
    d.ok.text:SetText(okLabel or "Aceptar"); d.cancel:Show()
    d.ok:SetScript("OnClick", function() local t = d.big:GetText(); d:Hide(); onOk(t) end)
  else
    d.ok.text:SetText("Cerrar"); d.cancel:Hide()
    d.ok:SetScript("OnClick", function() d:Hide() end)
  end
  d:Show()
end

-------------------------------------------------------------------------------
-- Casilla de varias líneas
-------------------------------------------------------------------------------
local multiN = 0
function UI.MultiEdit(parent)
  multiN = multiN + 1
  local f = CreateFrame("Frame", nil, parent)
  f.bg = UI.Tex(f, "BACKGROUND", C.input, 1); f.bg:SetAllPoints()
  f.edge = UI.Border(f, C.line)
  local sf = CreateFrame("ScrollFrame", "PathwatchBLMulti" .. multiN, f, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 8, -8); sf:SetPoint("BOTTOMRIGHT", -28, 8)
  local e = CreateFrame("EditBox", nil, sf)
  e:SetMultiLine(true); e:SetAutoFocus(false); e:SetFont(UI.FONT, 11, ""); e:SetTextColor(C.text[1], C.text[2], C.text[3])
  e:SetWidth(300); e:SetScript("OnEscapePressed", e.ClearFocus)
  e:SetScript("OnCursorChanged", function(_, _, y, _, h)
    local top, vh = sf:GetVerticalScroll(), sf:GetHeight()
    y = -y
    if y < top then sf:SetVerticalScroll(y) elseif y + h > top + vh then sf:SetVerticalScroll(y + h - vh) end
  end)
  e:SetScript("OnEditFocusGained", function() f.edge:SetColor(C.accent) end)
  e:SetScript("OnEditFocusLost", function(self) f.edge:SetColor(C.line); if f.onCommit then f.onCommit(self:GetText()) end end)
  sf:SetScrollChild(e)
  f:SetScript("OnSizeChanged", function(_, w) e:SetWidth(math.max(50, w - 40)) end)
  f:EnableMouse(true); f:SetScript("OnMouseDown", function() e:SetFocus() end)
  f.edit, f.scroll = e, sf
  return f
end

-------------------------------------------------------------------------------
-- Ventanitas flotantes
--   UI.Floating(key, { title, icon, width, rowH, maxRows, point, menu(panel, items), tip, empty })
--   panel:SetLines({ {izq, der, r, g, b, icon=, value=0..1, header=, tip=, click=} })
-------------------------------------------------------------------------------
P.panels = {}
local function pdb(key, def)
  local d = P.db.panels[key]
  if not d then d = {}; P.db.panels[key] = d end
  for k, v in pairs(def) do if d[k] == nil then d[k] = type(v) == "table" and { unpack(v) } or v end end
  return d
end

function UI.Floating(key, opts)
  if P.panels[key] then return P.panels[key] end
  local d = pdb(key, { width = opts.width or 210, rowH = opts.rowH or 16, maxRows = opts.maxRows or 12,
                       point = opts.point or { "CENTER", "CENTER", 0, 0 }, locked = false, scale = 1, alpha = 1, shown = false })
  local f = CreateFrame("Frame", "PathwatchBL_" .. key, UIParent)
  f.key, f.d, f.opts = key, d, opts
  f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true); f:SetMovable(true)
  f.bg = UI.Tex(f, "BACKGROUND", C.bg, 0.82); f.bg:SetAllPoints()
  f.edge = UI.Border(f, C.line, 0.9)

  local h = CreateFrame("Button", nil, f)
  h:SetHeight(20); h:SetPoint("TOPLEFT", 1, -1); h:SetPoint("TOPRIGHT", -1, -1)
  h.bg = UI.Tex(h, "BACKGROUND", C.card, 0.98); h.bg:SetAllPoints()
  h.acc = UI.Tex(h, "BORDER", C.accent, 1); h.acc:SetWidth(2); h.acc:SetPoint("TOPLEFT"); h.acc:SetPoint("BOTTOMLEFT")
  h.icon = h:CreateTexture(nil, "ARTWORK"); h.icon:SetSize(14, 14); h.icon:SetPoint("LEFT", 6, 0)
  h.icon:SetTexture(opts.icon or (P.MEDIA .. "Logo")); h.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  h.text = UI.Text(h, 10, C.text, "OUTLINE"); h.text:SetPoint("LEFT", h.icon, "RIGHT", 5, 0); h.text:SetPoint("RIGHT", -40, 0)
  h.text:SetText(opts.title or key)
  h.right = UI.Text(h, 10, C.accent, "OUTLINE"); h.right:SetPoint("RIGHT", -20, 0); h.right:SetJustifyH("RIGHT")
  h.menu = CreateFrame("Button", nil, h); h.menu:SetSize(14, 14); h.menu:SetPoint("RIGHT", -3, 0)
  h.menu.t = h.menu:CreateTexture(nil, "ARTWORK"); h.menu.t:SetAllPoints(); h.menu.t:SetTexture("Interface\\Buttons\\UI-OptionsButton")
  h.menu:SetScript("OnClick", function() h.menu.cursorMenu = true; f:ShowMenu() end)
  h:RegisterForClicks("LeftButtonUp", "RightButtonUp"); h:RegisterForDrag("LeftButton")
  h:SetScript("OnDragStart", function() if not d.locked then f:StartMoving() end end)
  h:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    local p, _, rp, x, y = f:GetPoint()
    d.point = { p, rp, math.floor(x + 0.5), math.floor(y + 0.5) }
  end)
  h:SetScript("OnClick", function(_, btn)
    if btn == "RightButton" then f:ShowMenu() elseif opts.onTitleClick then opts.onTitleClick(f) end
  end)
  h:SetScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    GameTooltip:AddLine(opts.title or key, C.accent[1], C.accent[2], C.accent[3])
    for _, l in ipairs(opts.tip or {}) do GameTooltip:AddLine(l, 1, 1, 1, true) end
    GameTooltip:AddLine("Arrastra para mover; clic derecho: menú.", 0.55, 0.6, 0.66, true)
    GameTooltip:Show()
  end)
  h:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.head = h

  f.rows = {}
  local function Row(i)
    local r = f.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, f)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.bar = CreateFrame("StatusBar", nil, r)
    r.bar:SetAllPoints(); r.bar:SetStatusBarTexture(P.MEDIA .. "Bar"); r.bar:SetMinMaxValues(0, 1)
    r.bar.bg = r.bar:CreateTexture(nil, "BACKGROUND"); r.bar.bg:SetAllPoints(); r.bar.bg:SetTexture(WHITE); r.bar.bg:SetVertexColor(0.1, 0.12, 0.15, 0.6)
    r.icon = r.bar:CreateTexture(nil, "ARTWORK"); r.icon:SetPoint("LEFT"); r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.left = UI.Text(r.bar, 11, C.text, "OUTLINE"); r.left:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
    r.right = UI.Text(r.bar, 11, C.text, "OUTLINE"); r.right:SetPoint("RIGHT", -4, 0); r.right:SetJustifyH("RIGHT")
    r.left:SetPoint("RIGHT", r.right, "LEFT", -4, 0)
    r.hl = r.bar:CreateTexture(nil, "OVERLAY"); r.hl:SetAllPoints(); r.hl:SetTexture(WHITE); r.hl:SetVertexColor(1, 1, 1, 0.08); r.hl:Hide()
    r:SetScript("OnEnter", function(self)
      self.hl:Show()
      local e = self.e
      if e and e.tip then
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if type(e.tip) == "function" then e.tip(GameTooltip) else
          for k, l in ipairs(e.tip) do if k == 1 then GameTooltip:AddLine(l, C.accent[1], C.accent[2], C.accent[3]) else GameTooltip:AddLine(l, 1, 1, 1, true) end end
        end
        GameTooltip:Show()
      end
    end)
    r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self, btn) local e = self.e; if e and e.click then e.click(btn, e) end end)
    f.rows[i] = r
    return r
  end

  function f:SetLines(list)
    local rh = d.rowH
    local n = math.min(#list, d.maxRows)
    for i = 1, n do
      local e, r = list[i], Row(i)
      r.e = e
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 2, -22 - (i - 1) * (rh + 1)); r:SetPoint("TOPRIGHT", -2, -22 - (i - 1) * (rh + 1)); r:SetHeight(rh)
      local fs = math.max(8, math.floor(rh * 0.68))
      r.left:SetFont(UI.FONT, fs, "OUTLINE"); r.right:SetFont(UI.FONT, fs, "OUTLINE")
      if e.icon then r.icon:SetTexture(e.icon); r.icon:SetSize(rh, rh); r.icon:Show() else r.icon:SetSize(0.1, rh); r.icon:Hide() end
      r.left:SetText(e[1] or ""); r.right:SetText(e[2] or "")
      if e.header then
        r.bar:SetStatusBarColor(C.accent[1] * 0.3, C.accent[2] * 0.3, C.accent[3] * 0.3, 0.95); r.bar:SetValue(1)
        r.left:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
      else
        local cr, cg, cb = e[3] or C.accent[1], e[4] or C.accent[2], e[5] or C.accent[3]
        if e.value then r.bar:SetStatusBarColor(cr, cg, cb, 0.85); r.bar:SetValue(e.value)
        else r.bar:SetStatusBarColor(cr, cg, cb, 0.22); r.bar:SetValue(1) end
        r.left:SetTextColor(1, 1, 1)
      end
      r:Show()
    end
    for i = n + 1, #self.rows do self.rows[i]:Hide() end
    self:SetHeight(22 + math.max(1, n) * (rh + 1) + 2)
    UI.Shown(self.empty, n == 0)
  end

  f.empty = UI.Text(f, 10, C.faint, "OUTLINE"); f.empty:SetPoint("TOPLEFT", 6, -26); f.empty:SetText(opts.empty or "Sin datos.")
  function f:SetTitle(t, right) self.head.text:SetText(t or ""); self.head.right:SetText(right or "") end
  function f:Apply()
    self:SetScale(d.scale or 1); self:SetAlpha(d.alpha or 1); self:SetWidth(d.width)
    self:ClearAllPoints()
    local p = d.point
    self:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  function f:ResetPos() d.point = { unpack(opts.point or { "CENTER", "CENTER", 0, 0 }) }; self:Apply() end
  function f:ShowMenu()
    local items = {}
    if opts.menu then opts.menu(self, items) end
    items[#items + 1] = { text = d.locked and "Desbloquear" or "Bloquear", func = function() d.locked = not d.locked end }
    items[#items + 1] = { text = "Más ancha", func = function() d.width = math.min(500, d.width + 20); self:Apply() end }
    items[#items + 1] = { text = "Más estrecha", func = function() d.width = math.max(120, d.width - 20); self:Apply() end }
    items[#items + 1] = { text = "Más filas", func = function() d.maxRows = math.min(40, d.maxRows + 2); if self.Refresh then self:Refresh() end end }
    items[#items + 1] = { text = "Menos filas", func = function() d.maxRows = math.max(2, d.maxRows - 2); if self.Refresh then self:Refresh() end end }
    items[#items + 1] = { text = "Ocultar", func = function() self:Close() end }
    UI.Menu():Open(nil, items)
  end
  function f:Open() d.shown = true; self:Show(); if self.Refresh then self:Refresh() end end
  function f:Close() d.shown = false; self:Hide(); if opts.onHide then opts.onHide(self) end end
  function f:Toggle() if self:IsShown() then self:Close() else self:Open() end end
  f:Apply()
  f:Hide()
  P.panels[key] = f
  return f
end
