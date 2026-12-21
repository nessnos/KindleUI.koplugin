-- kui_sleep_progress.lua — KindleUI
-- A progress bar on the sleep screen: one plain bar along an edge of the
-- screen showing how far you are in the book — no text, no numbers. Like
-- looking at a closed paper book: you only see where the bookmark is.
--
-- Works with any of KOReader's sleep screens (cover, image, blank…): the
-- bar is painted on top of whatever the screensaver shows.
--
-- Settings (Style → Sleep Screen Progress):
--   on/off, position (bottom, top, left, right), thickness, distance from
--   the edge, colour, and an optional faint track for the unread part.
--
-- Progress: the open book (current page) when the device sleeps in the
-- reader; otherwise the last book read (its saved progress).
--
-- The bar keeps its chosen color in dark mode too.

local Blitbuffer = require("ffi/blitbuffer")
local Device     = require("device")
local Screen     = Device.screen
local _          = require("infra/sui_i18n").translate

local SUISettings = require("infra/sui_store")

local M = {}

local KEY = "kindleui_sleep_progress_"
local function get(k, def)
    local v = SUISettings:readSetting(KEY .. k)
    if v == nil then return def end
    return v
end
local function set(k, v) SUISettings:saveSetting(KEY .. k, v) end

M.THICK_DEF, M.THICK_MIN, M.THICK_MAX = 8, 2, 40
M.EDGE_DEF,  M.EDGE_MIN,  M.EDGE_MAX  = 0, 0, 120

function M.isEnabled()   return get("enabled", false) == true end
function M.position()    return get("position", "bottom") end
function M.thickness()   return math.max(M.THICK_MIN, math.min(M.THICK_MAX, tonumber(get("thickness", M.THICK_DEF)) or M.THICK_DEF)) end
function M.edgeDistance() return math.max(M.EDGE_MIN, math.min(M.EDGE_MAX, tonumber(get("edge", M.EDGE_DEF)) or M.EDGE_DEF)) end
function M.colourId()    return get("colour", "black") end
function M.showTrack()   return get("track", false) == true end

-- Colors: grey ones for black-and-white screens; the others show in
-- colour on colour screens and as their matching grey otherwise.
M.COLOURS = {
    { id = "black",     label = _("Black"),      rgb = { 0x00, 0x00, 0x00 } },
    { id = "dark_grey", label = _("Dark grey"),  rgb = { 0x55, 0x55, 0x55 } },
    { id = "grey",      label = _("Grey"),       rgb = { 0x99, 0x99, 0x99 } },
    { id = "white",     label = _("White"),      rgb = { 0xFF, 0xFF, 0xFF } },
    { id = "red",       label = _("Red"),        rgb = { 0xB0, 0x2A, 0x30 } },
    { id = "orange",    label = _("Orange"),     rgb = { 0xD9, 0x7A, 0x1E } },
    { id = "gold",      label = _("Gold"),       rgb = { 0xC9, 0xA2, 0x27 } },
    { id = "green",     label = _("Green"),      rgb = { 0x3C, 0x7A, 0x46 } },
    { id = "teal",      label = _("Teal"),       rgb = { 0x2F, 0x6F, 0x73 } },
    { id = "blue",      label = _("Blue"),       rgb = { 0x2E, 0x5C, 0x9E } },
    { id = "purple",    label = _("Purple"),     rgb = { 0x6B, 0x3F, 0x8C } },
    { id = "pink",      label = _("Pink"),       rgb = { 0xD0, 0x6C, 0x8F } },
}
local function colourById(id)
    for _i, c in ipairs(M.COLOURS) do if c.id == id then return c end end
    return M.COLOURS[1]
end

-- ---------------------------------------------------------------------------
-- Progress (0..1) or nil
-- ---------------------------------------------------------------------------
function M.currentProgress()
    local RUI = package.loaded["apps/reader/readerui"]
    local inst = RUI and RUI.instance
    if inst and inst.document then
        local ok, p = pcall(function()
            local total = inst.document:getPageCount()
            local page
            if inst.paging and inst.view and inst.view.state and inst.view.state.page then
                page = inst.view.state.page
            else
                page = inst.document:getCurrentPage()
            end
            if total and total > 0 and page then return page / total end
        end)
        if ok and p then return math.max(0, math.min(1, p)) end
        local ok2, pf = pcall(function() return inst.doc_settings:readSetting("percent_finished") end)
        if ok2 and tonumber(pf) then return math.max(0, math.min(1, tonumber(pf))) end
    end
    -- not in the reader: the last book read
    local RH = package.loaded["readhistory"]
    local fp = RH and RH.hist and RH.hist[1] and RH.hist[1].file
    if not fp then return nil end
    local ok, pf = pcall(function()
        local DocSettings = require("docsettings")
        if not DocSettings:hasSidecarFile(fp) then return nil end
        local ds = DocSettings:open(fp)
        local summary = ds:readSetting("summary")
        if type(summary) == "table" and summary.status == "complete" then return 1 end
        return ds:readSetting("percent_finished")
    end)
    if ok and tonumber(pf) then return math.max(0, math.min(1, tonumber(pf))) end
    return nil
end

-- ---------------------------------------------------------------------------
-- Painting
-- ---------------------------------------------------------------------------
local function paintColour(bb, rgb_c, x, y, w, h)
    if w <= 0 or h <= 0 then return end
    local r, g, b = rgb_c[1], rgb_c[2], rgb_c[3]
    -- Dark (night) mode inverts the whole screen: pre-invert so the bar
    -- keeps its chosen color in either mode.
    if Screen.night_mode then r, g, b = 255 - r, 255 - g, 255 - b end
    if Screen:isColorEnabled() and bb.paintRectRGB32 and bb:getType() == Blitbuffer.TYPE_BBRGB32 then
        bb:paintRectRGB32(x, y, w, h, Blitbuffer.ColorRGB32(r, g, b, 0xFF))
    else
        local lum = math.floor(0.299 * r + 0.587 * g + 0.114 * b + 0.5)
        bb:paintRect(x, y, w, h, Blitbuffer.Color8(lum))
    end
