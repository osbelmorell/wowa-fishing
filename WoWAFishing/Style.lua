-- Style kit (D-275, user: "follow this look and feel"): the clean dark HUD look the user showed (charcoal panel, hairline
-- edges, square icon frames (D-339), slim bars with the name above). Pure drawing, no game data.
-- APIs: CreateLine / SetStartPoint / SetEndPoint / SetThickness / SetColorTexture (B43), SetBlendMode (B42),
-- StatusBar:GetStatusBarTexture (H87), SetTexCoord (B41).
local ADDON_NAME, ns = ...
local St = {}
ns.Style = St

St.BG = { 0.075, 0.075, 0.085, 0.93 }
St.EDGE = { 1, 1, 1, 0.16 }
St.GOLD = { 1, 0.82, 0.38 }
St.MUTED = { 0.62, 0.62, 0.66 }

local function line(f, layer, c, th)
  local l = f:CreateLine(nil, layer or "BORDER")
  l:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
  l:SetThickness(th or 1)
  return l
end
local function seg(f, c, p1, x1, y1, p2, x2, y2, layer)
  local l = line(f, layer, c)
  l:SetStartPoint(p1, f, x1, y1)
  l:SetEndPoint(p2, f, x2, y2)
  return l
end

-- Live look (D-339): Look.lua changes the panel opacity and high contrast for every panel already drawn, so the kit keeps
-- a list of the textures and lines that use the background and edge colours. St.ApplyLook repaints them.
local bgs, edgeLines, btnLines, backdrops = {}, {}, {}, {}
St.BG_ALPHA = 0.93 -- the panel alpha at 100% of the default; Setup > Look > Panel opacity replaces it
local function regBg(t, a) bgs[#bgs + 1] = { t, a }; return t end
local function regEdges(list, c)
  local into = (c == St.EDGE_BTN and btnLines) or (c == St.EDGE and edgeLines)
  if not into then return list end
  for _, l in ipairs(list) do into[#into + 1] = l end
  return list
end

-- dark slab on frame f (style v2, D-339): flat background, a light 1 px outline, a dark ring outside it and a short gold
-- tick on the top edge. Square corners (cut corners were the v1 look); `cut` is kept for old callers and ignored.
function St.Panel(f, cut)
  f.stBg = f:CreateTexture(nil, "BACKGROUND")
  f.stBg:SetAllPoints(f)
  f.stBg:SetColorTexture(St.BG[1], St.BG[2], St.BG[3], St.BG[4])
  regBg(f.stBg)
  local ring = { 0, 0, 0, 0.8 }
  seg(f, ring, "TOPLEFT", -1, 1, "TOPRIGHT", 1, 1)
  seg(f, ring, "TOPRIGHT", 1, 1, "BOTTOMRIGHT", 1, -1)
  seg(f, ring, "BOTTOMRIGHT", 1, -1, "BOTTOMLEFT", -1, -1)
  seg(f, ring, "BOTTOMLEFT", -1, -1, "TOPLEFT", -1, 1)
  local e = St.EDGE
  regEdges({
    seg(f, e, "TOPLEFT", 0, 0, "TOPRIGHT", 0, 0),
    seg(f, e, "TOPRIGHT", 0, 0, "BOTTOMRIGHT", 0, 0),
    seg(f, e, "BOTTOMRIGHT", 0, 0, "BOTTOMLEFT", 0, 0),
    seg(f, e, "BOTTOMLEFT", 0, 0, "TOPLEFT", 0, 0),
  }, e)
  local a = line(f, "ARTWORK", { St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.85 }, 2)
  a:SetStartPoint("TOPLEFT", f, 8, 0)
  a:SetEndPoint("TOPLEFT", f, 40, 0)
  return f
end

-- thin divider across f at y (from the top), inset x on both sides
function St.Rule(f, y, x)
  x = x or 8
  return seg(f, { 1, 1, 1, 0.1 }, "TOPLEFT", x, -y, "TOPRIGHT", -x, -y, "ARTWORK")
end

-- square icon frame (D-339, user picked frame A: "square pick is good"; was a diamond, D-275): a black outline, a 1 px
-- colour edge inside it, a dark fill and the icon. d:SetColor(r, g, b) tints the edge (severity). The name stays Diamond
-- so every caller keeps working; d.fill:SetSize(n, n) still makes a small centre core (taken / open / gold marks).
function St.Diamond(parent, size)
  local d = CreateFrame("Frame", nil, parent)
  d:SetSize(size, size)
  d.out = d:CreateTexture(nil, "BACKGROUND", nil, -2)
  d.out:SetAllPoints(d)
  d.out:SetColorTexture(0, 0, 0, 0.9)
  d.fill = d:CreateTexture(nil, "BACKGROUND")
  d.fill:SetPoint("CENTER")
  d.fill:SetSize(size - 4, size - 4)
  d.fill:SetColorTexture(0, 0, 0, 0.55)
  d.icon = d:CreateTexture(nil, "ARTWORK")
  d.icon:SetPoint("CENTER")
  d.icon:SetSize(size - 4, size - 4)
  d.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  d.edges = {
    seg(d, St.EDGE, "TOPLEFT", 1.5, -1.5, "TOPRIGHT", -1.5, -1.5, "OVERLAY"),
    seg(d, St.EDGE, "TOPRIGHT", -1.5, -1.5, "BOTTOMRIGHT", -1.5, 1.5, "OVERLAY"),
    seg(d, St.EDGE, "BOTTOMRIGHT", -1.5, 1.5, "BOTTOMLEFT", 1.5, 1.5, "OVERLAY"),
    seg(d, St.EDGE, "BOTTOMLEFT", 1.5, 1.5, "TOPLEFT", 1.5, -1.5, "OVERLAY"),
  }
  d.tip = d:CreateTexture(nil, "OVERLAY")
  d.tip:SetSize(3, 3)
  d.tip:SetPoint("CENTER", d, "TOP", 0, 0)
  d.tip:SetColorTexture(0.45, 0.85, 1, 1)
  d.tip:Hide()
  function d:SetColor(r, g, b, a)
    for _, l in ipairs(self.edges) do l:SetColorTexture(r, g, b, a or 1) end
  end
  return d
end
St.Square = St.Diamond

-- slim bar: a 5 px neon line with a soft halo and a bright tip; name above on the left, value above on the right
function St.SlimBar(parent, width, height)
  local s = CreateFrame("StatusBar", nil, parent)
  s:SetSize(width, height or 5)
  s:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  s.track = s:CreateTexture(nil, "BACKGROUND")
  s.track:SetAllPoints(s)
  s.track:SetColorTexture(1, 1, 1, 0.08)
  local fill = s:GetStatusBarTexture()
  s.halo = s:CreateTexture(nil, "BORDER")
  s.halo:SetPoint("TOPLEFT", fill, "TOPLEFT", -1, 3)
  s.halo:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 1, -3)
  s.halo:SetBlendMode("ADD")
  s.cap = s:CreateTexture(nil, "OVERLAY")
  s.cap:SetSize(2, (height or 5) + 4)
  s.cap:SetPoint("CENTER", fill, "RIGHT", 0, 0)
  s.cap:SetColorTexture(1, 1, 1, 0.9)
  s.name = s:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  s.name:SetPoint("BOTTOMLEFT", s, "TOPLEFT", 0, 3)
  s.name:SetPoint("RIGHT", s, "RIGHT", -52, 0)
  s.name:SetJustifyH("LEFT")
  s.name:SetWordWrap(false)
  s.value = s:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  s.value:SetPoint("BOTTOMRIGHT", s, "TOPRIGHT", 0, 3)
  s.value:SetJustifyH("RIGHT")
  function s:SetColor(r, g, b, a)
    self:SetStatusBarColor(r, g, b, a or 1)
    self.halo:SetColorTexture(r, g, b, 0.22)
  end
  return s
end

-- flat bar (style v2, D-341, as on the nameplates): a dark track so the missing part shows, a flat fill, a light 1 px
-- edge with a dark ring, optional notches (fractions 0-1, for example { 0.25, 0.5, 0.75 }). b:SetColor(r, g, b) colours the
-- fill; b.text (right) and b.name (left) sit inside the bar. Values go in with SetMinMaxValues / SetValue (StatusBar,
-- H64: hidden values may be passed straight in, never read).
function St.FlatBar(parent, width, height, notches)
  local b = CreateFrame("StatusBar", nil, parent)
  b:SetSize(width, height or 12)
  b:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  b.track = b:CreateTexture(nil, "BACKGROUND")
  b.track:SetAllPoints(b)
  b.track:SetColorTexture(0.04, 0.04, 0.05, 0.92)
  b.ring = St.Outline(b, { 0, 0, 0, 0.85 }, "BORDER")
  for _, l in ipairs(b.ring) do l:SetThickness(3) end
  b.edge = St.Outline(b, { 1, 1, 1, 0.22 }, "OVERLAY")
  b.notches = {}
  for _, n in ipairs(notches or {}) do
    local t = b:CreateTexture(nil, "OVERLAY")
    t:SetColorTexture(0, 0, 0, 0.6)
    t:SetSize(1, height or 12)
    t:SetPoint("LEFT", b, "LEFT", (width) * n, 0)
    b.notches[#b.notches + 1] = t
  end
  b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.name:SetPoint("LEFT", b, "LEFT", 4, 0)
  b.name:SetJustifyH("LEFT")
  b.name:SetWordWrap(false)
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.text:SetPoint("RIGHT", b, "RIGHT", -4, 0)
  b.text:SetJustifyH("RIGHT")
  function b:SetColor(r, g, bl, a) self:SetStatusBarColor(r, g, bl, a or 1) end
  return b
end

-- small text button that lights up gold on hover (used for the window's own Lock / Move toggle)
function St.TextButton(parent, text, onClick)
  local b = CreateFrame("Button", nil, parent)
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.label:SetPoint("CENTER")
  b.label:SetTextColor(St.MUTED[1], St.MUTED[2], St.MUTED[3])
  function b:SetLabel(t) self.label:SetText(t); self:SetSize(self.label:GetStringWidth() + 10, 16) end
  b:SetLabel(text)
  b:SetScript("OnEnter", function(self) self.label:SetTextColor(St.GOLD[1], St.GOLD[2], St.GOLD[3]) end)
  b:SetScript("OnLeave", function(self) self.label:SetTextColor(St.MUTED[1], St.MUTED[2], St.MUTED[3]) end)
  b:SetScript("OnClick", onClick)
  return b
end

-- The 8 text colours for |c codes (D-350, DESIGN.md 2): every colour code in wowa text is one of these (verify check 46).
-- Item names keep the game's quality colours; Leveling.lua keeps Blizzard's tracker colours (D-344).
St.HEX = {
  text = "|cffebebeb", muted = "|cff9e9ea8", off = "|cff75757a", gold = "|cffffd161",
  good = "|cff61e061", warning = "|cffffcc26", danger = "|cffff4d40", info = "|cff4d99ff",
}

-- St.ScrollBar(sf, parent, x) (D-350): a slim bar just right of ScrollFrame sf, made on sf's parent (no GetParent: H195).
-- 3 px track, 5 px thumb; thumb height = the share you see; grey at rest, gold on hover or drag; nothing when it all fits.
-- Drag the thumb (RegisterForDrag + OnDragStart / OnDragStop, B34 / B37; cursor = GetCursorPosition / GetEffectiveScale,
-- H24); each window's own mouse wheel keeps working. Kept in step on SetVerticalScroll and by a 0.1 s OnUpdate while
-- shown (it stops when the window is hidden, H214). Scroll sizes are plain layout numbers (GetVerticalScroll /
-- GetVerticalScrollRange / GetHeight, B34 / H195).
function St.ScrollBar(sf, parent, x)
  if not sf or not parent then return end
  if sf.stBar then return sf.stBar end
  local bar = CreateFrame("Frame", nil, parent)
  sf.stBar = bar
  bar:SetWidth(5)
  bar:SetPoint("TOPLEFT", sf, "TOPRIGHT", x or 4, 0)
  bar:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", x or 4, 0)
  local track = bar:CreateTexture(nil, "BACKGROUND")
  track:SetColorTexture(1, 1, 1, 0.08)
  track:SetPoint("TOP", bar, "TOP", 0, 0)
  track:SetPoint("BOTTOM", bar, "BOTTOM", 0, 0)
  track:SetWidth(3)
  local thumb = CreateFrame("Frame", nil, bar)
  thumb:SetWidth(5)
  thumb:SetHitRectInsets(-5, -5, 0, 0) -- a wider grab area than the 5 px you see (H195)
  thumb:EnableMouse(true)
  thumb:RegisterForDrag("LeftButton")
  local tex = thumb:CreateTexture(nil, "ARTWORK")
  tex:SetAllPoints(thumb)
  local hover, drag, th, room, range = false, nil, 0, 0, 0
  local function paint()
    if hover or drag then tex:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 1)
    else tex:SetColorTexture(1, 1, 1, 0.35) end
  end
  local function place()
    range = sf:GetVerticalScrollRange() or 0
    local h, view = bar:GetHeight() or 0, sf:GetHeight() or 0
    local show = range > 1 and h > 0
    track:SetShown(show)
    thumb:SetShown(show)
    if not show then return end
    th = math.max(16, h * view / (view + range))
    room = math.max(1, h - th)
    local at = math.min(1, math.max(0, (sf:GetVerticalScroll() or 0) / range))
    thumb:SetHeight(th)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOP", bar, "TOP", 0, -room * at)
  end
  local function cursorY()
    local _, y = GetCursorPosition()
    return (y or 0) / (bar:GetEffectiveScale() or 1)
  end
  local setScroll = sf.SetVerticalScroll
  sf.SetVerticalScroll = function(self, v) setScroll(self, v); place() end
  thumb:SetScript("OnEnter", function() hover = true; paint() end)
  thumb:SetScript("OnLeave", function() hover = false; paint() end)
  thumb:SetScript("OnDragStart", function() drag = { y = cursorY(), at = sf:GetVerticalScroll() or 0 }; paint() end)
  thumb:SetScript("OnDragStop", function() drag = nil; paint() end)
  local wait = 0
  bar:SetScript("OnUpdate", function(_, elapsed)
    if drag then
      local v = drag.at + (drag.y - cursorY()) * range / room
      sf:SetVerticalScroll(math.min(range, math.max(0, v)))
      return
    end
    wait = wait + elapsed
    if wait < 0.1 then return end
    wait = 0
    place()
  end)
  paint()
  place()
  return bar
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Global skin (D-276, user: "this should be applied to the whole wowa ui, this is a global update"). Blizzard template
-- art is faded out (SetAlpha 0: the templates may Show / re-texture their pieces, alpha stays) and the kit's look is drawn
-- on top. Template keys: H194 (PortraitFrameTemplate / ButtonFrameTemplate / InsetFrameTemplate / PanelTabButtonTemplate,
-- Ketho/wow-ui-source-forever SharedUIPanelTemplates.xml); Button / Frame API: H194 (SimpleButton / SimpleFrame /
-- SimpleRegion API docs). Texture regions are told apart from font strings by having SetTexture (no type query needed).
local function fade(r) if r and r.SetAlpha then r:SetAlpha(0) end end
local function fadeRegions(f)
  for _, r in ipairs({ f:GetRegions() }) do
    if r.SetTexture then r:SetAlpha(0) end
  end
end
local function fadeStates(b)
  for _, g in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
    if b[g] then fade(b[g](b)) end
  end
end
-- a 1 px edge round f as a list of lines (so a hover can recolour it); square corners since style v2 (D-339), C ignored
local function edges(f, C, c)
  return regEdges({
    seg(f, c, "TOPLEFT", 0, 0, "TOPRIGHT", 0, 0, "ARTWORK"),
    seg(f, c, "TOPRIGHT", 0, 0, "BOTTOMRIGHT", 0, 0, "ARTWORK"),
    seg(f, c, "BOTTOMRIGHT", 0, 0, "BOTTOMLEFT", 0, 0, "ARTWORK"),
    seg(f, c, "BOTTOMLEFT", 0, 0, "TOPLEFT", 0, 0, "ARTWORK"),
  }, c)
end
local function tint(list, r, g, b, a) for _, l in ipairs(list) do l:SetColorTexture(r, g, b, a) end end
St.EDGE_BTN = { 1, 1, 1, 0.22 }

-- a Blizzard red button (UIPanelButtonTemplate) -> dark plate, hairline edge, white text; gold edge + text on hover
function St.SkinButton(b)
  if not b or b.wowaSkin then return b end
  b.wowaSkin = true
  fadeRegions(b); fadeStates(b)
  b.stPlate = b:CreateTexture(nil, "BACKGROUND")
  b.stPlate:SetAllPoints(b)
  b.stPlate:SetColorTexture(1, 1, 1, 0.06)
  b.stEdges = edges(b, 5, St.EDGE_BTN)
  if b.SetNormalFontObject and GameFontHighlight then b:SetNormalFontObject(GameFontHighlight) end
  if b.SetHighlightFontObject and GameFontNormal then b:SetHighlightFontObject(GameFontNormal) end
  b:HookScript("OnEnter", function(self)
    tint(self.stEdges, St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.9); self.stPlate:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.1)
  end)
  b:HookScript("OnLeave", function(self)
    if self.wowaSel then St.SetSelected(self, true) return end -- a chosen button keeps its gold
    tint(self.stEdges, St.EDGE_BTN[1], St.EDGE_BTN[2], St.EDGE_BTN[3], St.EDGE_BTN[4]); self.stPlate:SetColorTexture(1, 1, 1, 0.06)
  end)
  b:HookScript("OnMouseDown", function(self) self.stPlate:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.22) end)
  b:HookScript("OnMouseUp", function(self) self.stPlate:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.1) end)
  return b
