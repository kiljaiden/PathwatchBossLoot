--[[ Pathwatch Boss Loot - UI/Kit.lua
     Piezas de la interfaz «Panel de control»: pizarra oscura, tarjetas planas y acento turquesa. Sin dependencias. ]]
local _, ns = ...
local P = ns.P
local UI = {}
P.UI = UI

local WHITE = "Interface\\Buttons\\WHITE8X8"
local M = P.MEDIA
UI.WHITE = WHITE
UI.FONT = "Fonts\\FRIZQT__.TTF"
UI.BOLD = "Fonts\\FRIZQT__.TTF"
UI.NUM = "Fonts\\ARIALN.TTF"

UI.C = {
  bg     = { 0.043, 0.051, 0.067 },
  rail   = { 0.031, 0.038, 0.050 },
  card   = { 0.071, 0.082, 0.106 },
  cardHi = { 0.098, 0.114, 0.145 },
  input  = { 0.035, 0.042, 0.055 },
  line   = { 0.150, 0.172, 0.212 },
  lineHi = { 0.250, 0.290, 0.350 },
  accent = { 0.25, 0.86, 0.78 },
  accentDim = { 0.14, 0.46, 0.42 },
  violet = { 0.58, 0.48, 1.00 },
  text   = { 0.92, 0.94, 0.96 },
  dim    = { 0.55, 0.60, 0.66 },
  faint  = { 0.36, 0.40, 0.46 },
  good   = { 0.36, 0.86, 0.46 },
  warn   = { 1.00, 0.74, 0.26 },
  bad    = { 1.00, 0.40, 0.40 },
}
local C = UI.C
UI.HEX = { accent = "|cff40dcc8", dim = "|cff8c99a8", good = "|cff5cdb75", warn = "|cffffbd42", bad = "|cffff6666", violet = "|cff947aff" }

function UI.Tex(parent, layer, c, a, sub)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
  t:SetTexture(WHITE)
  if c then t:SetVertexColor(c[1], c[2], c[3], a or 1) end
  return t
end

