-- WoWA Fishing: core of the stand-alone one-key fishing addon (D-354, user 2026-12-25: "make this addon stand alone").
-- Gives Fishing.lua the small helpers WoW Assistant's core gave it (ns.db, ns.print, windows that move and close, a Setup
-- window, slash commands), so it runs with or without WoW Assistant. The first load copies the fishing settings WoW
-- Assistant had saved (WoWAssistantDB.fishing; ## OptionalDeps: WoWAssistant loads that file first when it is on, B17).
-- APIs (docs/research.md): CreateFrame / RegisterEvent, ADDON_LOADED (B11); SLASH_* / SlashCmdList, print (FrameXML
--   globals, as in WoWARaid\Gate.lua); InCombatLockdown (B31); UIPanelCloseButton (B35); Button:RegisterForClicks,
--   GameTooltip (B41); Frame:HookScript (H98); Frame:SetMovable / RegisterForDrag / StartMoving / StopMovingOrSizing /
--   SetClampedToScreen / SetToplevel (B34); GetPoint secret only when anchored to a secret frame (H18); issecretvalue (H9).

local ADDON_NAME, ns = ...

ns.VERSION = "1.0.0"
ns.SCHEMA_VERSION = 1

local function out(msg)
  print("|cffffd161WoWA Fishing|r: " .. tostring(msg))
end
ns.print = out

---------------------------------------------------------------------------
-- Windows: saved positions, drag to move, close button (same rules as WoW Assistant, D-014, D-019, D-274)
---------------------------------------------------------------------------
function ns.SavePosition(frame, key)
  local r = { pcall(frame.GetPoint, frame, 1) }
  local ok, point, relPoint, x, y = r[1], r[2], r[4], r[5], r[6]
  if not ok or not point then return end
  if issecretvalue and (issecretvalue(x) or issecretvalue(y)) then return end
  ns.db.positions = ns.db.positions or {}
  ns.db.positions[key] = { point = point, relPoint = relPoint, x = x, y = y }
end

function ns.RestorePosition(frame, key)
  local p = ns.db and ns.db.positions and ns.db.positions[key]
  if type(p) ~= "table" or not p.point then return end
  frame:ClearAllPoints()
  frame:SetPoint(p.point, UIParent, p.relPoint or p.point, p.x or 0, p.y or 0)
end

local lockListeners = {}
function ns.OnLockChanged(fn) lockListeners[#lockListeners + 1] = fn end
function ns.IsLocked() return ns.db and ns.db.locked and true or false end
function ns.SetLocked(on)
  if ns.db then
    if on then ns.db.locked = true else ns.db.locked = nil end
  end
  for _, fn in ipairs(lockListeners) do pcall(fn) end
end

function ns.MakeMovable(frame, key)
  frame:SetToplevel(true)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self)
    if ns.IsLocked() then return end
    self:StartMoving()
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    ns.SavePosition(self, key)
  end)
  ns.RestorePosition(frame, key)
end

local closedWindows = {}
local function closeTip(self)
  local o = self.wowaOpts
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddLine(o.name or "Close")
  GameTooltip:AddLine(o.onClose and "Click: close." or "Click: close. It comes back after /reload, or with /wfish setup > Show closed windows again.", 1, 1, 1, true)
  if o.turnOff then
    GameTooltip:AddLine("Right-click: turn " .. (o.name or "it") .. " off. Turn it back on with /wfish.", 1, 0.82, 0, true)
  end
  GameTooltip:Show()
end