end

-- a red close button (UIPanelCloseButton) -> a thin X, grey, gold on hover (its click / right-click stay as they were)
function St.SkinClose(b)
  if not b or b.wowaSkin then return b end
  b.wowaSkin = true
  fadeRegions(b); fadeStates(b)
  local m = 5
  b.stX = { seg(b, St.MUTED, "TOPLEFT", m, -m, "BOTTOMRIGHT", -m, m, "OVERLAY"),
    seg(b, St.MUTED, "TOPRIGHT", -m, -m, "BOTTOMLEFT", m, m, "OVERLAY") }
  for _, l in ipairs(b.stX) do l:SetThickness(1.5) end
  b:HookScript("OnEnter", function(self) tint(self.stX, St.GOLD[1], St.GOLD[2], St.GOLD[3], 1) end)
  b:HookScript("OnLeave", function(self) tint(self.stX, St.MUTED[1], St.MUTED[2], St.MUTED[3], 1) end)
  return b
end

-- a Blizzard portrait window (ButtonFrameTemplate / PortraitFrameTemplate) -> the kit's panel; its inset gets a faint well
function St.SkinWindow(f)
  if not f or f.wowaSkin then return f end
  f.wowaSkin = true
  fade(f.NineSlice); fade(f.Bg); fade(f.TopTileStreaks); fade(f.PortraitContainer)
  -- drawn on a backing frame one level below the window, so the window's own BACKGROUND textures (panes, wells) stay on top
  local back = CreateFrame("Frame", nil, f)
  back:SetAllPoints(f)
  back:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
  St.Panel(back, 14)
  f.stBack = back
  if f.Inset then
    fade(f.Inset.Bg); fade(f.Inset.NineSlice)
    local well = CreateFrame("Frame", nil, back)
    well:SetAllPoints(f.Inset)
    well.tex = well:CreateTexture(nil, "BACKGROUND")
    well.tex:SetAllPoints(well)
    well.tex:SetColorTexture(1, 1, 1, 0.025)
    edges(well, 0, { 1, 1, 1, 0.08 })
    f.Inset.stWell = well
  end
  if f.TitleContainer and f.TitleContainer.TitleText then
    f.TitleContainer.TitleText:SetTextColor(St.GOLD[1], St.GOLD[2], St.GOLD[3])
  end
  St.SkinClose(f.CloseButton)
  return f
