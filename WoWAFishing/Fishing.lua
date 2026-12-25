-- WoWA Fishing: one-key fishing (D-349; its own addon since D-354, user 2026-12-25: "make this addon stand alone"). User goal
-- 2026-12-24: "press a button that will throw the line, pull the fish when it gets the bite and throw again".
-- One key, one press per action: while Fishing mode is on, your fishing key
--   - casts Fishing when your line is out of the water (a Blizzard secure button: your press casts, like an action bar);
--   - is Blizzard's Interact Key while the line is in the water, so the same key pulls your bobber at the splash.
-- Auto loot (Blizzard's own setting) takes the fish, the channel ends and the key is back to "cast".
-- NOTHING happens without your press: no timers that cast, no watching for the bite, no pull by itself
-- (a self-running loop is a bot: EULA 1.C.ii, research C3, CLAUDE.md rule 6). The bite is yours to see and hear;
-- "Loud splash" only turns sound effects up and music / ambience down while the mode is on.
-- Override bindings are not saved: your own key bindings come back the moment the mode is off. CVars we change are
-- saved first and given back when the mode goes off (or at the next login if the game closed while it was on).
-- APIs (docs/research.md): SetOverrideBindingClick / SetOverrideBinding / ClearOverrideBindings,
--   UNIT_SPELLCAST_CHANNEL_START / _STOP (payload never read), CVars autoLootDefault, SoftTargetIconGameObject / SoftTargetIconInteract (H130), Sound_EnableSoundWhenGameIsInBG (H227), Sound_SFXVolume,
--   Sound_MusicVolume, Sound_AmbienceVolume (H222); GetProfessions / GetProfessionInfo (H148);
--   C_SpellBook.GetSpellBookItemInfo, Enum.SpellBookSpellBank (H10); C_Spell.GetSpellName / GetSpellTexture (H15, H18);
--   SecureActionButtonTemplate type=spell by ID (H35), clicks both directions (H224); C_SpellBook.GetNumSpellBookSkillLines /
--   GetSpellBookSkillLineInfo, C_Spell.GetSpellInfo maxRange (H10); INTERACTTARGET, softTargetInteract,
--   Enum.SoftTargetEnableFlags, C_CVar.GetCVar / SetCVar (H130); LOOT_OPENED (H150); InCombatLockdown,
--   PLAYER_REGEN_ENABLED (B31); issecretvalue (H9)
local ADDON_NAME, ns = ...

local Fishing = {}
ns.Fishing = Fishing
Fishing.DEFAULTS = {
  on = false,          -- the mode itself; turned off again at every login
  key = "BUTTON4",     -- the one key
  loudSplash = true,   -- sound effects up, music / ambience down while fishing
  autoLoot = true,     -- Blizzard's Auto Loot on while fishing
  bobberIcon = true,   -- Blizzard's interact icon over the bobber while fishing
  bgSound = true,      -- sound keeps playing while the game is not the front window
}
local KEYS = { "BUTTON4", "BUTTON5", "BUTTON3", "`", "F", "Q", "MOUSEWHEELDOWN", "MOUSEWHEELUP" }
local KEY_TEXT = { BUTTON3 = "Mouse 3", BUTTON4 = "Mouse 4", BUTTON5 = "Mouse 5",
  MOUSEWHEELDOWN = "Wheel down", MOUSEWHEELUP = "Wheel up" }
local BUTTON_NAME = "WoWAFishingButton" -- a named button: SetOverrideBindingClick needs a name (D-349)

local function passOn(ok, ...)
  if ok then return ... end
end
local function safe(fn, ...)
  if type(fn) ~= "function" then return end
  return passOn(pcall(fn, ...))
end
local function isSecret(v)
  return issecretvalue and issecretvalue(v)
end
local function plain(v)
  if v ~= nil and not isSecret(v) then return v end
end

local function db()
  if not ns.db then return nil end
  ns.db.fishing = ns.db.fishing or {}
  return ns.db.fishing
end
local function opt(k)
  local d = db()
  local v = d and d[k]
  if v == nil then v = Fishing.DEFAULTS[k] end
  return v
end
local function setOpt(k, v)
  local d = db()
  if d then d[k] = v end
end
local function keyText(k)
  k = k or opt("key")
  return KEY_TEXT[k] or k
end

---------------------------------------------------------------------------
-- the Fishing spell, from your spellbook (no hard-coded ID)
-- Forever has TWO spells named "Fishing" (user 2026-12-25, 1.150.1: "/cast Fishing" opened the Fishing profession
-- window): the profession entry (GetProfessionInfo's spellOffset) opens the window; the line throw is another spellbook
-- spell with the same name. So: collect every spellbook spell with the profession's name, skip the profession entry,
-- prefer one with a range (the throw lands out in the water; C_Spell.GetSpellInfo maxRange, H10), cast it BY ID.
-- What was found is saved in fishing.spells (and /wfish spells prints it) so a miss can be read from disk.
---------------------------------------------------------------------------
local function fishingSpell()
  local _, _, _, fish = safe(GetProfessions)
  if not plain(fish) then return end
  local profName, _, rank, maxRank, numSpells, offset = safe(GetProfessionInfo, fish)
  profName, offset, numSpells = plain(profName), plain(offset), plain(numSpells)
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
  local window, found, seen = {}, {}, {}
  local function look(slot, fromProfession)
    local info = C_SpellBook and safe(C_SpellBook.GetSpellBookItemInfo, slot, bank)
    local id = info and plain(info.spellID)
    if not id or plain(info.isPassive) then return end
    local name = plain(safe(C_Spell.GetSpellName, id)) or plain(info.name)
    if fromProfession then
      window[id] = true
      profName = profName or name
    end
    if type(name) ~= "string" or name ~= profName or seen[id] then return end
    seen[id] = true
    local si = safe(C_Spell.GetSpellInfo, id)
    found[#found + 1] = { id = id, slot = slot, sub = plain(info.subName), range = si and plain(si.maxRange),
      profession = fromProfession or nil }
  end
  if type(offset) == "number" then
    for i = 1, math.max(1, type(numSpells) == "number" and numSpells or 1) do look(offset + i, true) end
  end
  if not profName then return end
  for line = 1, (C_SpellBook and safe(C_SpellBook.GetNumSpellBookSkillLines)) or 0 do
    local li = safe(C_SpellBook.GetSpellBookSkillLineInfo, line)
    local first, n = li and plain(li.itemIndexOffset), li and plain(li.numSpellBookItems)
    if type(first) == "number" and type(n) == "number" then
      for slot = first + 1, first + n do look(slot, false) end
    end
  end
  local pick
  for _, e in ipairs(found) do -- 1. not the profession entry, has a range
    if not window[e.id] and type(e.range) == "number" and e.range > 0 then pick = e; break end
  end
  if not pick then for _, e in ipairs(found) do if not window[e.id] then pick = e; break end end end -- 2. not the entry
  if not pick then -- 3. only the profession entry exists: use it if it has a range
    for _, e in ipairs(found) do if type(e.range) == "number" and e.range > 0 then pick = e; break end end
  end
  local d = db()
  if d then d.spells = found; d.spellPick = pick and pick.id or nil end
  if not pick then return nil, nil, plain(rank), plain(maxRank) end
  return profName, plain(safe(C_Spell.GetSpellTexture, pick.id)), plain(rank), plain(maxRank), pick.id
end

---------------------------------------------------------------------------
-- the secure button (your press casts) and the key swap
---------------------------------------------------------------------------
local owner = CreateFrame("Frame") -- owns the override bindings and listens to events
local button, card
local inWater = false   -- your line is in the water (a channel started after your cast)
local lastCast = 0      -- when the fishing key last cast
local lastStop = 0      -- when the line last came out of the water
local caught = 0        -- fish looted this session
local told = false      -- the "key works" line was printed this session
local pending = false   -- a change waits for the end of a fight

local function buildButton()
  if button or InCombatLockdown() then return end
  button = CreateFrame("Button", BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
  button:SetSize(32, 32)
  button:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
  -- Both directions, like Blizzard's own action buttons (ActionButton.lua:468): since Dragonflight a key bound to an
  -- addon button fires in the direction the "cast on key down" CVar says (H224). SecureActionButton_OnClick acts on
  -- only one of the two (SecureTemplates.lua:802-824), so one press = one cast. 1.149.0 had AnyUp + useOnKeyDown false:
  -- the key press never reached the button (user 2026-12-25: "pressing it and nothing").
  button:RegisterForClicks("AnyUp", "AnyDown")
  button:SetAttribute("type", "spell") -- by ID: CastSpellByID (SecureTemplates.lua:396-405, H35)
  button:SetAttribute("spell", nil)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetAllPoints(button)
  button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  button:HookScript("PostClick", function()
    lastCast = GetTime()
    if not told then told = true; ns.print("your key reached the cast button.") end -- one line per session, to check the key
  end)
  button:Hide()
end

local function setButtonSpell()
  if not button or InCombatLockdown() then return end
  local _, icon, _, _, id = fishingSpell()
  button:SetAttribute("spell", id and tostring(id) or nil)
  if icon then button.icon:SetTexture(icon) else button.icon:SetColorTexture(0.2, 0.2, 0.2, 1) end
  return id
end

local function applyBinding()
  if InCombatLockdown() then pending = true; return end
  pending = false
  safe(ClearOverrideBindings, owner)
  if not opt("on") then return end
  local key = opt("key")
  if inWater then
    safe(SetOverrideBinding, owner, true, key, "INTERACTTARGET") -- the same key pulls the bobber
  elseif button then
    safe(SetOverrideBindingClick, owner, true, key, BUTTON_NAME, "LeftButton") -- the key casts
  end
end

---------------------------------------------------------------------------
-- CVars while the mode is on: saved first, given back after
---------------------------------------------------------------------------
local ANY = (Enum and Enum.SoftTargetEnableFlags and Enum.SoftTargetEnableFlags.Any) or 3
local function wantedCVars()
  local t = {}
  local cur = safe(C_CVar.GetCVar, "softTargetInteract")
  if cur == "0" or cur == nil then t.softTargetInteract = tostring(ANY) end -- the Interact Key must reach the bobber
  if opt("autoLoot") then t.autoLootDefault = "1" end
  if opt("bobberIcon") then -- Blizzard's Interact Key Icons for objects: a marker over the bobber (H130)
    t.SoftTargetIconGameObject = "1"
    t.SoftTargetIconInteract = "1"
  end
  if opt("bgSound") then t.Sound_EnableSoundWhenGameIsInBG = "1" end -- Options > Audio "Sound in Background" (H227)
  if opt("loudSplash") then
    t.Sound_SFXVolume = "1"
    t.Sound_MusicVolume = "0"
    t.Sound_AmbienceVolume = "0"
  end
  return t
end

local function restoreCVars()
  local d = db()
  if not d or not d.prev then return end
  for name, rec in pairs(d.prev) do
    -- give it back only if it is still our value (you may have changed it yourself meanwhile)
    if safe(C_CVar.GetCVar, name) == rec.set and rec.old ~= "" then safe(C_CVar.SetCVar, name, rec.old) end
  end
  d.prev = nil
end

local function applyCVars()
  if InCombatLockdown() then pending = true; return end
  local d = db()
  if not d then return end
  restoreCVars()
  if not opt("on") then return end
  d.prev = {}
  for name, value in pairs(wantedCVars()) do
    local old = safe(C_CVar.GetCVar, name)
    if type(old) == "string" and old ~= value then
      d.prev[name] = { old = old, set = value }
      safe(C_CVar.SetCVar, name, value)
    end
  end
end

---------------------------------------------------------------------------
-- the card: "Fishing · Mouse 4 = cast" / "Mouse 4 = pull at the splash"
---------------------------------------------------------------------------
local function buildCard()
  if card then return end
  local St = ns.Style
  card = CreateFrame("Frame", "WoWAFishingCard", UIParent, "BackdropTemplate")
  ns.Style.SkinBackdrop(card) -- D-276
  card:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 } })
  card:SetSize(240, 56)
  card:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
  card:SetFrameStrata("MEDIUM")
  St.Edge(card, St.GOLD)
  ns.MakeMovable(card, "fishing")
  ns.AddCloseButton(card, { name = "Fishing card", size = 18, x = 0, y = 0, turnOff = function() Fishing.SetOn(false) end })
  card:EnableMouse(not ns.IsLocked())
  card.title = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 52, -11)
  card.title:SetPoint("RIGHT", card, "RIGHT", -24, 0)
  card.title:SetJustifyH("LEFT")
  card.line = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  card.line:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
  card.line:SetPoint("RIGHT", card, "RIGHT", -12, 0)
  card.line:SetJustifyH("LEFT")
  card.line:SetTextColor(St.MUTED[1], St.MUTED[2], St.MUTED[3])
  card:Hide()
