-- module_also_reading.lua — KindleUI
-- Home screen module: the other books you're in the middle of.
--
-- Drawn like the Monthly TBR (engines/kui_list.lua): one row per book with
-- a small cover, the title, a thin progress bar with the percentage on the
-- right, and the author in grey. The book in Currently Reading is left
-- out (it already has its own card), unless you ask for it.
--
--   tap a book   → open it
--   hold a book  → the book menu (Settings → Long Press)
--   "All N  ›"   → every book in progress
--
-- Books come from KOReader's History, so a book counts as "in progress"
-- once it has been opened, isn't finished and isn't on hold.

local _  = require("infra/sui_i18n").translate
local N_ = require("infra/sui_i18n").ngettext

local Config      = require("infra/sui_config")
local SUISettings = require("infra/sui_store")
local KL          = require("engines/kui_list")

local M = {}

M.id          = "also_reading"
M.name        = _("Also Reading")
M.label       = _("Also Reading")
M.enabled_key = "also_reading_enabled"
M.default_on  = false
M.has_covers  = true

local SETTING_ROWS    = "also_reading_rows"
local SETTING_CURRENT = "also_reading_with_current"
local SETTING_SORT    = "also_reading_sort"
local ROWS_DEF, ROWS_MIN, ROWS_MAX = 3, 1, 10
local SCAN_MAX = 300

local function maxRows(pfx)
    local v = tonumber(SUISettings:readSetting(pfx .. SETTING_ROWS)) or ROWS_DEF
    return math.max(ROWS_MIN, math.min(ROWS_MAX, math.floor(v)))
end
local function withCurrent(pfx) return SUISettings:readSetting(pfx .. SETTING_CURRENT) == true end
local function sortMode(pfx) return SUISettings:readSetting(pfx .. SETTING_SORT) or "recent" end