end

-- a BackdropTemplate frame -> flat charcoal backdrop + hairline + gold accent. Its own later SetBackdropColor /
-- SetBackdropBorderColor calls still apply (cards that turn red keep doing so); only the tooltip art is replaced.
local FLAT = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 }
function St.SkinBackdrop(f)
  if not f or f.wowaSkin or not f.SetBackdrop then return f end
  f.wowaSkin = true
  local orig, origColor, origBorder = f.SetBackdrop, f.SetBackdropColor, f.SetBackdropBorderColor
  f.stSetColor, f.stSetBorder = origColor, origBorder
  f.SetBackdrop = function(self, info)
    orig(self, info and FLAT or nil)
    if info then
      self.stDefault = true
      origColor(self, St.BG[1], St.BG[2], St.BG[3], St.BG[4])
      origBorder(self, St.EDGE[1], St.EDGE[2], St.EDGE[3], math.min(1, St.EDGE[4] * 1.9))
    end
  end
  -- a card's own colour (red alert, ...) keeps its hue; its alpha follows Setup > Look > Panel opacity (D-339)
  f.SetBackdropColor = function(self, r, g, b, a)
    self.stDefault = nil
    self.stCol = { r, g, b, a or 1 }
    origColor(self, r, g, b, math.min(1, (a or 1) * St.BG[4] / St.BG_ALPHA))
  end
  f:SetBackdrop(FLAT)
  backdrops[#backdrops + 1] = f
  -- style v2 slab (D-340): a dark ring just outside the light border, as on St.Panel
  local ring = { 0, 0, 0, 0.8 }
  seg(f, ring, "TOPLEFT", -1, 1, "TOPRIGHT", 1, 1, "BORDER")
  seg(f, ring, "TOPRIGHT", 1, 1, "BOTTOMRIGHT", 1, -1, "BORDER")
  seg(f, ring, "BOTTOMRIGHT", 1, -1, "BOTTOMLEFT", -1, -1, "BORDER")
  seg(f, ring, "BOTTOMLEFT", -1, -1, "TOPLEFT", -1, 1, "BORDER")
  local a = line(f, "OVERLAY", { St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.85 }, 2)
  a:SetStartPoint("TOPLEFT", f, 6, 0)
  a:SetEndPoint("TOPLEFT", f, 38, 0)
  return f
end

-- a 3 px colour stripe down the left side of a card (D-340): what kind of card it is (red = danger, gold = quest);
-- f.stEdge:SetColorTexture(r, g, b) recolours it later
function St.Edge(f, c)
  if not f.stEdge then
    f.stEdge = f:CreateTexture(nil, "ARTWORK")
    f.stEdge:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    f.stEdge:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    f.stEdge:SetWidth(3)
  end
  f.stEdge:SetColorTexture(c[1], c[2], c[3], 1)
  return f.stEdge
end

-- repaint every panel, card, tab and kit edge after Setup > Look changes (opacity 0.75-1, contrast on / off)
function St.ApplyLook(opacity, contrast)
  local o = opacity or St.BG_ALPHA
  if contrast then
    St.BG[1], St.BG[2], St.BG[3], St.BG[4] = 0, 0, 0, 1
    St.EDGE[4], St.EDGE_BTN[4] = 0.55, 0.6
  else
    St.BG[1], St.BG[2], St.BG[3], St.BG[4] = 0.075, 0.075, 0.085, o
    St.EDGE[4], St.EDGE_BTN[4] = 0.16, 0.22
  end
  for _, p in ipairs(bgs) do p[1]:SetColorTexture(St.BG[1], St.BG[2], St.BG[3], p[2] or St.BG[4]) end
  for _, l in ipairs(edgeLines) do l:SetColorTexture(St.EDGE[1], St.EDGE[2], St.EDGE[3], St.EDGE[4]) end
  for _, l in ipairs(btnLines) do l:SetColorTexture(St.EDGE_BTN[1], St.EDGE_BTN[2], St.EDGE_BTN[3], St.EDGE_BTN[4]) end
  for _, f in ipairs(backdrops) do
    if f.stDefault then
      f.stSetColor(f, St.BG[1], St.BG[2], St.BG[3], St.BG[4])
    elseif f.stCol then
      local c = f.stCol
      f.stSetColor(f, c[1], c[2], c[3], math.min(1, c[4] * St.BG[4] / St.BG_ALPHA))
    end
    f.stSetBorder(f, St.EDGE[1], St.EDGE[2], St.EDGE[3], math.min(1, St.EDGE[4] * 1.9))
  end
end

-- an edit box (InputBoxTemplate / SearchBoxTemplate) -> dark well with a hairline; gold edge while typing
function St.SkinEditBox(e)
  if not e or e.wowaSkin then return e end
  e.wowaSkin = true
  fadeRegions(e)
  e.stWell = e:CreateTexture(nil, "BACKGROUND")
  e.stWell:SetPoint("TOPLEFT", e, "TOPLEFT", -5, 0)
  e.stWell:SetPoint("BOTTOMRIGHT", e, "BOTTOMRIGHT", 0, 0)
  e.stWell:SetColorTexture(0, 0, 0, 0.45)
  e.stEdges = edges(e, 0, St.EDGE_BTN)
  e:HookScript("OnEditFocusGained", function(self) tint(self.stEdges, St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.9) end)
  e:HookScript("OnEditFocusLost", function(self) tint(self.stEdges, St.EDGE_BTN[1], St.EDGE_BTN[2], St.EDGE_BTN[3], St.EDGE_BTN[4]) end)
  return e
end

-- a check box (UICheckButtonTemplate, H22: SetChecked / GetChecked) -> a square: dark well, light edge, gold square when
-- ticked (style v2, D-342). The template art is faded; its label (.Text) stays. Clicks and SetChecked keep the square in step.
function St.SkinCheck(cb)
  if not cb or cb.wowaSkin then return cb end
  cb.wowaSkin = true
  fadeRegions(cb); fadeStates(cb)
  local box = CreateFrame("Frame", nil, cb)
  box:SetSize(14, 14)
  box:SetPoint("CENTER", cb, "CENTER", 0, 0)
  box.well = box:CreateTexture(nil, "BACKGROUND")
  box.well:SetAllPoints(box)
  box.well:SetColorTexture(0, 0, 0, 0.55)
  box.edges = edges(box, 0, St.EDGE_BTN)
  box.tick = box:CreateTexture(nil, "ARTWORK")
  box.tick:SetPoint("TOPLEFT", box, "TOPLEFT", 3, -3)
  box.tick:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -3, 3)
  box.tick:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 1)
  cb.stBox = box
  local function sync(self) self.stBox.tick:SetShown(self:GetChecked() and true or false) end
  local orig = cb.SetChecked
  cb.SetChecked = function(self, v) orig(self, v); sync(self) end
  cb:HookScript("OnClick", sync)
  cb:HookScript("OnEnter", function(self) tint(self.stBox.edges, St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.9) end)
  cb:HookScript("OnLeave", function(self) tint(self.stBox.edges, St.EDGE_BTN[1], St.EDGE_BTN[2], St.EDGE_BTN[3], St.EDGE_BTN[4]) end)
  sync(cb)
  return cb