end

local function placeButton()
  if not button or not card or InCombatLockdown() then return end
  button:ClearAllPoints()
  button:SetPoint("LEFT", card, "LEFT", 12, 0) -- the fishing icon on the card is the cast button too
end

local function refreshCard()
  if not opt("on") then if card then card:Hide() end return end
  buildCard()
  local _, _, rank, maxRank = fishingSpell()
  if inWater then
    card.title:SetText("|cffebebeb" .. keyText() .. "|r = pull at the splash")
  else
    card.title:SetText("|cffebebeb" .. keyText() .. "|r = cast")
  end
  local parts = { "Fishing" }
  if type(rank) == "number" and type(maxRank) == "number" then parts[#parts + 1] = ("skill %d/%d"):format(rank, maxRank) end
  parts[#parts + 1] = ("%d caught"):format(caught)
  card.line:SetText(table.concat(parts, " · "))
  card:Show()
end

---------------------------------------------------------------------------
-- on / off
---------------------------------------------------------------------------
function Fishing.IsOn() return opt("on") and true or false end

function Fishing.SetOn(on)
  if InCombatLockdown() then ns.print("can't change keys in a fight; try again after it."); return end
  setOpt("on", on and true or false)
  inWater = false
  if on then
    buildButton()
    if not setButtonSpell() then
      setOpt("on", false)
      ns.print("no Fishing spell to throw the line found in your spellbook (learn Fishing from a trainer). /wfish spells lists what was found.")
      return
    end
    buildCard()
    placeButton()
    button:Show()
  elseif button then
    button:Hide()
  end
  applyCVars()
  applyBinding()
  refreshCard()
  if on then
    ns.print(("Fishing mode on. %s casts; press %s again at the splash to pull. Auto loot takes the fish. /wfish = off.")
      :format(keyText(), keyText()))
  else
    ns.print("Fishing mode off. Your keys and sound settings are back.")
  end
end

local function safeRun(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then ns.print("error: " .. tostring(err)) end -- never a silent pcall (lessons)
end

owner:RegisterEvent("PLAYER_LOGIN")
owner:RegisterEvent("PLAYER_REGEN_ENABLED")
owner:RegisterEvent("LOOT_OPENED")
owner:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
owner:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
owner:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    -- the mode never survives a login; settings left changed by a closed game are given back
    setOpt("on", false)
    safeRun(restoreCVars)
    return
  end
  if not opt("on") then return end
  if event == "UNIT_SPELLCAST_CHANNEL_START" then
    -- only a channel that follows your fishing key (the payload's spell can be secret: never read, H222)
    if GetTime() - lastCast < 3 then
      inWater = true
      safeRun(applyBinding)
      safeRun(refreshCard)
    end
  elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
    if inWater then
      inWater = false
      lastStop = GetTime()
      safeRun(applyBinding)
      safeRun(refreshCard)
    end
  elseif event == "LOOT_OPENED" then
    if GetTime() - lastStop < 3 then caught = caught + 1; safeRun(refreshCard) end
  elseif event == "PLAYER_REGEN_ENABLED" then
    if pending then safeRun(applyCVars); safeRun(applyBinding) end
  end
end)

ns.OnLockChanged(function()
  if card then card:EnableMouse(not ns.IsLocked()) end
end)

ns.RegisterSettings({
  title = "Fishing",
  items = {
    { kind = "toggle", key = "on", label = "Fishing mode", get = Fishing.IsOn, set = Fishing.SetOn,
      tip = "One key for fishing: press it to cast, press it again at the splash to pull, auto loot takes the fish, press to cast again. One press = one action; nothing casts or pulls by itself. Off again at every login. /wfish" },
    { kind = "step", key = "key", label = "Fishing key", get = function() return opt("key") end,
      set = function(v)
        if InCombatLockdown() then ns.print("can't change keys in a fight."); return end
        setOpt("key", v); applyBinding(); refreshCard()
      end,
      values = KEYS, fmt = keyText,
      tip = "The one key. It only does fishing while Fishing mode is on; your normal binding comes back when it is off." },
    { kind = "toggle", key = "loudSplash", label = "Loud splash", get = function() return opt("loudSplash") end,
      set = function(v) setOpt("loudSplash", v and true or false); applyCVars() end,
      tip = "While fishing: sound effects to full, music and ambience off, so you hear the splash. Your volumes come back after." },
    { kind = "toggle", key = "autoLoot", label = "Auto loot", get = function() return opt("autoLoot") end,
      set = function(v) setOpt("autoLoot", v and true or false); applyCVars() end,
      tip = "While fishing: Blizzard's Auto Loot on, so the fish goes straight to your bags. Your setting comes back after." },
    { kind = "toggle", key = "bobberIcon", label = "Bobber marker", get = function() return opt("bobberIcon") end,
      set = function(v) setOpt("bobberIcon", v and true or false); applyCVars() end,
      tip = "While fishing: Blizzard's interact icon shows over your bobber, so you can find it fast and watch it for the dip. Your setting comes back after." },
    { kind = "toggle", key = "bgSound", label = "Sound in background", get = function() return opt("bgSound") end,
      set = function(v) setOpt("bgSound", v and true or false); applyCVars() end,
      tip = "While fishing: game sound keeps playing when another window is in front, so you still hear the splash. Your setting comes back after." },
  },
})

local function listSpells()
  fishingSpell()
  local d = db()
  local list = d and d.spells or {}
  if #list == 0 then ns.print("no spell named like your Fishing profession in your spellbook."); return end
  for _, e in ipairs(list) do
    ns.print(("spell %d (slot %d%s%s), range %s%s"):format(e.id, e.slot, e.sub and (", " .. e.sub) or "",
      e.profession and ", profession entry = window" or "", tostring(e.range or "?"),
      (d.spellPick == e.id) and "  <- the key casts this" or ""))
  end
end

local function fishCommand(arg)
  if arg == "on" then Fishing.SetOn(true)
  elseif arg == "off" then Fishing.SetOn(false)
  else Fishing.SetOn(not Fishing.IsOn()) end
  if ns.SettingsRefresh then ns.SettingsRefresh() end
end
ns.defaultCommand = fishCommand
ns.RegisterCommand("on", function() fishCommand("on") end, "Fishing mode on: your fishing key casts, then pulls at the splash; one press per action")
ns.RegisterCommand("off", function() fishCommand("off") end, "Fishing mode off: your own keys and sound settings come back")
ns.RegisterCommand("spells", listSpells, "which Fishing spell the key casts (and every one found)")
