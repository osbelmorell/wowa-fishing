-- WoWA Fishing: the Setup window (/wfish setup). Every fishing setting lives here (D-249 rule, kept for the stand-alone
-- addon, D-354; the window is a copy of WoWA Raid's, D-351). A feature registers
--   ns.RegisterSettings({ title = "...", items = { item, ... } }) where an item is
--   { kind = "toggle", key, label, tip, get = fn() -> bool, set = fn(bool) }
--   { kind = "step",   key, label, tip, get, set, values = { ... }, fmt = fn(value) -> text }
--   { kind = "button", label, tip, run = fn() -> message? }
--   { kind = "info",   lines = n, get = fn() -> text }
-- Register at load time; the window is built on first open.
-- APIs (docs/research.md): CreateFrame + PortraitFrameTemplate (H22), UICheckButtonTemplate (H22), UIPanelButtonTemplate,
--   ScrollFrame SetScrollChild / SetVerticalScroll / GetVerticalScrollRange (B34), GameTooltip (B41),
--   GameTooltip_AddNormalLine (H24), Frame:HookScript (H98), InCombatLockdown (B31).
local ADDON_NAME, ns = ...

local sections = {}
function ns.RegisterSettings(section)
  if type(section) == "table" and section.title and type(section.items) == "table" then
    sections[#sections + 1] = section
  end
end


local W = 620
local win, child, statusText
local rows = {}

local function setStatus(msg) if statusText then statusText:SetText(msg or "") end end

local function run(label, fn)
  local ok, err = pcall(fn)
  if not ok then
    ns.print(("|cffff4d40%s failed:|r %s"):format(label, tostring(err)))
    setStatus(("|cffff4d40%s failed.|r Details are in chat."):format(label))
  end
  return ok
end

local function refresh()
  if not win or not win:IsShown() then return end
  for _, r in ipairs(rows) do pcall(r.update) end
end
ns.SettingsRefresh = refresh

local function makeButton(parent, label, width, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  ns.Style.SkinButton(b)
  b:SetSize(width or 120, 22)
  b:SetText(label)
  b:SetScript("OnClick", function()
    if InCombatLockdown() then setStatus("|cffff4d40Can't do that in a fight.|r Try again when it ends."); return end
    run(label, onClick)
    refresh()
  end)
  return b
end

local function stepIndex(values, v)
  local best, bestD = 1, nil
  for i, x in ipairs(values) do
    if x == v then return i end
    if type(x) == "number" and type(v) == "number" then
      local d = math.abs(x - v)
      if not bestD or d < bestD then best, bestD = i, d end
    end
  end
  return best
end

local function tipOn(frame, title, tip)
  frame:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    if tip then GameTooltip_AddNormalLine(GameTooltip, tip) end
    GameTooltip:Show()
  end)
  frame:HookScript("OnLeave", function() GameTooltip_Hide() end)
end

-- the window's own section: plain on/off switches of the addon itself
local function generalSection()
  return { title = "Windows", items = {
    { kind = "toggle", key = "locked", label = "Lock the card", get = function() return ns.IsLocked() end,
      set = function(v) ns.SetLocked(v) end, tip = "Pins the fishing card so it can't be dragged by accident. Same as /wfish lock." },
    { kind = "button", label = "Show closed windows again", run = function()
        return ("%d window(s) will show again on their next update."):format(ns.ReopenClosedWindows())
      end, tip = "Windows you closed with their X come back (each one on its next update)." },
    { kind = "button", label = "Reset window positions", run = function()
        if ns.db then ns.db.positions = nil end
        return "Window positions reset. Type /reload to apply."
      end, tip = "Puts the fishing card back in its first place after /reload." },
  } }
end

local function build()
  if win then return end
  win = CreateFrame("Frame", nil, UIParent, "PortraitFrameTemplate")
  ns.Style.SkinWindow(win)
  win:SetSize(W + 24, 400)
  win:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
  win:SetFrameStrata("HIGH")
  if win.SetTitle then win:SetTitle("WoWA Fishing setup") end
  ns.MakeMovable(win, "fishsetup")

  local sf = CreateFrame("ScrollFrame", nil, win)
  sf:SetPoint("TOPLEFT", win, "TOPLEFT", 12, -44)
  sf:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -16, 40)
  sf:EnableMouseWheel(true)
  sf:SetScript("OnMouseWheel", function(self, d)
    self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - d * 60)))
  end)
  child = CreateFrame("Frame", nil, sf)
  child:SetSize(W, 1)
  sf:SetScrollChild(child)
  ns.Style.ScrollBar(sf, win)

  statusText = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  statusText:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 16, 14)
  statusText:SetWidth(W - 20)
  statusText:SetJustifyH("LEFT")

  local COL_W = (W - 20) / 2
  local y = 0
  local heads = {}
  local all = {} -- Fishing first (the accordion opens the first section the first time), Windows last
  for _, s in ipairs(sections) do all[#all + 1] = s end
  all[#all + 1] = generalSection()
  for _, sec in ipairs(all) do
    local h = ns.Style.Header(child, W)
    h:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    if h.title then h.title:SetText(sec.title) end
    heads[#heads + 1] = { frame = h, key = sec.title }
    y = y + 34
    local n = 0
    for _, it in ipairs(sec.items) do
      if it.kind == "info" then
        y = y + math.ceil(n / 2) * 30
        n = 0
        local ht = (it.lines or 3) * 13 + 4
        local t = child:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t:SetPoint("TOPLEFT", child, "TOPLEFT", 12, -y)
        t:SetWidth(W - 24)
        t:SetHeight(ht)
        t:SetJustifyH("LEFT")
        t:SetJustifyV("TOP")
        t:SetWordWrap(true)
        rows[#rows + 1] = { update = function() t:SetText(it.get() or "") end }
        y = y + ht + 6
      else
        local col, rowN = n % 2, math.floor(n / 2)
        local x, ry = 8 + col * COL_W, y + rowN * 30
        n = n + 1
        if it.kind == "toggle" then
          local b = CreateFrame("CheckButton", nil, child, "UICheckButtonTemplate")
          ns.Style.SkinCheck(b)
          b:SetSize(26, 26)
          b:SetPoint("TOPLEFT", child, "TOPLEFT", x, -ry)
          b.Text:SetText(it.label)
          b.Text:SetFontObject("GameFontHighlight")
          b:SetScript("OnClick", function(self)
            local want = self:GetChecked() and true or false
            run(it.label, function() it.set(want) end)
            self:SetChecked(it.get() and true or false)
            setStatus(it.label .. (it.get() and ": on." or ": off."))
          end)
          tipOn(b, it.label, it.tip)
          rows[#rows + 1] = { update = function() b:SetChecked(it.get() and true or false) end }
        elseif it.kind == "step" then
          local f = CreateFrame("Frame", nil, child)
          f:SetSize(COL_W - 10, 26)
          f:SetPoint("TOPLEFT", child, "TOPLEFT", x + 4, -ry)
          f:EnableMouse(true)
          local label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
          label:SetPoint("LEFT", f, "LEFT", 0, 0)
          label:SetText(it.label)
          local fmt = it.fmt or tostring
          local plus = makeButton(f, "+", 24, function()
            local i = stepIndex(it.values, it.get())
            if i < #it.values then it.set(it.values[i + 1]) end
            setStatus(it.label .. ": " .. fmt(it.get()))
          end)
          plus:SetPoint("RIGHT", f, "RIGHT", 0, 0)
          local value = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
          value:SetPoint("RIGHT", plus, "LEFT", -4, 0)
          value:SetWidth(90)
          value:SetJustifyH("CENTER")
          local minus = makeButton(f, "-", 24, function()
            local i = stepIndex(it.values, it.get())
            if i > 1 then it.set(it.values[i - 1]) end
            setStatus(it.label .. ": " .. fmt(it.get()))
          end)
          minus:SetPoint("RIGHT", value, "LEFT", -4, 0)
          tipOn(f, it.label, it.tip)
          rows[#rows + 1] = { update = function() value:SetText(fmt(it.get())) end }
        elseif it.kind == "button" then
          local b = makeButton(child, it.label, COL_W - 30, function()
            local msg = it.run()
            if msg then setStatus(msg) end
          end)
          b:SetPoint("TOPLEFT", child, "TOPLEFT", x + 4, -ry - 2)
          tipOn(b, it.label, it.tip)
        end
      end
    end
    y = y + math.ceil(n / 2) * 30 + 12
  end
  child:SetHeight(y)
  -- every section folds; open / closed is remembered (the first one open the first time), as in WoW Assistant (D-277)
  ns.db.folds = ns.db.folds or {}
  ns.db.folds.setup = ns.db.folds.setup or {}
  ns.Style.Accordion(child, heads, y, ns.db.folds.setup)
end

function ns.SettingsOpen()
  build()
  win:Show()
  win:Raise()
  refresh()
end
function ns.SettingsToggle()
  if win and win:IsShown() then win:Hide() else ns.SettingsOpen() end
end

ns.RegisterCommand("setup", function() ns.SettingsToggle() end, "every WoWA Fishing setting")