end

-- a bottom tab (PanelTabButtonTemplate) -> dark plate; St.SelectTab marks the chosen one with a gold line + white text
function St.SkinTab(t)
  if not t or t.wowaSkin then return t end
  t.wowaSkin = true
  fadeRegions(t); fadeStates(t)
  t.stPlate = t:CreateTexture(nil, "BACKGROUND")
  t.stPlate:SetPoint("TOPLEFT", t, "TOPLEFT", 2, -4)
  t.stPlate:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", -2, 4)
  t.stPlate:SetColorTexture(St.BG[1], St.BG[2], St.BG[3], 0.95)
  regBg(t.stPlate, 0.95)
  t.stMark = t:CreateTexture(nil, "ARTWORK")
  t.stMark:SetPoint("BOTTOMLEFT", t.stPlate, "BOTTOMLEFT", 0, 0)
  t.stMark:SetPoint("BOTTOMRIGHT", t.stPlate, "BOTTOMRIGHT", 0, 0)
  t.stMark:SetHeight(2)
  t.stMark:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.95)
  t.stMark:Hide()
  t:HookScript("OnEnter", function(self) self.stPlate:SetColorTexture(0.16, 0.14, 0.1, 0.95) end)
  t:HookScript("OnLeave", function(self) self.stPlate:SetColorTexture(St.BG[1], St.BG[2], St.BG[3], 0.95) end)
  return t