end

-- Paints the bar for screen area (x, y, w, h).
function M.paint(bb, x, y, w, h, progress)
    progress = progress or M.currentProgress()
    if not progress then return end
    local t = Screen:scaleBySize(M.thickness())
    local o = Screen:scaleBySize(M.edgeDistance())
    local col = colourById(M.colourId()).rgb
    local pos = M.position()
    local track = M.showTrack() and { math.floor((col[1] + 0xFF * 3) / 4), math.floor((col[2] + 0xFF * 3) / 4), math.floor((col[3] + 0xFF * 3) / 4) } or nil
    if pos == "top" or pos == "bottom" then
        local by = pos == "top" and (y + o) or (y + h - o - t)
        local fw = math.floor(w * progress + 0.5)
        if track then paintColour(bb, track, x + fw, by, w - fw, t) end
        paintColour(bb, col, x, by, fw, t)
    else
        -- left / right edge: filled from the top down
        local bx = pos == "left" and (x + o) or (x + w - o - t)
        local fh = math.floor(h * progress + 0.5)
        if track then paintColour(bb, track, bx, y + fh, t, h - fh) end
        paintColour(bb, col, bx, y, t, fh)
    end
end

-- ---------------------------------------------------------------------------
-- Hook: KOReader's ScreenSaverWidget
-- ---------------------------------------------------------------------------
function M.install()
    local ok, SSW = pcall(require, "ui/widget/screensaverwidget")
    if not ok or not SSW or SSW._kui_sleep_progress then return end
    SSW._kui_sleep_progress = true
    local orig_paint = SSW.paintTo
    SSW.paintTo = function(self, bb, x, y, ...)
        local r = { orig_paint(self, bb, x, y, ...) }
        if M.isEnabled() then
            pcall(function()
                local d = self.dimen
                local w = (d and d.w and d.w > 0) and d.w or Screen:getWidth()
                local h = (d and d.h and d.h > 0) and d.h or Screen:getHeight()
                M.paint(bb, x or 0, y or 0, w, h)
            end)
        end
        return unpack(r)
    end
end

-- ---------------------------------------------------------------------------
-- Menu (Style → Sleep Screen Progress)
-- ---------------------------------------------------------------------------
function M.makeMenuItems()
    local Config = require("infra/sui_config")
    local function radio(text, k, v, def)
        return {
            text = text, radio = true, keep_menu_open = true,
            checked_func = function() return get(k, def) == v end,
            callback = function() set(k, v) end,
        }
    end
    local positions = {
        radio(_("Bottom"), "position", "bottom", "bottom"),
        radio(_("Top"),    "position", "top",    "bottom"),
        radio(_("Left"),   "position", "left",   "bottom"),
        radio(_("Right"),  "position", "right",  "bottom"),
    }
    local colours = {}
    for _i, c in ipairs(M.COLOURS) do
        colours[#colours + 1] = radio(c.label, "colour", c.id, "black")
    end
    local labels = { bottom = _("Bottom"), top = _("Top"), left = _("Left"), right = _("Right") }
    local items = {
        {
            text = _("Show on the Sleep Screen"),
            help_text = _("A plain bar showing how far you are in the book — no text or numbers, like a closed paper book."),
            checked_func = function() return M.isEnabled() end,
            keep_menu_open = true,
            callback = function() set("enabled", not M.isEnabled()) end,
            separator = true,
        },
        {
            text_func = function() return string.format(_("Position: %s"), labels[M.position()] or M.position()) end,
            enabled_func = function() return M.isEnabled() end,
            sub_item_table = positions,
        },
        Config.makeStepperItem{
            text_func     = function() return _("Thickness") end,
            enabled_func  = function() return M.isEnabled() end,
            get           = function() return M.thickness() end,
            set           = function(v) set("thickness", v) end,
            title         = _("Thickness"),
            info          = _("How thick the bar is."),
            value_min     = M.THICK_MIN,
            value_max     = M.THICK_MAX,
            value_step    = 1,
            default_value = M.THICK_DEF,
            refresh       = function() end,
        },
        Config.makeStepperItem{
            text_func     = function() return _("Distance from Edge") end,
            enabled_func  = function() return M.isEnabled() end,
            get           = function() return M.edgeDistance() end,
            set           = function(v) set("edge", v) end,
            title         = _("Distance from Edge"),
            info          = _("Space between the bar and the edge of the screen. 0 = right at the edge."),
            value_min     = M.EDGE_MIN,
            value_max     = M.EDGE_MAX,
            value_step    = 2,
            default_value = M.EDGE_DEF,
            refresh       = function() end,
        },
        {
            text_func = function() return string.format(_("Color: %s"), colourById(M.colourId()).label) end,
            enabled_func = function() return M.isEnabled() end,
            sub_item_table = colours,
        },
        {
            text = _("Show the Unread Part Faintly"),
            enabled_func = function() return M.isEnabled() end,
            checked_func = function() return M.showTrack() end,
            keep_menu_open = true,
            callback = function() set("track", not M.showTrack()) end,
        },
    }
    -- steppers: greyed out while the bar is off
    for _i, it in ipairs(items) do
        if not it.enabled_func and not it.checked_func then
            it.enabled_func = function() return M.isEnabled() end
        end
    end
    return items
end

return M
