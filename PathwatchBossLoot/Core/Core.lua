--[[ Pathwatch Boss Loot - Core/Core.lua
     Núcleo propio: eventos, temporizadores, ajustes, carga de los datos (PathwatchBossLoot_Datos, bajo demanda),
     índices (por mapa, PNJ y objeto), dificultades, caché de objetos, lista de deseos, jefes muertos por bloqueo,
     caídas vistas y avisos. Ideas de YssBossLoot (Yssaril); código y arte propios.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local ADDON, ns = ...
local B = {}
ns.B = B
ns.P = B            -- el kit de interfaz usa ns.P
_G.PathwatchBossLoot = B

B.version = GetAddOnMetadata(ADDON, "Version") or "1.0.0"
B.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
B.player = UnitName("player")
B.ES = GetLocale() == "esES" or GetLocale() == "esMX"

function B:Print(...)
  local t = {}
  for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
  DEFAULT_CHAT_FRAME:AddMessage("|cff40dcc8Pathwatch Boss Loot|r: " .. table.concat(t, " "))
end
local function safe(fn, ...) local ok, err = pcall(fn, ...); if not ok then geterrorhandler()(err) end; return ok end
B.Safe = safe

-- eventos y mensajes internos
local ev = CreateFrame("Frame")
local handlers = {}
function B:On(event, fn) if not handlers[event] then handlers[event] = {}; ev:RegisterEvent(event) end; table.insert(handlers[event], fn) end
ev:SetScript("OnEvent", function(_, event, ...) for _, fn in ipairs(handlers[event]) do safe(fn, ...) end end)
local bus = {}
function B:Listen(m, fn) bus[m] = bus[m] or {}; table.insert(bus[m], fn) end
function B:Fire(m, ...) if bus[m] then for _, fn in ipairs(bus[m]) do safe(fn, ...) end end end

-- temporizadores
local timers = {}
local tf = CreateFrame("Frame"); tf:Hide()
tf:SetScript("OnUpdate", function(self)
  local now = GetTime()
  for i = #timers, 1, -1 do
    local x = timers[i]
    if x.dead then table.remove(timers, i)
    elseif now >= x.t then if x.every then x.t = now + x.every else table.remove(timers, i) end; safe(x.fn) end
  end
  if #timers == 0 then self:Hide() end
end)
function B:After(s, fn) local x = { t = GetTime() + (s or 0), fn = fn }; function x:Cancel() self.dead = true end; timers[#timers + 1] = x; tf:Show(); return x end
function B:Every(s, fn) local x = self:After(s, fn); x.every = s; return x end

-------------------------------------------------------------------------------
-- Ajustes
-------------------------------------------------------------------------------
B.DEFAULTS = {
  tooltip = true, tooltipMax = 4, tooltipSeen = true,
  map = { skulls = true, size = 44, model = true, icon = "logro", portal = true, labels = true, killed = true, wishMark = true },
  loot = { minQuality = 2, onlyUsable = false, showChance = true, slot = "", stat = "", armor = "", search = "" },
  alerts = { enterInstance = true, target = true, drop = true, sound = true },
  minimap = { hide = false, angle = 140 },
  win = { w = 1100, h = 700 },
  deseos = {},          -- [id] = { t, nota }
  vistos = {},          -- [id] = { n, ultimo }
  diffMemory = {},      -- [instancia] = última dificultad elegida
}
local function merge(d, s) for k, v in pairs(s) do if d[k] == nil then if type(v) == "table" then d[k] = {}; merge(d[k], v) else d[k] = v end elseif type(v) == "table" and type(d[k]) == "table" then merge(d[k], v) end end end
B:On("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  PathwatchBossLootDB = PathwatchBossLootDB or {}
  merge(PathwatchBossLootDB, B.DEFAULTS)
  B.db = PathwatchBossLootDB
  PathwatchBossLootChar = PathwatchBossLootChar or {}
  PathwatchBossLootChar.kills = PathwatchBossLootChar.kills or {}
  B.char = PathwatchBossLootChar
  B:Fire("LOADED")
end)
B:On("PLAYER_LOGIN", function()
  B.player = UnitName("player")
  B.class = select(2, UnitClass("player"))
  B:Fire("LOGIN")
  -- los datos se cargan un poco después de entrar (para el texto de ayuda de los objetos)
  B:After(4, function() if not InCombatLockdown() then B:Load() end end)
end)

-------------------------------------------------------------------------------
-- Datos
-------------------------------------------------------------------------------
B.inst, B.byWmap, B.byMap, B.byNpc, B.byItem, B.byId = {}, {}, {}, {}, {}, {}
function B:Load()
  if self.loaded then return true end
  if InCombatLockdown() then return false end
  local ok, why = LoadAddOn("PathwatchBossLoot_Datos")
  if not ok then self:Print("no se pudieron cargar los datos (" .. tostring(why) .. "). ¿Está activado «Pathwatch Boss Loot · Datos»?") return false end
  return self.loaded
end

function B:Name(t) if type(t) ~= "table" then return t or "?" end return (self.ES and t[2]) or t[1] or "?" end

function B:ParseLoot(s)
  local list = {}
  for id, ch in (s or ""):gmatch("(%d+):(%d+)") do list[#list + 1] = { id = tonumber(id), chance = tonumber(ch) / 100 } end
  return list
end

--- Lo llama PathwatchBossLoot_Datos al cargarse
function B:Datos(t)
  self.raw = t
  for _, i in ipairs(t.instancias) do
    i.nombreTxt = self:Name(i.nombre)
    table.insert(self.inst, i)
    self.byId[i.id] = i
    if i.mapaMundo then self.byWmap[i.mapaMundo] = i end
    if i.mapa then self.byMap[i.mapa] = self.byMap[i.mapa] or i end
    -- la «limpieza» (botín de los bichos) cuenta como un jefe más al final
    if i.basura then table.insert(i.jefes, { npc = 0, nombre = { "Trash", "Limpieza (bichos)" }, botin = i.basura, limpieza = true }) end
    for bi, b in ipairs(i.jefes) do
      b.nombreTxt = self:Name(b.nombre)
      b.inst, b.index = i, bi
      if b.npc and b.npc > 0 then self.byNpc[b.npc] = b end
      for _, n in ipairs(b.npcs or {}) do self.byNpc[n] = self.byNpc[n] or b end
      for d, s in pairs(b.botin or {}) do
        for id, ch in s:gmatch("(%d+):(%d+)") do
          id = tonumber(id)
          local l = self.byItem[id] or {}
          self.byItem[id] = l
          l[#l + 1] = { boss = b, diff = d, chance = tonumber(ch) / 100 }
        end
      end
    end
  end
  table.sort(self.inst, function(a, b) if a.exp ~= b.exp then return a.exp > b.exp end if a.tipo ~= b.tipo then return a.tipo == "banda" end return (a.niveles and a.niveles[1] or 0) > (b.niveles and b.niveles[1] or 0) end)
  self.loaded = true
  self:Fire("DATA")
end

-------------------------------------------------------------------------------
-- Dificultades
-------------------------------------------------------------------------------
function B:DiffNames(i)
  local d = i.dif or { 1 }
  local out = {}
  for _, x in ipairs(d) do
    local label
    if i.tipo == "mazmorra" then label = (x == 2) and "Heroico" or "Normal"
    elseif #d >= 4 then label = ({ "10 normal", "25 normal", "10 heroico", "25 heroico" })[x]
    elseif #d == 2 then label = (x == 2) and "25 jugadores" or "10 jugadores"
    else label = (i.jugadores and i.jugadores > 0) and (i.jugadores .. " jugadores") or "Normal" end
    out[#out + 1] = { x, label }
  end
  return out
end

--- Dificultad en la que estás (dentro) o la que tienes elegida (fuera)
function B:CurrentDiff(i)
  local name, kind, diff, _, _, dyn, isDyn = GetInstanceInfo()
  local d
  if kind == "raid" or kind == "party" then
    local here = self:InstanceHere()
    if here == i then
      if kind == "raid" and #(i.dif or {}) >= 4 then
        d = diff
        if isDyn and dyn == 1 and d <= 2 then d = d + 2 end
      elseif kind == "raid" then d = (diff == 2 or diff == 4) and 2 or 1
      else d = diff end
    end
  end
  if not d then
    if i.tipo == "mazmorra" then d = GetDungeonDifficulty() or 1
    elseif #(i.dif or {}) >= 4 then d = GetRaidDifficulty() or 1
    else local r = GetRaidDifficulty() or 1; d = (r == 2 or r == 4) and 2 or 1 end
  end
  local ok = false
  for _, x in ipairs(i.dif or { 1 }) do if x == d then ok = true end end
  return ok and d or (i.dif and i.dif[1] or 1)
end

--- Instancia en la que estás (por el mapa del juego)
function B:InstanceHere()
  if not self.loaded then return end
  local name, kind = GetInstanceInfo()
  if kind ~= "raid" and kind ~= "party" then return end
  for _, i in ipairs(self.inst) do if self:Name(i.nombre) == name or (i.nombre and i.nombre[1] == name) then return i end end
end

-------------------------------------------------------------------------------
-- Objetos: caché (consulta al servidor poco a poco, como hace falta en 3.3.5)
-------------------------------------------------------------------------------
local q, qset = {}, {}
local scan = CreateFrame("GameTooltip", "PathwatchBLScan", UIParent, "GameTooltipTemplate")
function B:Item(id, urgent)
  local name, link, quality, ilvl, req, class, sub, _, equip, tex = GetItemInfo(id)
  if not name and not qset[id] then qset[id] = true; if urgent then table.insert(q, 1, id) else q[#q + 1] = id end end
  return name, link, quality, ilvl, req, class, sub, equip, tex
end
B:Every(0.08, function()
  if #q == 0 or InCombatLockdown() then return end
  local id = table.remove(q, 1)
  qset[id] = nil
  if not GetItemInfo(id) then
    scan:SetOwner(UIParent, "ANCHOR_NONE"); scan:SetHyperlink("item:" .. id); scan:Hide()
    B:After(0.4, function() if GetItemInfo(id) then B:Fire("ITEM", id) end end)
  end
end)

-------------------------------------------------------------------------------
-- Lista de deseos y caídas vistas
-------------------------------------------------------------------------------
function B:IsWished(id) return self.db.deseos[id] ~= nil end
function B:ToggleWish(id)
  if self.db.deseos[id] then self.db.deseos[id] = nil else self.db.deseos[id] = { t = time() } end
  self:Fire("WISH", id)
end
function B:Seen(id) local v = self.db.vistos[id]; return v and v.n or 0 end

-------------------------------------------------------------------------------
-- Jefes muertos (por bloqueo) y caídas vistas
-------------------------------------------------------------------------------
local function lockKey(i, d) return i.id .. ":" .. d end
local function resetOf(i)
  for k = 1, GetNumSavedInstances() do
    local name, _, reset = GetSavedInstanceInfo(k)
    if name == B:Name(i.nombre) or name == i.nombre[1] then return time() + (reset or 0) end
  end
  return time() + 6 * 3600
end
function B:Killed(i, d, npc)
  local e = self.char.kills[lockKey(i, d)]
  if not e or time() > (e.reset or 0) then return false end
  return e.bosses[npc] and true or false
end
B.lastKill = nil
B:On("COMBAT_LOG_EVENT_UNFILTERED", function(_, sub, _, _, _, dstGUID, dstName)
  if sub ~= "UNIT_DIED" or not B.loaded then return end
  local kind = tonumber(dstGUID:sub(5, 5), 16)
  if not kind or (kind % 8 ~= 3 and kind % 8 ~= 5) then return end
  local npc = tonumber(dstGUID:sub(9, 12), 16)
  local b = npc and B.byNpc[npc]
  if not b then return end
  local i = b.inst
  local d = B:CurrentDiff(i)
  local key = lockKey(i, d)
  local e = B.char.kills[key]
  if not e or time() > (e.reset or 0) then e = { reset = resetOf(i), bosses = {} }; B.char.kills[key] = e end
  e.bosses[b.npc] = true
  B.lastKill = { boss = b, diff = d, t = GetTime() }
  B:Fire("KILL", b, d)
end)

-- botín que cae después de un jefe: se cuenta como visto (y avisa si es un deseo)
local function pat(f) return "^" .. f:gsub("([%(%)%.%%%+%-%*%?%[%^%$])", "%%%1"):gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)") .. "$" end
local P1, P2, P3, P4
B:Listen("LOADED", function()
  P1 = LOOT_ITEM and pat(LOOT_ITEM); P2 = LOOT_ITEM_MULTIPLE and pat(LOOT_ITEM_MULTIPLE)
  P3 = LOOT_ITEM_SELF and pat(LOOT_ITEM_SELF); P4 = LOOT_ITEM_SELF_MULTIPLE and pat(LOOT_ITEM_SELF_MULTIPLE)
end)
local counted = {}
B:On("CHAT_MSG_LOOT", function(msg)
  local who, link = nil, nil
  if P2 then who, link = msg:match(P2) end
  if not who and P1 then who, link = msg:match(P1) end
  if not who and P4 then link = msg:match(P4); who = link and B.player end
  if not who and P3 then link = msg:match(P3); who = link and B.player end
  local id = link and tonumber(link:match("item:(%d+)"))
  if not id then return end
  local lk = B.lastKill
  if lk and GetTime() - lk.t < 300 and B.byItem[id] then
    for _, s in ipairs(B.byItem[id]) do
      if s.boss == lk.boss then
        local key = id .. ":" .. lk.t .. ":" .. who
        if not counted[key] then
          counted[key] = true
          local v = B.db.vistos[id] or { n = 0 }
          v.n, v.ultimo = v.n + 1, time()
          B.db.vistos[id] = v
        end
      end
    end
  end
  if B:IsWished(id) then B:Fire("WISH_DROP", id, who, link) end
end)
B:On("LOOT_OPENED", function()
  for slot = 1, GetNumLootItems() do
    local l = GetLootSlotLink(slot)
    local id = l and tonumber(l:match("item:(%d+)"))
    if id and B:IsWished(id) then B:Fire("WISH_DROP", id, nil, l, true) end
  end
end)

-------------------------------------------------------------------------------
-- Órdenes
-------------------------------------------------------------------------------
B.slash, B.slashHelp = {}, {}
function B:Slash(words, desc, fn) for _, w in ipairs(words) do self.slash[w] = fn end; table.insert(self.slashHelp, { words[1], desc }) end
SLASH_PATHWATCHBL1 = "/pbl"
SLASH_PATHWATCHBL2 = "/pathwatchbossloot"
SLASH_PATHWATCHBL3 = "/diariobotin"
SlashCmdList.PATHWATCHBL = function(msg)
  msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local cmd, rest = msg:match("^(%S+)%s*(.*)$")
  cmd = cmd and cmd:lower()
  if not cmd then if B.Window then B.Window:Toggle() end return end
  if cmd == "ayuda" or cmd == "help" then
    B:Print("órdenes:")
    for _, h in ipairs(B.slashHelp) do DEFAULT_CHAT_FRAME:AddMessage("  |cff40dcc8/pbl " .. h[1] .. "|r  " .. h[2]) end
    return
  end
  local fn = B.slash[cmd]
  if fn then fn(rest) elseif B.Window then B.Window:Open(nil, nil, msg) end
end
BINDING_HEADER_PATHWATCHBL = "Pathwatch Boss Loot"
BINDING_NAME_PATHWATCHBL_TOGGLE = "Abrir o cerrar el diario de botín"