end
function St.SelectTab(tabs, index)
  for i, t in ipairs(tabs or {}) do
    if t.stMark then t.stMark:SetShown(i == index) end
  end
end

-- Window locks (D-276) are gone in style v2 (D-339, mockup: "lock icons leave the title bars"): moving lives in Edit
-- layout (Look.lua) and Setup > Lock windows. These stay as no-ops so older callers keep working.
function St.RefreshLocks() end
function St.LockMark() end

-- a 1 px outline round f in colour c (Edit layout boxes and selection), as a list of lines
function St.Outline(f, c, layer)
  return {
    seg(f, c, "TOPLEFT", 0, 0, "TOPRIGHT", 0, 0, layer or "OVERLAY"),
    seg(f, c, "TOPRIGHT", 0, 0, "BOTTOMRIGHT", 0, 0, layer or "OVERLAY"),
    seg(f, c, "BOTTOMRIGHT", 0, 0, "BOTTOMLEFT", 0, 0, layer or "OVERLAY"),
    seg(f, c, "BOTTOMLEFT", 0, 0, "TOPLEFT", 0, 0, layer or "OVERLAY"),
  }
end
St.Tint = tint

-- corner brackets round f (selection, "look here"): 4 L shapes of len px, out px outside f, in colour c
function St.Brackets(f, c, len, out)
  len, out = len or 8, out or 3
  local b = {}
  for _, k in ipairs({ { "TOPLEFT", -1, 1 }, { "TOPRIGHT", 1, 1 }, { "BOTTOMLEFT", -1, -1 }, { "BOTTOMRIGHT", 1, -1 } }) do
    local p, sx, sy = k[1], k[2], k[3]
    local x, y = sx * out, sy * out
    b[#b + 1] = seg(f, c, p, x, y, p, x - sx * len, y, "OVERLAY")
    b[#b + 1] = seg(f, c, p, x, y, p, x, y - sy * len, "OVERLAY")
  end
  for _, l in ipairs(b) do l:SetThickness(2) end
  return b
end

-- headline line (D-339, mockup "answer first"): the one thing to do now, white, with a 2 px gold bar on its left. Put it
-- right under a window's title. h:SetText(nil or "") hides it.
function St.Headline(parent, width)
  local h = CreateFrame("Frame", nil, parent)
  h:SetSize(width, 20)
  h.bar = h:CreateTexture(nil, "ARTWORK")
  h.bar:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 0)
  h.bar:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 0)
  h.bar:SetWidth(2)
  h.bar:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 1)
  h.text = h:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  h.text:SetPoint("LEFT", h, "LEFT", 8, 0)
  h.text:SetPoint("RIGHT", h, "RIGHT", 0, 0)
  h.text:SetJustifyH("LEFT")
  h.text:SetWordWrap(false)
  function h:SetText(t)
    self.text:SetText(t or "")
    self:SetShown(t ~= nil and t ~= "")
  end
  return h
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Accordion (D-277, user: "lets make every section an accordion, I have to scroll too much to get to the bottom").
-- St.Header(parent, width) = a clickable section header: diamond (gold = open), gold title, hairline under it.
function St.Header(parent, width)
  local h = CreateFrame("Button", nil, parent)
  h:SetSize(width, 26)
  h:EnableMouse(true)
  h.plate = h:CreateTexture(nil, "BACKGROUND")
  h.plate:SetAllPoints(h)
  h.plate:SetColorTexture(1, 1, 1, 0.045)
  h.rule = seg(h, { St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.35 }, "BOTTOMLEFT", 0, 0, "BOTTOMRIGHT", 0, 0, "ARTWORK")
  h.dia = St.Diamond(h, 14)
  h.dia:SetPoint("LEFT", h, "LEFT", 6, 0)
  h.dia.fill:SetSize(7, 7)
  h.title = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  h.title:SetPoint("LEFT", h, "LEFT", 26, 0)
  h.title:SetPoint("RIGHT", h, "RIGHT", -56, 0)
  h.title:SetJustifyH("LEFT")
  h.title:SetWordWrap(false)
  h.state = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  h.state:SetPoint("RIGHT", h, "RIGHT", -8, 0)
  h.state:SetTextColor(St.MUTED[1], St.MUTED[2], St.MUTED[3])
  function h:SetOpen(open)
    self.dia.fill:SetColorTexture(open and St.GOLD[1] or 0, open and St.GOLD[2] or 0, open and St.GOLD[3] or 0, open and 0.95 or 0.5)
    self.dia:SetColor(St.GOLD[1], St.GOLD[2], St.GOLD[3], open and 1 or 0.6)
    self.state:SetText(open and "hide" or "show")
  end
  h:SetScript("OnEnter", function(self) self.plate:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.1) end)
  h:SetScript("OnLeave", function(self) self.plate:SetColorTexture(1, 1, 1, 0.045) end)
  h:SetOpen(true)
  return h
