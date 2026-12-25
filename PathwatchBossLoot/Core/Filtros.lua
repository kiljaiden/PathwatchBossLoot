--[[ Pathwatch Boss Loot - Core/Filtros.lua
     Filtros del botín: ranura, tipo de armadura, estadística, «lo puedo usar» (armadura y armas de tu clase),
     calidad mínima y texto. Las opciones de cada desplegable salen de aquí. ]]
local _, ns = ...
local B = ns.B
local F = {}
B.Filters = F

F.SLOTS = {
  { "", "Todas las ranuras" }, { "INVTYPE_HEAD", "Cabeza" }, { "INVTYPE_NECK", "Cuello" }, { "INVTYPE_SHOULDER", "Hombros" },
  { "INVTYPE_CLOAK", "Espalda" }, { "INVTYPE_CHEST", "Pecho" }, { "INVTYPE_WRIST", "Muñecas" }, { "INVTYPE_HAND", "Manos" },
  { "INVTYPE_WAIST", "Cintura" }, { "INVTYPE_LEGS", "Piernas" }, { "INVTYPE_FEET", "Pies" }, { "INVTYPE_FINGER", "Anillo" },
  { "INVTYPE_TRINKET", "Abalorio" }, { "WEAPON", "Armas" }, { "INVTYPE_SHIELD", "Escudo" }, { "INVTYPE_HOLDABLE", "Sostener con la izquierda" },
  { "RANGED", "A distancia y reliquias" }, { "OTHER", "Otros (fichas, patrones...)" },
}
F.WEAPON = { INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true }
F.RANGED = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true, INVTYPE_RELIC = true }
F.ARMOR = { { "", "Toda armadura" }, { "Tela", "Tela" }, { "Cuero", "Cuero" }, { "Malla", "Malla" }, { "Placas", "Placas" } }
F.STATS = {
  { "", "Toda estadística" }, { "ITEM_MOD_STRENGTH_SHORT", "Fuerza" }, { "ITEM_MOD_AGILITY_SHORT", "Agilidad" },
  { "ITEM_MOD_INTELLECT_SHORT", "Intelecto" }, { "ITEM_MOD_SPIRIT_SHORT", "Espíritu" }, { "ITEM_MOD_STAMINA_SHORT", "Aguante" },
  { "ITEM_MOD_SPELL_POWER_SHORT", "Poder con hechizos" }, { "ITEM_MOD_ATTACK_POWER_SHORT", "Poder de ataque" },
  { "ITEM_MOD_HIT_RATING_SHORT", "Golpe" }, { "ITEM_MOD_CRIT_RATING_SHORT", "Crítico" }, { "ITEM_MOD_HASTE_RATING_SHORT", "Celeridad" },
  { "ITEM_MOD_EXPERTISE_RATING_SHORT", "Pericia" }, { "ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT", "Penetración de armadura" },
  { "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT", "Defensa" }, { "ITEM_MOD_DODGE_RATING_SHORT", "Esquivar" }, { "ITEM_MOD_PARRY_RATING_SHORT", "Parada" },
  { "ITEM_MOD_BLOCK_RATING_SHORT", "Bloqueo" }, { "ITEM_MOD_MANA_REGENERATION_SHORT", "Maná cada 5 s" },
}
F.QUALITY = { { 0, "Toda calidad" }, { 2, "|cff1eff00Verdes o más|r" }, { 3, "|cff0070ddAzules o más|r" }, { 4, "|cffa335eeÉpicas|r" } }

-- tipos de armadura (subclase del objeto en español e inglés) y qué puede llevar cada clase
local ARMOR_SUB = { ["Tela"] = "Tela", ["Cloth"] = "Tela", ["Cuero"] = "Cuero", ["Leather"] = "Cuero", ["Malla"] = "Malla", ["Mail"] = "Malla", ["Placas"] = "Placas", ["Plate"] = "Placas" }
local BEST = { WARRIOR = "Placas", PALADIN = "Placas", DEATHKNIGHT = "Placas", HUNTER = "Malla", SHAMAN = "Malla", ROGUE = "Cuero", DRUID = "Cuero", PRIEST = "Tela", MAGE = "Tela", WARLOCK = "Tela" }
local ORDER = { Tela = 1, Cuero = 2, Malla = 3, Placas = 4 }
F.ArmorType = function(sub) return ARMOR_SUB[sub or ""] end

--- ¿La puede usar tu clase? (armadura de su tipo o menor; las armas, por las habilidades que conoces)
function F:Usable(class, sub, equip)
  if not equip or equip == "" then return true end
  local a = ARMOR_SUB[sub or ""]
  if a and equip ~= "INVTYPE_CLOAK" then return ORDER[a] <= ORDER[BEST[B.class] or "Tela"] end
  if F.WEAPON[equip] or F.RANGED[equip] or equip == "INVTYPE_SHIELD" then
    if not sub or sub == "" then return true end
    -- si conoces la habilidad del arma (Hachas, Escudo...), la puedes usar
    for i = 1, GetNumSkillLines() do
      local name = GetSkillLineInfo(i)
      if name and (name == sub or sub:find(name, 1, true) or name:find(sub, 1, true)) then return true end
    end
    if sub:find("Diversos") or sub:find("Miscellaneous") or sub:find("Varias") then return true end
    return false
  end
  return true
end

--- ¿Pasa los filtros? f = { minQuality, onlyUsable, slot, stat, armor, search }
function F:Pass(id, f)
  local name, link, quality, ilvl, req, class, sub, equip = B:Item(id)
  if not name then return f.search == "" and f.slot == "" and f.stat == "" and f.armor == "" and not f.onlyUsable end
  if (quality or 0) < (f.minQuality or 0) then return false end
  if f.search and f.search ~= "" and not name:lower():find(f.search:lower(), 1, true) then return false end
  if f.slot and f.slot ~= "" then
    if f.slot == "WEAPON" then if not F.WEAPON[equip or ""] then return false end
    elseif f.slot == "RANGED" then if not F.RANGED[equip or ""] then return false end
    elseif f.slot == "OTHER" then if equip and equip ~= "" then return false end
    elseif equip ~= f.slot and not (f.slot == "INVTYPE_CHEST" and equip == "INVTYPE_ROBE") then return false end
  end
  if f.armor and f.armor ~= "" and ARMOR_SUB[sub or ""] ~= f.armor then return false end
  if f.stat and f.stat ~= "" then
    local stats = GetItemStats(link)
    if not stats or not stats[f.stat] then return false end
  end
  if f.onlyUsable and not F:Usable(class, sub, equip) then return false end
  return true
end