function ns.AddCloseButton(frame, opts)
  opts = opts or {}
  local b = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  ns.Style.SkinClose(b)
  local s = opts.size or 20
  b:SetSize(s, s)
  b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", opts.x or 2, opts.y or 2)
  b:SetFrameLevel(frame:GetFrameLevel() + 20)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.wowaOpts = opts
  if not opts.onClose then
    frame:HookScript("OnShow", function(self)
      if self.wowaClosed then self:Hide() end
    end)
    closedWindows[#closedWindows + 1] = frame
  end
  b:SetScript("OnClick", function(_, button)
    GameTooltip_Hide()
    if button == "RightButton" and opts.turnOff then
      opts.turnOff()
      frame:Hide()
    elseif opts.onClose then
      opts.onClose()
    else
      frame.wowaClosed = true
      frame:Hide()
    end
  end)
  b:SetScript("OnEnter", closeTip)
  b:SetScript("OnLeave", function() GameTooltip_Hide() end)
  frame.wowaClose = b
  return b
end

function ns.ReopenClosedWindows()
  local n = 0
  for _, f in ipairs(closedWindows) do
    if f.wowaClosed then n = n + 1; f.wowaClosed = nil end
  end
  return n
end

---------------------------------------------------------------------------
-- Saved data. Migration 0 -> 1: copy the fishing settings WoW Assistant saved (WoWAssistantDB.fishing, and the card's
-- place). Copy only: WoW Assistant's own file is left as it was. `prev` comes along too, so CVars a closed game left
-- changed are still given back at login (Fishing.lua).
---------------------------------------------------------------------------
local FROM_WOWA = { "key", "loudSplash", "autoLoot", "bobberIcon", "bgSound", "prev" } -- FROM_WOWA (fishing keys)

local function copyFromWoWA(db)
  local old = WoWAssistantDB
  if type(old) ~= "table" or type(old.fishing) ~= "table" then return 0 end
  local n = 0
  db.fishing = db.fishing or {}
  for _, k in ipairs(FROM_WOWA) do
    if old.fishing[k] ~= nil and db.fishing[k] == nil then db.fishing[k] = old.fishing[k]; n = n + 1 end
  end
  if type(old.positions) == "table" and type(old.positions.fishing) == "table" then
    db.positions = db.positions or {}
    db.positions.fishing = db.positions.fishing or old.positions.fishing
  end
  return n
end

local function initDB()
  if type(WoWAFishingDB) ~= "table" then WoWAFishingDB = {} end
  local db = WoWAFishingDB
  ns.db = db
  db.schemaVersion = db.schemaVersion or 0
  if db.schemaVersion < 1 then
    local n = copyFromWoWA(db)
    if n > 0 then out(("copied your fishing settings from WoW Assistant (%d saved items)."):format(n)) end
    db.schemaVersion = 1
  end
  db.loadCount = (db.loadCount or 0) + 1
  db.lastLoadedVersion = ns.VERSION
end

---------------------------------------------------------------------------
-- Slash commands: /wfish
---------------------------------------------------------------------------
local commands, helpLines = {}, {}
function ns.RegisterCommand(name, fn, help)
  commands[name] = fn
  if help then helpLines[#helpLines + 1] = ("  /wfish %s - %s"):format(name, help) end
end
ns.defaultCommand = nil -- Fishing.lua sets it: bare /wfish turns Fishing mode on / off

local function cmdHelp()
  out("commands:")
  out("  /wfish - Fishing mode on / off")
  for _, line in ipairs(helpLines) do out(line) end
  out("  /wfish help - this list")
end
ns.RegisterCommand("help", cmdHelp)
ns.RegisterCommand("lock", function()
  ns.SetLocked(not ns.IsLocked())
  out(ns.IsLocked() and "the fishing card is locked (it can't be dragged)." or "the fishing card is unlocked (drag to move).")
end, "lock / unlock the fishing card in place")

local function run(name, fn, arg)
  local ok, err = pcall(fn, arg or "")
  if not ok then out(name .. " failed: " .. tostring(err)) end
end

SLASH_WOWAFISHING1 = "/wfish"
SlashCmdList.WOWAFISHING = function(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
  cmd = (cmd or ""):lower()
  if cmd == "" then
    if ns.defaultCommand then run("fish", ns.defaultCommand, "") end
  elseif commands[cmd] then
    run(cmd, commands[cmd], rest)
  else
    cmdHelp()
  end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
    self:UnregisterEvent("ADDON_LOADED")
    initDB()
    out(("v%s loaded. /wfish = Fishing mode on / off, /wfish setup = settings."):format(ns.VERSION))
  end
end)