end

-- St.Accordion(child, heads, total, store): folds a page that was laid out top to bottom at fixed offsets on `child`
-- (a scroll child). heads = { { frame = <header>, key = "..." } } in page order; each header is anchored to child by
-- one point. Everything else anchored to child (children and regions, APIs H194/H195: GetChildren, GetRegions,
-- GetNumPoints, GetPoint, SetParent) moves into its section's frame, so a closed section hides as one piece and the
-- sections below move up. Items anchored to an item of a section go with it. store[key] = open (true / false; nil =
-- open for the first section only). Returns acc with acc:Layout() and acc:SetAll(open).
function St.Accordion(child, heads, total, store, onLayout)
  local acc = { child = child, secs = {}, total = total, store = store }
  local cw = child:GetWidth()
  for i, h in ipairs(heads) do
    local p, _, rp, x, y = h.frame:GetPoint(1)
    local sec = CreateFrame("Frame", nil, child)
    sec:SetSize(cw, 1)
    acc.secs[i] = { head = h.frame, key = h.key, p = p, rp = rp, x = x or 0, y = -(y or 0), frame = sec,
      headH = h.frame:GetHeight() + 6 }
  end
  for i, S in ipairs(acc.secs) do S.endY = acc.secs[i + 1] and acc.secs[i + 1].y or total end
  local skip, owner, headOf = {}, {}, {}
  for _, S in ipairs(acc.secs) do skip[S.head] = true; skip[S.frame] = true; headOf[S.head] = S end
  local items = { child:GetChildren() }
  for _, r in ipairs({ child:GetRegions() }) do items[#items + 1] = r end
  local function points(it)
    local pts = {}
    for k = 1, it:GetNumPoints() do pts[k] = { it:GetPoint(k) } end
    return pts
  end
  -- pass 1: items anchored to child -> the section whose header is at or above them
  for _, it in ipairs(items) do
    if not skip[it] then
      local pts = points(it)
      local onChild = #pts > 0
      for _, pt in ipairs(pts) do if pt[2] ~= child then onChild = false end end
      if onChild then
        local iy = -(pts[1][5] or 0)
        local si
        for i, S in ipairs(acc.secs) do if iy >= S.y - 0.5 then si = i end end
        local S = si and acc.secs[si]
        if S then
          it:SetParent(S.frame)
          it:ClearAllPoints()
          for _, pt in ipairs(pts) do it:SetPoint(pt[1], S.frame, pt[3], pt[4] or 0, (pt[5] or 0) + S.y) end
          owner[it] = S
        end
      end
    end
  end
  -- pass 2: items anchored to a moved item follow it into its section
  local changed = true
  while changed do
    changed = false
    for _, it in ipairs(items) do
      if not skip[it] and not owner[it] then
        local pts = points(it)
        local rel = pts[1] and pts[1][2]
        local S = rel and (owner[rel] or headOf[rel]) -- anchored to a moved item, or to a section's header
        if S then it:SetParent(S.frame); owner[it] = S; changed = true end
      end
    end
  end
  local function isOpen(i, S)
    local v = acc.store[S.key]
    if v == nil then return i == 1 end
    return v
  end
  function acc:Layout()
    local shift = 0
    for i, S in ipairs(self.secs) do
      local open = isOpen(i, S)
      local top = S.y - shift
      S.head:ClearAllPoints(); S.head:SetPoint(S.p, child, S.rp, S.x, -top)
      S.frame:ClearAllPoints(); S.frame:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -top)
      S.frame:SetShown(open)
      if S.head.SetOpen then S.head:SetOpen(open) end
      if not open then shift = shift + math.max(0, S.endY - S.y - S.headH) end
    end
    child:SetHeight(math.max(1, self.total - shift))
    if onLayout then onLayout() end
  end
  function acc:SetAll(open)
    for _, S in ipairs(self.secs) do self.store[S.key] = open end
    self:Layout()
  end
  for i, S in ipairs(acc.secs) do
    S.head:EnableMouse(true)
    S.head:SetScript("OnMouseUp", function()
      acc.store[S.key] = not isOpen(i, S)
      acc:Layout()
    end)
  end
  acc:Layout()
  return acc