function UI.Border(f, c, a, inset, layer)
  inset = inset or 0
  local e = {}
  -- f puede ser una textura (p. ej. un icono): las texturas no crean texturas, se cuelga del marco que la tiene
  local host = f.CreateTexture and f or f:GetParent()
  local function edge(p1, p2, horiz)
    local t = host:CreateTexture(nil, layer or (host == f and "BORDER" or "OVERLAY"))
    t:SetTexture(WHITE)
    t:SetPoint(p1, f, p1, inset * (p1:find("LEFT") and 1 or -1), inset * (p1:find("TOP") and -1 or 1))
    t:SetPoint(p2, f, p2, inset * (p2:find("LEFT") and 1 or -1), inset * (p2:find("TOP") and -1 or 1))
    if horiz then t:SetHeight(1) else t:SetWidth(1) end
    e[#e + 1] = t
  end
  edge("TOPLEFT", "TOPRIGHT", true)
  edge("BOTTOMLEFT", "BOTTOMRIGHT", true)
  edge("TOPLEFT", "BOTTOMLEFT", false)
  edge("TOPRIGHT", "BOTTOMRIGHT", false)
  function e:SetColor(cc, aa) for _, t in ipairs(self) do t:SetVertexColor(cc[1], cc[2], cc[3], aa or 1) end end
  function e:Show() for _, t in ipairs(self) do t:Show() end end
  function e:Hide() for _, t in ipairs(self) do t:Hide() end end
  e:SetColor(c or C.line, a)
  return e
end

function UI.Text(parent, size, color, flags, layer, font)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFont(font or UI.FONT, size or 12, flags or "")
  fs:SetShadowOffset(1, -1)
  fs:SetShadowColor(0, 0, 0, 0.8)
  color = color or C.text
  fs:SetTextColor(color[1], color[2], color[3])
  fs:SetJustifyH("LEFT")
  return fs
end

function UI.Shown(f, on) if on then f:Show() else f:Hide() end end
function UI.Enabled(b, on) if on then b:Enable() else b:Disable() end end

--- Sombra suave detrás de un marco.
function UI.Shadow(f, size)
  size = size or 10
  local s = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  s:SetTexture(M .. "Shadow")
  s:SetPoint("TOPLEFT", -size, size); s:SetPoint("BOTTOMRIGHT", size, -size)
  s:SetVertexColor(0, 0, 0, 0.85)
  return s
end

-------------------------------------------------------------------------------
-- Tarjeta: fondo, borde, título opcional con icono y zona "right" para botones
-------------------------------------------------------------------------------
function UI.Card(parent, title, icon)
  local f = CreateFrame("Frame", nil, parent)
  f.bg = UI.Tex(f, "BACKGROUND", C.card, 0.96); f.bg:SetAllPoints()
  f.edge = UI.Border(f, C.line)
  f.top = UI.Tex(f, "BORDER", { 1, 1, 1 }, 0.035); f.top:SetPoint("TOPLEFT", 1, -1); f.top:SetPoint("TOPRIGHT", -1, -1); f.top:SetHeight(1)
  f.pad = 14
  if title then
    local x = 14
    if icon then
      f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(18, 18); f.icon:SetPoint("TOPLEFT", 12, -11)
      f.icon:SetTexture(icon); f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      x = 38
    end
    f.title = UI.Text(f, 13, C.text, nil, nil, UI.BOLD)
    f.title:SetPoint("TOPLEFT", x, -13)
    f.title:SetText(title)
    f.sub = UI.Text(f, 10, C.dim)
    f.sub:SetPoint("LEFT", f.title, "RIGHT", 8, -1)
    f.head = 40
  else
    f.head = 0
  end
  function f:Accent(on) self.edge:SetColor(on and C.accentDim or C.line) end
  return f
end

--- Título de sección pequeño en mayúsculas.
function UI.Label(parent, text, color)
  local fs = UI.Text(parent, 10, color or C.faint)
  fs:SetText(text and text:upper() or "")
  return fs
end

-------------------------------------------------------------------------------
-- Botones: "ghost" (por defecto), "primary" (acento), "danger", "flat" (sin borde)
-------------------------------------------------------------------------------
local function paint(b)
  local en = b:IsEnabled() == 1
  local hi = b.hover and en
  local s = b.active and "primary" or b.style
  if not en then
    b.bg:SetVertexColor(0.06, 0.07, 0.085, 1); b.edge:SetColor(C.line, 0.6)
    b.text:SetTextColor(C.faint[1], C.faint[2], C.faint[3])
    if b.icon then b.icon:SetDesaturated(true); b.icon:SetAlpha(0.5) end
    return
  end
  if b.icon then b.icon:SetDesaturated(false); b.icon:SetAlpha(1) end
  if s == "primary" then
    local k = hi and 1.12 or 1
    b.bg:SetVertexColor(C.accent[1] * 0.55 * k, C.accent[2] * 0.55 * k, C.accent[3] * 0.55 * k, 1)
    b.edge:SetColor(hi and C.accent or { C.accent[1] * 0.8, C.accent[2] * 0.8, C.accent[3] * 0.8 })
    b.text:SetTextColor(1, 1, 1)
  elseif s == "danger" then
    b.bg:SetVertexColor(hi and 0.42 or 0.30, 0.10, 0.11, 1)
    b.edge:SetColor(hi and C.bad or { 0.6, 0.22, 0.22 })
    b.text:SetTextColor(1, 0.9, 0.9)
  elseif s == "flat" then
    b.bg:SetVertexColor(1, 1, 1, hi and 0.06 or 0)
    b.edge:SetColor(C.line, 0)
    b.text:SetTextColor(hi and 1 or C.dim[1], hi and 1 or C.dim[2], hi and 1 or C.dim[3])
  else
    b.bg:SetVertexColor(hi and C.cardHi[1] or 0.085, hi and C.cardHi[2] or 0.098, hi and C.cardHi[3] or 0.125, 1)
    b.edge:SetColor(hi and C.lineHi or C.line)
    b.text:SetTextColor(C.text[1], C.text[2], C.text[3])
  end
end

function UI.Button(parent, text, w, h, style, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w or 110, h or 26)
  b.style = style or "ghost"
  b.bg = UI.Tex(b, "BACKGROUND"); b.bg:SetAllPoints()
  b.edge = UI.Border(b)
  b.text = UI.Text(b, 11)
  b.text:SetPoint("CENTER", 0, 0); b.text:SetJustifyH("CENTER")
  b:SetFontString(b.text)
  b:SetText(text or "")
  function b:SetIcon(path, size, keepCoords)
    if not self.icon then self.icon = self:CreateTexture(nil, "ARTWORK") end
    size = size or (self:GetHeight() - 10)
    self.icon:SetSize(size, size)
    self.icon:SetTexture(path)
    if not keepCoords then self.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    self.icon:ClearAllPoints(); self.text:ClearAllPoints()
    if (self:GetText() or "") == "" then
      self.icon:SetPoint("CENTER")
    else
      self.icon:SetPoint("LEFT", 8, 0)
      self.text:SetPoint("LEFT", self.icon, "RIGHT", 6, 0)
    end
  end
  function b:SetActive(on) self.active = on and true or nil; paint(self) end
  function b:SetStyle(s) self.style = s; paint(self) end
  b:SetScript("OnEnter", function(self)
    self.hover = true; paint(self)
    if self.tip then
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(self.tip[1], C.accent[1], C.accent[2], C.accent[3])
      for i = 2, #self.tip do GameTooltip:AddLine(self.tip[i], 1, 1, 1, true) end
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self) self.hover = nil; paint(self); GameTooltip:Hide() end)
  b:HookScript("OnEnable", paint)
  b:HookScript("OnDisable", paint)
  if onClick then b:SetScript("OnClick", onClick) end
  paint(b)
  return b
