-- module_discover.lua — KindleUI
-- Home screen module: unread books from your own library, a new handful
-- every day — for when you can't pick what to read next.
--
-- A cover row (or, under Layout, a Monthly TBR-style list) with each
-- book's title under its cover. ‹ › on the title row deal another
-- handful; the picks go back to today's each time Home opens.
--
-- Unread = never opened (no progress) and not marked finished. Picks are
-- stable through the day: the same books show up until tomorrow.

local _ = require("infra/sui_i18n").translate

local GridRenderer = require("engines/sui_book_grid")
local KL           = require("engines/kui_list")

local PICKS = 15   -- candidates kept (the row shows 4–5, the list a few)

-- ---------------------------------------------------------------------------
-- Picking
-- ---------------------------------------------------------------------------
local _offset, _offset_gen = 0, nil
local function currentOffset()
    local ok, SE = pcall(require, "engines/sui_screen_engine")
    local gen = ok and SE and SE.open_generation or 0
    if gen ~= _offset_gen then _offset_gen = gen; _offset = 0 end
    return _offset
end

local function dayNumber()
    local t = os.date("*t")
    return math.floor(os.time{ year = t.year, month = t.month, day = t.day, hour = 12 } / 86400)
end

-- Small seeded generator (Park–Miller), so a day's picks don't depend on
-- math.random's state.
local function rng(seed)
    local s = seed % 2147483647
    if s <= 0 then s = s + 2147483646 end
    return function(n)
        s = (s * 16807) % 2147483647
        return (s % n) + 1
    end
end

local _picks, _picks_key = nil, nil

local function picks()
    local LS = require("engines/sui_library_scan")
    local home = LS.resolveHomeDir()
    if not home then return {} end
    local files = LS.getFileList(home)
    local key = dayNumber() .. ":" .. currentOffset() .. ":" .. #files
    if _picks and _picks_key == key then return _picks end
    local order = {}
    for i = 1, #files do order[i] = files[i] end
    local rand = rng(dayNumber() * 31 + currentOffset() * 7919 + 17)
    local out = {}
    -- lazy Fisher–Yates: only shuffle as far as needed
    local n = #order
    for i = 1, n do
        local j = i - 1 + rand(n - i + 1)
        order[i], order[j] = order[j], order[i]
        local fp = order[i]
        local status, pct = KL.bookStatus(fp)
        if status == "new" and not (pct and pct > 0) then
            out[#out + 1] = fp
            if #out >= PICKS then break end
        end
        if i > 400 and #out == 0 then break end   -- everything read? stop looking
    end
    _picks, _picks_key = out, key
    return out
end

-- ---------------------------------------------------------------------------
-- Module
-- ---------------------------------------------------------------------------
local mod = GridRenderer.makeModule{
    id          = "discover",
    name        = _("Discover"),
    label       = _("Discover"),
    default_on  = false,
    max_items   = 5,
    cols_choice = true,
    getFileList = function(_ctx) return picks() end,

    -- the title under each cover (Progress → Text shows it)
    progress_style = { default = "text" },
    labelForItem   = function(bd) return bd and bd.title or "" end,
    badges         = { pages = "off", series = "off", new = "off" },

    list_layout     = { default = "covers", rows = 4 },
    list_new_label  = false,
    sub_label       = function(_ctx, _fps)
        if currentOffset() == 0 then return _("Unread books, picked for today") end
        return _("Another handful of unread books")
    end,

    reset = function() _picks, _picks_key = nil, nil end,
}

-- ‹ › on the title row: another handful
local NAV_SPAN = 10000
function mod.label_nav_func(ctx, screen)
    return {
        mod_id        = mod.id,
        page          = math.floor(NAV_SPAN / 2) + currentOffset(),
        npages        = NAV_SPAN,
        has_wallpaper = ctx and ctx.has_wallpaper,
        turnPageFn    = function(delta)
            _offset = currentOffset() + delta
            if ctx then ctx["_row_fps_" .. mod.id] = nil end
            if screen and screen._refreshImmediate then
                screen:_refreshImmediate(true)
            elseif ctx and ctx.refresh_fn then
                ctx.refresh_fn()
            end
        end,
    }
end
function mod.label_right_func() return "" end

return mod