end

-- chosen state for a skinned button (its Blizzard highlight is faded, so LockHighlight shows nothing): gold edge + plate
function St.SetSelected(b, on)
  if not (b and b.stEdges) then return end
  b.wowaSel = on and true or nil
  if on then
    tint(b.stEdges, St.GOLD[1], St.GOLD[2], St.GOLD[3], 1); b.stPlate:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.16)
  else
    tint(b.stEdges, St.EDGE_BTN[1], St.EDGE_BTN[2], St.EDGE_BTN[3], St.EDGE_BTN[4]); b.stPlate:SetColorTexture(1, 1, 1, 0.06)
  end
end

-- inline icon for text (D-278): "|T<file>:16:16|t " (escape already used by Leveling.lua route rows, H196); "" without one
function St.IconText(icon, size)
  if not icon then return "" end
  size = size or 16
  return ("|T%s:%d:%d|t "):format(tostring(icon), size, size)
end

-- avatar (D-279, DESIGN.md: never a blank picture): a portrait texture when there is one (2:1, e.g. the game journal's boss
-- portrait), else a gold diamond with initials. St.SetAvatar(av, pic, initials) returns the width it now takes.
function St.Avatar(parent, size, picW, picH, font)
  local av = CreateFrame("Frame", nil, parent)
  av:SetSize(size, size)
  av.dia = St.Diamond(av, size)
  av.dia:SetPoint("TOPLEFT", av, "TOPLEFT", 0, 0)
  av.dia.icon:Hide()
  av.dia:SetColor(St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.85)
  av.dia.fill:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.12)
  av.ini = av:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
  av.ini:SetPoint("CENTER", av.dia, "CENTER", 0, 0)
  av.ini:SetTextColor(St.GOLD[1], St.GOLD[2], St.GOLD[3])
  av.pic = av:CreateTexture(nil, "ARTWORK")
  av.pic:SetSize(picW or size * 2, picH or size)
  av.pic:SetPoint("LEFT", av, "LEFT", 0, 0)
  av.pic:Hide()
  -- 3D headshot (D-280, H197): a PlayerModel showing the creature, zoomed to the head; a dark well behind it with the initials,
  -- so a model that does not load still shows who it is
  av.well = av:CreateTexture(nil, "BACKGROUND")
  av.well:SetSize(size, size)
  av.well:SetPoint("CENTER", av, "CENTER", 0, 0)
  av.well:SetColorTexture(0, 0, 0, 0.55)
  av.well:Hide()
  av.wellIni = av:CreateFontString(nil, "BORDER", font or "GameFontNormal")
  av.wellIni:SetPoint("CENTER", av, "CENTER", 0, 0)
  av.wellIni:SetTextColor(St.MUTED[1], St.MUTED[2], St.MUTED[3])
  av.wellIni:Hide()
  av.line = av:CreateTexture(nil, "OVERLAY")
  av.line:SetSize(size, 1)
  av.line:SetPoint("TOP", av.well, "BOTTOM", 0, 0)
  av.line:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 0.8)
  av.line:Hide()
  av.model = CreateFrame("PlayerModel", nil, av)
  av.model:SetSize(size, size)
  av.model:SetPoint("CENTER", av, "CENTER", 0, 0)
  av.model:Hide()
  -- D-296: load the creature again every time the model comes into view (window reopened, or back from a boss without a
  -- head): before, a hidden model kept its old creature ID, skipped the reload and showed an old or empty head
  av.model:SetScript("OnShow", function(m)
    if m.npc then
      pcall(m.SetCreature, m, m.npc)
      pcall(m.SetPortraitZoom, m, 0.7)
      pcall(m.SetRotation, m, 0, false)
    end
  end)
  return av