end

function UI.Fit(b, pad, min)
  b:SetWidth(math.max(min or 0, b.text:GetStringWidth() + (pad or 24) + (b.icon and b.icon:GetWidth() + 6 or 0)))
  return b
end

--- Fila de botones: crea botones seguidos de izquierda a derecha. defs = { {texto, estilo, fn, tip}, ... }
function UI.ButtonRow(parent, defs, h, gap)
  local list, prev = {}, nil
  for _, d in ipairs(defs) do
    local b = UI.Button(parent, d[1], 80, h or 26, d[2], d[3])
    UI.Fit(b, 26, 64)
    if d[4] then b.tip = d[4] end
    if prev then b:SetPoint("LEFT", prev, "RIGHT", gap or 6, 0) end
    list[#list + 1] = b
    prev = b
  end
  return list
end

-------------------------------------------------------------------------------
-- Interruptor
-------------------------------------------------------------------------------
function UI.Switch(parent, checked, onChange)
  local s = CreateFrame("Button", nil, parent)
  s:SetSize(36, 18)
  s.track = s:CreateTexture(nil, "ARTWORK"); s.track:SetTexture(M .. "Pill"); s.track:SetAllPoints()
  s.knob = s:CreateTexture(nil, "OVERLAY"); s.knob:SetTexture(M .. "Circle"); s.knob:SetSize(14, 14)
  function s:SetChecked(on)
    self.checked = on and true or false
    self.knob:ClearAllPoints()
    if self.checked then
      self.track:SetVertexColor(C.accent[1] * 0.8, C.accent[2] * 0.8, C.accent[3] * 0.8)
      self.knob:SetPoint("RIGHT", -2, 0); self.knob:SetVertexColor(1, 1, 1)
    else
      self.track:SetVertexColor(0.17, 0.19, 0.23)
      self.knob:SetPoint("LEFT", 2, 0); self.knob:SetVertexColor(0.55, 0.6, 0.66)
    end
  end
  function s:GetChecked() return self.checked end
  s:SetScript("OnClick", function(self)
    self:SetChecked(not self.checked)
    PlaySound("igMainMenuOptionCheckBoxOn")
    if onChange then onChange(self.checked, self) end
  end)
  s:SetChecked(checked)
  return s
end

--- Fila de opción: título, descripción y el interruptor a la derecha.
function UI.Toggle(parent, title, desc, get, set)
  local r = CreateFrame("Frame", nil, parent)
  r:SetHeight(desc and 38 or 26)
  r.switch = UI.Switch(r, get(), function(on) set(on) end)
  r.switch:SetPoint("TOPRIGHT", 0, -2)
  r.title = UI.Text(r, 12, C.text)
  r.title:SetPoint("TOPLEFT", 0, -3); r.title:SetPoint("RIGHT", r.switch, "LEFT", -10, 0)
  r.title:SetText(title)
  if desc then
    r.desc = UI.Text(r, 10, C.dim)
    r.desc:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3); r.desc:SetPoint("RIGHT", r.switch, "LEFT", -10, 0)
    r.desc:SetText(desc)
  end
  function r:Refresh() self.switch:SetChecked(get()) end
  return r
end