-- ---------------------------------------------------------------------------
-- Data: in-progress books from the History, newest first. Scanned once
-- each time Home opens (the screen engine's open_generation).
-- ---------------------------------------------------------------------------
local _list, _gen, _time = nil, nil, 0

local function generation()
    local ok, SE = pcall(require, "engines/sui_screen_engine")
    return ok and SE and SE.open_generation or 0
end

function M.invalidate() _list = nil end

local function scan()
    local gen = generation()
    -- same Home opening, and fresh (a book may have been read meanwhile)
    if _list and _gen == gen and os.time() - _time < 30 then return _list end
    local out, seen = {}, {}
    local ok_rh, RH = pcall(require, "readhistory")
    local hist = ok_rh and RH and RH.hist or {}
    for i = 1, math.min(#hist, SCAN_MAX) do
        local fp = hist[i] and hist[i].file
        if fp and not seen[fp] then
            seen[fp] = true
            local status, pct = KL.bookStatus(fp)
            if status == "reading" and pct and pct > 0 and pct < 1 then
                out[#out + 1] = { fp = fp, pct = pct, order = #out + 1, time = hist[i].time }
            end
        end
    end
    _list, _gen, _time = out, gen, os.time()
    return out
end

-- The list shown for these settings (current book out, sorted).
local function books(ctx)
    local pfx = (ctx and ctx.pfx) or "simpleui_hs_"
    local cur = ctx and ctx.current_fp
    local keep_cur = withCurrent(pfx)
    local out = {}
    for _i, b in ipairs(scan()) do
        if keep_cur or b.fp ~= cur then out[#out + 1] = b end
    end
    local mode = sortMode(pfx)
    if mode == "most" then
        table.sort(out, function(a, b) if a.pct ~= b.pct then return a.pct > b.pct end return a.order < b.order end)
    elseif mode == "least" then
        table.sort(out, function(a, b) if a.pct ~= b.pct then return a.pct < b.pct end return a.order < b.order end)
    end
    return out
end

-- ---------------------------------------------------------------------------
-- Label row
-- ---------------------------------------------------------------------------
function M.label_sub_func(ctx)
    local n = #books(ctx)
    if n == 0 then return nil end
    return string.format(N_("%d more book in progress", "%d more books in progress", n), n)
end

-- ---------------------------------------------------------------------------
-- Widget
-- ---------------------------------------------------------------------------
local LIST = { covers = true, bars = true }

local function layout(ctx)
    local pfx = (ctx and ctx.pfx) or "simpleui_hs_"
    local all = books(ctx)
    local n = math.min(#all, maxRows(pfx))
    local footer
    if #all == 0 then
        footer = { left = _("Nothing else on the go — start something new!"), dim = true }
    elseif #all > n then
        footer = { right = string.format(_("All %d  ›"), #all) }
    end
    return all, n, footer
end

local function height(n, footer)
    return KL.listHeight(n, { covers = LIST.covers, bars = LIST.bars, footer = footer ~= nil })
end

function M.build(w, ctx)
    Config.applyLabelToggle(M, _("Also Reading"))
    local all, n, footer = layout(ctx)
    local rows = {}
    for i = 1, n do
        local b = all[i]
        local title, authors = KL.bookMeta(b.fp)
        rows[i] = { fp = b.fp, title = title, sub = authors, pct = b.pct, right = KL.fmtPct(b.pct) }
    end
    local h = height(n, footer)
    local lw = KL.ListWidget:new{ width = w, height = h, rows = rows,
        covers = LIST.covers, bars = LIST.bars, footer = footer }
    return KL.card(lw, w, h, {
        tap = function(hit)
            if not hit then return true end
            if hit.kind == "row" then
                KL.openRow(ctx, hit.row)
            elseif hit.kind == "footer_right" then
                local fps = {}
                for _i, b in ipairs(all) do fps[#fps + 1] = b.fp end
                KL.showBookMenu(_("In Progress"), fps, ctx)
            end
            return true
        end,
        hold = function(hit)
            return hit and hit.kind == "row" and KL.holdRow(ctx, M.id, hit.row)
        end,
    })
end

function M.getHeight(ctx)
    local _all, n, footer = layout(ctx)
    return height(n, footer)
end

function M.updateCovers(widget, _ctx)
    local lw = widget and (widget._kui_widget or widget)
    if lw and lw.coversDone then return lw:coversDone() end
    return true
end

function M.getMenuItems(ctx_menu)
    local pfx = ctx_menu.pfx
    local _lc = ctx_menu._
    local refresh = ctx_menu.refresh
    return {
        Config.makeStepperItem{
            text_func     = function() return _lc("Books Shown") end,
            get           = function() return maxRows(pfx) end,
            set           = function(v) SUISettings:saveSetting(pfx .. SETTING_ROWS, v) end,
            title         = _lc("Books Shown"),
            info          = _lc("How many books in progress the card shows. The rest are under \"All\"."),
            value_min     = ROWS_MIN,
            value_max     = ROWS_MAX,
            value_step    = 1,
            default_value = ROWS_DEF,
            refresh       = refresh,
        },
        Config.makeRadioSubmenuItem{
            text    = _lc("Order"),
            options = {
                { value = "recent", label = _lc("Last Opened") },
                { value = "most",   label = _lc("Nearly Finished First") },
                { value = "least",  label = _lc("Just Started First") },
            },
            get     = function() return sortMode(pfx) end,
            set     = function(v) SUISettings:saveSetting(pfx .. SETTING_SORT, v) end,
            refresh = refresh,
        },
        {
            text           = _lc("Include the Currently Reading Book"),
            checked_func   = function() return withCurrent(pfx) end,
            keep_menu_open = true,
            separator      = true,
            callback       = function()
                SUISettings:saveSetting(pfx .. SETTING_CURRENT, not withCurrent(pfx))
                refresh()
            end,
        },
        Config.makeCoverHoldModeItem{ mod_id = M.id, pfx = pfx, refresh = refresh, _lc = _lc },
        Config.makeLabelToggleItem(M.id, _("Also Reading"), refresh, _lc),
    }
end

return M