end
function St.SetAvatar(av, pic, ini, npc)
  -- order: a 3D headshot from a creature ID, else a portrait texture, else the initials diamond
  local useModel = npc ~= nil
  -- D-296: show the model before loading it (the OnShow above also reloads it each time it comes back into view)
  av.model:SetShown(useModel)
  if useModel and av.model.npc ~= npc then
    useModel = pcall(av.model.SetCreature, av.model, npc) -- H197: SetCreature(creatureID)
    if useModel then
      pcall(av.model.SetPortraitZoom, av.model, 0.7) -- Blizzard model frames zoom 0 .. 0.8 (H197)
      pcall(av.model.SetRotation, av.model, 0, false)
      av.model.npc = npc
    else
      av.model.npc = nil
    end
  end
  av.model:SetShown(useModel)
  av.well:SetShown(useModel); av.line:SetShown(useModel); av.wellIni:SetShown(useModel)
  av.wellIni:SetText(ini or "")
  local usePic = not useModel and pic ~= nil
  av.pic:SetShown(usePic)
  if usePic then av.pic:SetTexture(pic) end
  av.dia:SetShown(not useModel and not usePic)
  av.ini:SetShown(not useModel and not usePic)
  av.ini:SetText(ini or "")
  return usePic and av.pic:GetWidth() or av.dia:GetWidth()
end

-- chip (D-279): a short fact in a small plate ("2 tanks", "Enrage 4:00"); St.SetChip(ch, text, {r,g,b}) sizes it to the text
function St.Chip(parent)
  local ch = CreateFrame("Frame", nil, parent)
  ch:SetHeight(20)
  ch.plate = ch:CreateTexture(nil, "BACKGROUND")
  ch.plate:SetAllPoints(ch)
  ch.plate:SetColorTexture(1, 1, 1, 0.07)
  ch.text = ch:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ch.text:SetPoint("CENTER")
  return ch
end
function St.SetChip(ch, text, col)
  col = col or { 0.92, 0.92, 0.92 }
  ch.text:SetText(text)
  ch.text:SetTextColor(col[1], col[2], col[3])
  ch:SetWidth(ch.text:GetStringWidth() + 16)
end

-- a dropdown (user 2026-12-18: "lets make a dropdown"): a skinned button showing the current choice and a down arrow; a
-- click opens Blizzard's menu next to it (MenuUtil.CreateContextMenu / CreateTitle / CreateButton, H58). items() returns
-- { { text = "...", on = true when it is the current one, pick = function() end }, ... }. Without the menu API a click
-- picks the next item. Arrow: atlas Navigation-Tracked-Arrow turned to point down (SetAtlas B43, SetRotation H38).
function St.Dropdown(parent, width, title, items)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  ns.Style.SkinButton(b)
  b:SetSize(width, 24)
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  b.label:SetPoint("LEFT", b, "LEFT", 10, 0)
  b.label:SetPoint("RIGHT", b, "RIGHT", -26, 0)
  b.label:SetJustifyH("LEFT")
  b.label:SetWordWrap(false)
  b.arrow = b:CreateTexture(nil, "OVERLAY")
  b.arrow:SetPoint("RIGHT", b, "RIGHT", -8, 0)
  if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Navigation-Tracked-Arrow") then
    b.arrow:SetSize(12, 12)
    b.arrow:SetAtlas("Navigation-Tracked-Arrow")
    b.arrow:SetRotation(math.pi)
  else
    b.arrow:SetSize(8, 2)
    b.arrow:SetColorTexture(St.GOLD[1], St.GOLD[2], St.GOLD[3], 1)
  end
  b:SetScript("OnClick", function(self)
    local list = items() or {}
    if MenuUtil and MenuUtil.CreateContextMenu then
      MenuUtil.CreateContextMenu(self, function(_, root)
        if title then root:CreateTitle(title) end
        for _, it in ipairs(list) do root:CreateButton(it.text .. (it.on and " (shown)" or ""), it.pick) end
      end)
    elseif #list > 0 then
      local at = 1
      for i, it in ipairs(list) do if it.on then at = i end end
      list[at % #list + 1].pick()
    end
  end)
  function b:SetValue(text) self.label:SetText(text) end
  return b
end