-------------------------------------------------------------------------------
-- Deslizador
-------------------------------------------------------------------------------
function UI.Slider(parent, w, min, max, step, value, onChange, fmt)
  local s = CreateFrame("Slider", nil, parent)
  s:SetSize(w or 160, 16)
  s:SetOrientation("HORIZONTAL")
  s:SetMinMaxValues(min, max)
  s:SetValueStep(step or 1)
  s.track = UI.Tex(s, "BACKGROUND", { 0.15, 0.17, 0.21 }); s.track:SetPoint("LEFT"); s.track:SetPoint("RIGHT"); s.track:SetHeight(4)
  s.fill = UI.Tex(s, "ARTWORK", C.accent); s.fill:SetPoint("LEFT"); s.fill:SetHeight(4)
  s:SetThumbTexture(M .. "Circle")
  local th = s:GetThumbTexture(); th:SetSize(14, 14); th:SetVertexColor(1, 1, 1)
  s.val = UI.Text(s, 11, C.accent); s.val:SetPoint("LEFT", s, "RIGHT", 10, 0)
  local function upd(self, v)
    local lo, hi = self:GetMinMaxValues()
    self.fill:SetWidth(math.max(1, (v - lo) / (hi - lo) * self:GetWidth()))
    self.val:SetText(fmt and fmt(v) or tostring(v))
  end
  s:SetScript("OnValueChanged", function(self, v)
    v = math.floor(v / (step or 1) + 0.5) * (step or 1)
    upd(self, v)
    if onChange and not self.quiet then onChange(v) end
  end)
  s:EnableMouseWheel(true)
  s:SetScript("OnMouseWheel", function(self, d) self:SetValue(self:GetValue() + d * (step or 1)) end)
  s.quiet = true; s:SetValue(value or min); s.quiet = nil
  upd(s, value or min)
  return s
end

-------------------------------------------------------------------------------
-- Casilla de texto
-------------------------------------------------------------------------------
function UI.Edit(parent, w, h, hint)
  local e = CreateFrame("EditBox", nil, parent)
  e:SetSize(w or 200, h or 24)
  e:SetAutoFocus(false)
  e:SetFont(UI.FONT, 11, "")
  e:SetTextColor(C.text[1], C.text[2], C.text[3])
  e:SetTextInsets(8, 8, 0, 0)
  e.bg = UI.Tex(e, "BACKGROUND", C.input, 1); e.bg:SetAllPoints()
  e.edge = UI.Border(e, C.line)
  e.hint = UI.Text(e, 11, C.faint); e.hint:SetPoint("LEFT", 8, 0); e.hint:SetText(hint or "")
  local function upd(self) UI.Shown(self.hint, (self:GetText() or "") == "" and not self.focus) end
  e:SetScript("OnEditFocusGained", function(self) self.focus = true; self.edge:SetColor(C.accent); upd(self) end)
  e:SetScript("OnEditFocusLost", function(self) self.focus = nil; self.edge:SetColor(C.line); upd(self); if self.onCommit then self.onCommit(self) end end)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus(); if self.onEnter then self.onEnter(self) end end)
  e:SetScript("OnTextChanged", function(self, user) upd(self); if self.onChange then self.onChange(self, user) end end)
  upd(e)
  return e
end

--- Casilla con etiqueta encima. Devuelve la casilla (con .label).
function UI.Field(parent, label, w, hint)
  local e = UI.Edit(parent, w, 24, hint)
  e.label = UI.Label(parent, label)
  e.label:SetPoint("BOTTOMLEFT", e, "TOPLEFT", 1, 4)
  return e
end

-------------------------------------------------------------------------------
-- Desplazamiento
-------------------------------------------------------------------------------
function UI.Scroll(parent)
  local sf = CreateFrame("ScrollFrame", nil, parent)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(10, 10)
  sf:SetScrollChild(child)
  sf.child = child
  local bar = CreateFrame("Frame", nil, sf)
  bar:SetWidth(3)
  bar:SetPoint("TOPRIGHT", sf, "TOPRIGHT", 6, 0); bar:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", 6, 0)
  bar.th = UI.Tex(bar, "ARTWORK", C.lineHi, 1); bar.th:SetWidth(3)
  sf.bar = bar
  function sf:Update()
    local h, vh = child:GetHeight(), self:GetHeight()
    local max = math.max(0, h - vh)
    if self:GetVerticalScroll() > max then self:SetVerticalScroll(max) end
    if max <= 0 then bar:Hide() return end
    bar:Show()
    local th = math.max(20, vh * vh / h)
    bar.th:SetHeight(th); bar.th:ClearAllPoints()
    bar.th:SetPoint("TOP", bar, "TOP", 0, -(vh - th) * (self:GetVerticalScroll() / max))
  end
  function sf:SetContentHeight(h) child:SetHeight(math.max(1, h)); self:Update() end
  function sf:ScrollTo(y)
    local max = math.max(0, child:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.min(max, math.max(0, y))); self:Update()
  end
  sf:EnableMouseWheel(true)
  sf:SetScript("OnMouseWheel", function(self, d) self:ScrollTo(self:GetVerticalScroll() - d * 44) end)
  sf:SetScript("OnSizeChanged", function(self, w) child:SetWidth(w); self:Update() end)
  return sf, child
end

-------------------------------------------------------------------------------
-- Lista virtual: filas reutilizables sobre un desplazamiento.
--   list = UI.List(parent, rowH, buildRow(row), fillRow(row, data, i))
--   list:SetData(tabla)
-------------------------------------------------------------------------------
function UI.List(parent, rowH, buildRow, fillRow)
  local sf, child = UI.Scroll(parent)
  sf.rows, sf.data = {}, {}
  function sf:SetData(data)
    self.data = data or {}
    local y = 0
    for i, d in ipairs(self.data) do
      local r = self.rows[i]
      if not r then
        r = UI.Row(child, rowH)
        buildRow(r)
        self.rows[i] = r
      end
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT", child, "RIGHT", -2, 0)
      r.data, r.index = d, i
      fillRow(r, d, i)
      r:Show()
      y = y + rowH + 2
    end
    for i = #self.data + 1, #self.rows do self.rows[i]:Hide() end
    if self.empty then UI.Shown(self.empty, #self.data == 0) end
    self:SetContentHeight(y)
  end
  function sf:SetEmpty(text)
    self.empty = self.empty or UI.Text(self, 11, C.faint)
    self.empty:SetPoint("TOP", 0, -18); self.empty:SetText(text)
  end
  return sf
end

function UI.Row(parent, h)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(h or 30)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.bg = UI.Tex(r, "BACKGROUND", C.cardHi, 0.55); r.bg:SetAllPoints()
  r.hl = UI.Tex(r, "BORDER", { 1, 1, 1 }, 0.05); r.hl:SetAllPoints(); r.hl:Hide()
  r.bar = UI.Tex(r, "ARTWORK", C.accent); r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT"); r.bar:SetWidth(2); r.bar:Hide()
  function r:SetSelected(on)
    self.selected = on
    UI.Shown(self.bar, on)
    if on then self.bg:SetVertexColor(C.accent[1] * 0.25, C.accent[2] * 0.25, C.accent[3] * 0.25, 0.9)
    else self.bg:SetVertexColor(C.cardHi[1], C.cardHi[2], C.cardHi[3], 0.55) end
  end
  r:SetScript("OnEnter", function(self) self.hl:Show(); if self.onEnter then self:onEnter() end end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
  return r
end

-------------------------------------------------------------------------------
-- Píldora de estado ("chip")
-------------------------------------------------------------------------------
function UI.Chip(parent, text, color)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(18)
  f.bg = UI.Tex(f, "BACKGROUND"); f.bg:SetAllPoints()
  f.dot = f:CreateTexture(nil, "ARTWORK"); f.dot:SetTexture(M .. "Circle"); f.dot:SetSize(6, 6); f.dot:SetPoint("LEFT", 7, 0)
  f.text = UI.Text(f, 10, C.text); f.text:SetPoint("LEFT", f.dot, "RIGHT", 5, 0)
  function f:Set(t, c)
    c = c or C.dim
    self.text:SetText(t or "")
    self.bg:SetVertexColor(c[1] * 0.18, c[2] * 0.18, c[3] * 0.18, 0.95)
    self.dot:SetVertexColor(c[1], c[2], c[3])
    self:SetWidth(self.text:GetStringWidth() + 24)
  end
  f:Set(text, color)
  return f
end

--- Ayuda al pasar el ratón.
function UI.Tip(frame, title, ...)
  local lines = { ... }
  frame:EnableMouse(true)
  frame:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(title, C.accent[1], C.accent[2], C.accent[3])
    for _, l in ipairs(lines) do GameTooltip:AddLine(l, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

function UI.ClassRGB(class)
  local c = class and RAID_CLASS_COLORS[class]
  if c then return c.r, c.g, c.b end
  return C.accent[1], C.accent[2], C.accent[3]
end

function UI.Clock(s)
  s = math.max(0, math.floor((s or 0) + 0.5))
  if s >= 3600 then return ("%d:%02d:%02d"):format(math.floor(s / 3600), math.floor(s / 60) % 60, s % 60) end
  if s >= 60 then return ("%d:%02d"):format(math.floor(s / 60), s % 60) end
  return s .. "s"
end

function UI.Ago(t)
  local d = time() - (t or time())
  if d < 60 then return "ahora" end
  if d < 3600 then return ("hace %d min"):format(d / 60) end
  if d < 86400 then return ("hace %d h"):format(d / 3600) end
  return date("%d/%m %H:%M", t)
end
