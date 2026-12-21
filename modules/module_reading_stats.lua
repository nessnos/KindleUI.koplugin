-- module_reading_stats.lua — KindleUI
-- Reading Stats module: a row of soft rounded tiles (today, averages,
-- totals, streak), drawn like the Reading Heatmap.
--
-- KindleUI: one look — big bold numbers with grey captions split by thin
-- rules, under an "At a Glance" title, like the Monthly TBR (engines/
-- kui_list.lua's tiles). The card around it, if any, is the module's own
-- Frame / Background Opacity (Appearance), like every other module — the
-- old rounded "soft" tiles and their Tile Opacity are gone. Also holds the
-- library numbers (books, authors, series, free space), which used to be
-- the "Your Library" module.

local Blitbuffer      = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device          = require("device")
local Font            = require("ui/font")
local FrameContainer  = require("ui/widget/container/framecontainer")
local Geom            = require("ui/geometry")
local GestureRange    = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan  = require("ui/widget/horizontalspan")
local InputContainer  = require("ui/widget/container/inputcontainer")
local LineWidget      = require("ui/widget/linewidget")
local OverlapGroup    = require("ui/widget/overlapgroup")
local TextWidget      = require("ui/widget/textwidget")
local UIManager       = require("ui/uimanager")
local VerticalGroup   = require("ui/widget/verticalgroup")
local Widget          = require("ui/widget/widget")
local Screen          = Device.screen
local _ = require("infra/sui_i18n").translate
local N_ = require("infra/sui_i18n").ngettext
local Config          = require("infra/sui_config")

local UI      = require("infra/sui_core")
local SUISettings = require("infra/sui_store")
local SUIStyle    = require("features/sui_style")
local StreakFreeze = require("infra/sui_streak")
local KL           = require("engines/kui_list")
local LibStats     = require("engines/kui_library_stats")
local CLR_TEXT_SUB = UI.CLR_TEXT_SUB
local PAD     = UI.PAD
local MOD_GAP = UI.MOD_GAP
local LABEL_H = UI.LABEL_H


local _BASE_RS_CORNER_R = Screen:scaleBySize(12)
local _BASE_RS_GAP      = Screen:scaleBySize(12)
local _BASE_RS_CARD_H   = Screen:scaleBySize(96)
local _BASE_RS_VAL_FS   = SUIStyle.FS_TITLE     -- 22: stat value (large numeric)
local _BASE_RS_LBL_FS   = SUIStyle.FS_DETAIL    -- 15: stat label
local _BASE_RS_SEP_W    = Screen:scaleBySize(1)
local _BASE_RS_PH_FS    = SUIStyle.FS_BODY      -- 18: placeholder text

local RS_N_COLS    = 7  -- max columns — not a dimension, no scaling needed

-- ---------------------------------------------------------------------------
-- Card text size, as a percentage of the card's own width (mirrors
-- module_clock.lua / module_coverdeck.lua's convention: 100% scale = sized
-- to what's actually available, not a fixed physical/point constant).
--
-- Value/label text follows the card's real width: narrower when more stat
-- cards are selected (up to RS_N_COLS) or the row itself is narrower
-- (landscape spread — `w` is already narrowed upstream, see
-- sui_screen_engine.lua), wider when fewer cards are shown. Growth is capped
-- relative to card_h (see val_fs_max/lbl_fs_max in build()) so text never
-- outgrows the card when very few cards are selected.
--
-- The percentage is derived once at module load from a reference card: a
-- single-column Homescreen at 100% scale showing the default 3 stat items.
-- ---------------------------------------------------------------------------
local _REF_RS_N        = 3  -- default item count (see _getItems' fallback below)
local _REF_RS_AVAIL_W  = (Screen:getWidth() - UI.SIDE_PAD * 2) - PAD * 2
local _REF_RS_CARD_W   = math.floor((_REF_RS_AVAIL_W - _BASE_RS_GAP * (_REF_RS_N - 1)) / _REF_RS_N)
local _RS_VAL_FS_PCT   = _BASE_RS_VAL_FS / _REF_RS_CARD_W
local _RS_LBL_FS_PCT   = _BASE_RS_LBL_FS / _REF_RS_CARD_W
local _RS_VAL_FS_MIN   = 8
local _RS_LBL_FS_MIN   = 6

local function _clampFs(v, lo, hi)
    return math.max(lo, math.min(hi, math.floor(v)))
end

local function _getItems(pfx)
    local saved = SUISettings:readSetting((pfx or "simpleui_hs_") .. "reading_stats_items")
    if type(saved) ~= "table" or #saved == 0 then return { "total_books", "today_time", "streak" } end
    return saved
end

local function fmtTime(secs)
    secs = math.floor(secs or 0)
    if secs <= 0 then return "0m" end
    local h = math.floor(secs / 3600); local m = math.floor((secs % 3600) / 60)
    if h > 0 and m > 0 then return string.format("%dh %dm", h, m)
    elseif h > 0        then return string.format("%dh", h)
    else                     return string.format("%dm", m) end
end

local STAT_MAP = {
    today_time  = { display_label = _("Today — Time"),      value = function(s) return fmtTime(s.today_secs) end,   label = _("of reading today") },
    today_pages = { display_label = _("Today — Pages"),     value = function(s) return tostring(s.today_pages) end, label = _("pages read today") },
    week_time   = { display_label = _("This week — Time"),  value = function(s) return fmtTime(s.week_secs) end,    label = _("of reading this week") },
    week_pages  = { display_label = _("This week — Pages"), value = function(s) return tostring(s.week_pages) end,  label = _("pages read this week") },
    avg_time    = { display_label = _("Daily avg — Time"),  value = function(s) return fmtTime(s.avg_secs) end,     label = _("daily avg (7 days)") },
    avg_pages   = { display_label = _("Daily avg — Pages"), value = function(s) return tostring(s.avg_pages) end,   label = _("pages/day (7 days)") },
    month_time  = { display_label = _("This month — Time"), value = function(s) return fmtTime(s.month_secs) end,   label = _("of reading this month") },
    month_pages = { display_label = _("This month — Pages"),value = function(s) return tostring(s.month_pages) end, label = _("pages read this month") },
    total_time  = { display_label = _("All time — Time"),   value = function(s) return fmtTime(s.total_secs) end,   label = _("of reading, all time") },
    total_books = { display_label = _("All time — Books"),  value = function(s) return tostring(s.total_books) end, label = _("books finished") },
    streak      = { display_label = _("Streak"),            value = function(s) return s.streak > 0 and tostring(s.streak) or "—" end,
                    label_fn = function(s)
                        if s.streak == 0 then return _("no streak") end
                        return N_("day streak", "days streak", s.streak)
                    end },
    -- No "Status — Finished" card: it would near-duplicate "All time — Books"
    -- (both count summary.status == "complete") with only edge-case
    -- differences, showing two near-identical numbers with no clear reason
    -- why they'd differ.
    status_unread    = { display_label = _("Status — Unread"),    value = function(s) return tostring(s.status_unread) end,    label = _("unread") },
    status_reading   = { display_label = _("Status — Reading"),   value = function(s) return tostring(s.status_reading) end,   label = _("in progress") },
    status_abandoned = { display_label = _("Status — Abandoned"), value = function(s) return tostring(s.status_abandoned) end, label = _("abandoned") },
    -- KindleUI: this year, and the library (formerly "Your Library")
    year_books  = { display_label = _("This year — Books"), value = function(s) return tostring(s.year_books or 0) end,
                    label_fn = function(s) return string.format(_("finished in %s"), os.date("%Y")) end },
    lib_books   = { display_label = _("Library — Books"),   value = function(s) return LibStats.fmtCount(s.lib_books) end,
                    label_fn = function(s) return N_("book", "books", s.lib_books or 0) end },
    lib_authors = { display_label = _("Library — Authors"), value = function(s) return LibStats.fmtCount(s.lib_authors) end,
                    label_fn = function(s) return N_("author", "authors", s.lib_authors or 0) end },
    lib_series  = { display_label = _("Library — Series"),  value = function(s) return LibStats.fmtCount(s.lib_series) end,
                    label_fn = function(s) return N_("series", "series", s.lib_series or 0) end },
    lib_free    = { display_label = _("Library — Free Space"), value = function(s) return s.lib_free or "—" end,
                    label = _("free") },
}

local STAT_POOL = { "today_time","today_pages","week_time","week_pages","avg_time","avg_pages","month_time","month_pages","total_time","total_books","streak",
                     "status_unread","status_reading","status_abandoned",
                     "year_books","lib_books","lib_authors","lib_series","lib_free" }

-- Stat ids backed by SP.getStatusCounts() (a whole-library filesystem walk)
-- instead of the DB/ReadHistory-backed fields above. Kept as its own set so
-- callers can cheaply check "is a status_* card selected" without a table
-- walk of STAT_MAP itself.
local STATUS_STAT_IDS = { status_unread = true, status_reading = true, status_abandoned = true }

--- True if at least one of the currently-selected stat cards needs
--- SP.getStatusCounts(). Used by the engine to gate that walk the same way
--- "total_books" already gates the ReadHistory sidecar scan.
local function _usesStatusCounts(pfx)
    for _, id in ipairs(_getItems(pfx)) do
        if STATUS_STAT_IDS[id] then return true end
    end
    return false
end

-- Maps each stat_id to the _changed category it belongs to (from SP.get()),
-- so updateStats() can skip rebuilding cards whose data did not change.
-- Categories: "timeseries" (fetchTimeSeries fields), "streak" (fetchStreak),
-- "books" (sidecar scan). Ids not listed here (status_*) are always rebuilt.
local STAT_CHANGED_CAT = {
    today_time  = "timeseries",
    today_pages = "timeseries",
    week_time   = "timeseries",
    week_pages  = "timeseries",
    avg_time    = "timeseries",
    avg_pages   = "timeseries",
    month_time  = "timeseries",
    month_pages = "timeseries",
    total_time  = "timeseries",
    streak      = "streak",
    total_books = "books",
    year_books  = "books",
}

-- Pre-sort the pool alphabetically by display label — done once at module load,
-- not on every menu open.
local _sorted_pool = {}
for _, sid in ipairs(STAT_POOL) do
    _sorted_pool[#_sorted_pool+1] = { id = sid, label = STAT_MAP[sid].display_label }
end
table.sort(_sorted_pool, function(a, b) return a.label:lower() < b.label:lower() end)

-- ---------------------------------------------------------------------------
-- Stat widget builders
-- ---------------------------------------------------------------------------

-- ---------------------------------------------------------------------------
-- KindleUI: "Soft" style — tiles drawn like the Reading Heatmap / Calendar:
-- a soft grey rounded tile with no border, the number big and bold, a grey
-- caption under it and, on the streak and "this week" tiles, a row of
-- seven rounded squares for Monday → Sunday shaded like the heatmap.
-- ---------------------------------------------------------------------------
local function openReadingInsights()
    local ok, SW = pcall(require, "screens/sui_stats_windows")
    if ok and SW and SW.showReadingInsightsWindow then
        if SW.showLoadingNotice then SW.showLoadingNotice() end
        SW.showReadingInsightsWindow()
    else
        -- Fallback: open the built-in stats plugin if sui_stats_windows is unavailable.
        UIManager:broadcastEvent(require("ui/event"):new("ShowReaderProgress"))
    end
end

--- Opens the Streak Manager window (streak card tap). Returns true on
--- success so the caller can fall back to openReadingInsights() when
--- sui_stats_windows is unavailable.
local function openStreakManager()
    local ok, SW = pcall(require, "screens/sui_stats_windows")
    if ok and SW and SW.showStreakManagerWindow then
        if SW.showLoadingNotice then SW.showLoadingNotice() end
        SW.showStreakManagerWindow()
        return true
    end
    return false
end

--- Opens the detail screen for a tapped stat card, if it has one
--- (total_books -> finished-books dialog, streak -> Streak Manager).
--- Shared by both tap handlers in M.build() below. Returns true if a
--- detail screen was opened.
local _tap_ctx   -- the ctx of the last build (close_fn for library taps)
local function _openStatDetail(stat_ids, idx, n)
    if idx < 1 or idx > n then return false end
    local sid = stat_ids[idx]
    if sid == "total_books" then
        local ok, SW = pcall(require, "screens/sui_stats_windows")
        if ok and SW and SW.showFinishedBooksDialog then
            SW.showFinishedBooksDialog()
            return true
        end
    elseif sid == "streak" then
        return openStreakManager()
    elseif sid == "year_books" then
        local ok, RL = pcall(require, "modules/module_reading_log")
        if ok and RL and RL.showAll then RL.showAll(nil); return true end
    elseif sid == "lib_books" or sid == "lib_free" then
        local ok, Tiles = pcall(require, "engines/kui_kobo_tiles")
        if ok and Tiles then Tiles.openSource({ kind = "library" }, _tap_ctx); return true end
    elseif sid == "lib_authors" or sid == "lib_series" then
        local ok, Tiles = pcall(require, "engines/kui_kobo_tiles")
        if ok and Tiles then Tiles.openBrowse(sid == "lib_authors" and "author" or "series", _tap_ctx); return true end
    end
    return false
end

-- ---------------------------------------------------------------------------
-- Module API
-- ---------------------------------------------------------------------------
local M = {}

M.id         = "reading_stats"
M.name       = _("Reading Stats")
M.label      = nil   -- no section label; uses own top-padding
M.default_on = false
M.MAX_ITEMS  = RS_N_COLS   -- public field instead of getMaxItems() function

function M.isEnabled(pfx)
    return SUISettings:readSetting(pfx .. "reading_stats_enabled") == true
end

function M.setEnabled(pfx, on)
    SUISettings:saveSetting(pfx .. "reading_stats_enabled", on)
end

-- Public accessor for the selected stat-card ids, applying the default
-- { "total_books", "today_time", "streak" } set. Callers outside this file
-- (e.g. sui_homescreen's needs_books check) must use this rather than
-- reading "reading_stats_items" directly: a raw nil/empty read on a fresh
-- install means "use the defaults", not "no items".
M.getItems = _getItems
M.usesStatusCounts = _usesStatusCounts

function M.getCountLabel(pfx)
    local n      = #_getItems(pfx)
    local max_rs = M.MAX_ITEMS
    local rem    = max_rs - n
    if n == 0   then return nil end
    if rem <= 0 then return string.format(_("(%d/%d — at limit)"), n, max_rs) end
    return string.format(N_("(%d/%d — %d left)", "(%d/%d — %d left)", rem), n, max_rs, rem)
end

function M.getStatLabel(id)
    return STAT_MAP[id] and STAT_MAP[id].display_label or id
end

function M.getCardHeight()
    return math.floor(_BASE_RS_CARD_H * Config.getModuleScale())
end

M.STAT_POOL = STAT_POOL

function M.invalidateCache()
    -- Delegate to the shared provider — it owns the cache now.
    local SP = package.loaded["modules/module_stats_provider"]
    if SP then SP.invalidate() end
end

function M.build(w, ctx)
    if not M.isEnabled(ctx.pfx) then return nil end
    Config.applyLabelToggle(M, _("At a Glance"))
    local stat_ids = _getItems(ctx.pfx)
    local n = math.min(#stat_ids, RS_N_COLS)
    if n == 0 then
        local hold_on = SUISettings:nilOrTrue("simpleui_hs_settings_on_hold")
        local KLc = KL.colors()
        return CenterContainer:new{
            dimen = Geom:new{ w = w, h = KL.S(KL.FOOT_H) },
            UI.makeColoredText{
                text    = hold_on and _("No stats selected  —  long press to configure") or _("No stats selected"),
                face    = KL.subFace(),
                fgcolor = KLc.sub,
                width   = w,
            },
        }
    end
    _tap_ctx = ctx
    local sp = ctx.stats or {}
    if sp.db_conn_fatal and ctx then ctx.db_conn_fatal = true end
    return M._buildRow(w, ctx, stat_ids, n, M._stats(ctx, stat_ids))
end

-- The numbers every item reads from (ctx.stats is filled by the stats
-- provider; library numbers come from engines/kui_library_stats.lua).
function M._stats(ctx, stat_ids)
    local sp = ctx.stats or {}
    local stats = {
        today_secs  = sp.today_secs  or 0,
        today_pages = sp.today_pages or 0,
        week_secs   = sp.week_secs   or 0,
        week_pages  = sp.week_pages  or 0,
        avg_secs    = sp.avg_secs    or 0,
        avg_pages   = sp.avg_pages   or 0,
        month_secs  = sp.month_secs  or 0,
        month_pages = sp.month_pages or 0,
        total_secs  = sp.total_secs  or 0,
        total_books = sp.books_total or 0,
        streak      = sp.streak      or 0,
        status_unread    = (ctx.status_counts and ctx.status_counts.unread)    or 0,
        status_reading   = (ctx.status_counts and ctx.status_counts.reading)   or 0,
        status_abandoned = (ctx.status_counts and ctx.status_counts.abandoned) or 0,
        year_books  = sp.books_year  or 0,
    }
    return LibStats.fill(stats, stat_ids)
end

function M.updateStats(widget, ctx)
    local r = widget and (widget._rs_row or (widget._kui_widget and widget._rs_row))
    if not r then return false end
    r.tw:free()
    r.tw.tiles = M._rowTiles(r.ids, M._stats(ctx, r.ids))
    r.tw:init()
    return true
end

local function _rowHeight(ids, w)
    local n = math.max(1, math.min(#ids, RS_N_COLS))
    local _cols, rows = KL.tilesGrid(w, n)
    local has_bar = false
    for i = 1, n do if ids[i] == "lib_free" then has_bar = true end end
    return KL.tilesHeight(false, rows) + (has_bar and Screen:scaleBySize(8) or 0)
end

function M._rowTiles(ids, stats)
    local tiles = {}
    for i = 1, math.min(#ids, RS_N_COLS) do
        local e = STAT_MAP[ids[i]]
        if e then
            tiles[#tiles + 1] = {
                value = e.value(stats),
                caption = e.label_fn and e.label_fn(stats) or e.label,
                bar = ids[i] == "lib_free" and stats.lib_used or nil,
                key = ids[i],
            }
        end
    end
    return tiles
end

function M._buildRow(w, ctx, ids, n, stats)
    local h = _rowHeight(ids, w)
    local tw = KL.TilesWidget:new{ width = w, height = h, tiles = M._rowTiles(ids, stats) }
    local card = KL.card(tw, w, h, {
        tap = function(hit)
            if not (hit and hit.tile) then openReadingInsights(); return true end
            if not _openStatDetail(ids, hit.index, n) then openReadingInsights() end
            return true
        end,
    })
    card._rs_row = { tw = tw, ids = ids }
    return card
end

function M.getHeight(_ctx)
    local ids = _getItems(_ctx and _ctx.pfx)
    if #ids == 0 then return KL.S(KL.FOOT_H) end
    local w = (_ctx and _ctx.col_w) or Screen:getWidth()
    return _rowHeight(ids, w)
end

function M.getMenuItems(ctx_menu)
    local pfx         = ctx_menu.pfx
    local _UIManager  = ctx_menu.UIManager
    local SortWidget  = ctx_menu.SortWidget
    local refresh     = ctx_menu.refresh
    local _lc         = ctx_menu._
    local N_lc        = ctx_menu.N_
    local items_key   = pfx .. "reading_stats_items"
    local MAX_RS      = M.MAX_ITEMS

    local function getItems() return _getItems(pfx) end
    local function isSelected(id)
        for _, v in ipairs(getItems()) do if v == id then return true end end; return false
    end
    local function toggleItem(id)
        local cur = getItems(); local new_items = {}; local found = false
        for _, v in ipairs(cur) do if v == id then found = true else new_items[#new_items+1] = v end end
        if not found then
            if #cur >= MAX_RS then
                UI.Notify.toast(string.format(N_lc("The maximum of %d stat per row has been reached. Remove one first.",
                           "The maximum of %d stats per row has been reached. Remove one first.", MAX_RS), MAX_RS), 2)
                return
            end
            new_items[#new_items+1] = id
        end
        SUISettings:saveSetting(items_key, new_items); refresh()
    end

    local items = {
        {
            text = _lc("Items"), keep_menu_open = true, separator = true,
            callback = function()
                local rs_ids = getItems()
                if #rs_ids < 2 then
                    UI.Notify.toast(_lc("Add at least 2 stats to arrange."), 2); return
                end
                local sort_items = {}
                for _, id in ipairs(rs_ids) do
                    sort_items[#sort_items+1] = { text = M.getStatLabel(id), orig_item = id }
                end
                local function on_save()
                    local new_order = {}
                    for _, item in ipairs(sort_items) do new_order[#new_order+1] = item.orig_item end
                    SUISettings:saveSetting(items_key, new_order); refresh()
                end
                _UIManager:show(SortWidget:new{ title = _lc("Arrange Reading Stats"), covers_fullscreen = true,
                    item_table = sort_items, callback = on_save })
            end,
            sui_build = ctx_menu.is_sui and function(ctx, _item)
                local SUIWindow = require("engines/sui_window")
                return SUIWindow.ListRow{
                    title        = _lc("Items"),
                    subtitle     = function()
                        local rs_ids = getItems()
                        if #rs_ids == 0 then return _lc("No items selected.") end
                        local names = {}
                        for _, id in ipairs(rs_ids) do
                            names[#names + 1] = M.getStatLabel(id)
                        end
                        return table.concat(names, "  ·  ")
                    end,
                    inner_w      = ctx.inner_w,
                    item_count   = function() return #getItems() end,
                    max_items    = M.MAX_ITEMS,
                    show_chevron = true,
                    on_tap       = function()
                    local rs_ids = getItems()
                    local sort_items = {}
                    for _, id in ipairs(rs_ids) do
                        sort_items[#sort_items+1] = { text = M.getStatLabel(id), orig_item = id }
                    end
                    
                    ctx.push("arrange", {
                            title = _lc("Items"),
                        items = sort_items,
                        empty_text = _lc("No items selected."),
                            item_count = function() return #getItems() end,
                            max_items  = M.MAX_ITEMS,
                        on_delete = function(item) end,
                        on_change = function(items_to_save)
                            local new_order = {}
                            for _, it in ipairs(items_to_save) do new_order[#new_order+1] = it.orig_item end
                            SUISettings:saveSetting(items_key, new_order)
                            refresh()
                        end,
                            footer_text = _lc("Add Item"),
                            footer_action = function(ctx2)
                                local picker_items = {}
                                for _, entry in ipairs(_sorted_pool) do
                                    if not isSelected(entry.id) then
                                        local _id = entry.id
                                        local _label = entry.label
                                        picker_items[#picker_items + 1] = {
                                            text   = _label,
                                            on_tap = function(picker_ctx)
                                                local cur = getItems()
                                                if #cur >= MAX_RS then
                                                    local uim = ctx_menu.UIManager or require("ui/uimanager")
                                                    local N_ = ctx_menu.N_ or require("infra/sui_i18n").ngettext
                                                    UI.Notify.toast(string.format(N_("The maximum of %d stat per row has been reached. Remove one first.",
                                                               "The maximum of %d stats per row has been reached. Remove one first.", MAX_RS), MAX_RS), 2)
                                                    return
                                                end
                                                cur[#cur + 1] = _id
                                                SUISettings:saveSetting(items_key, cur)
                                                table.insert(sort_items, { text = _label, orig_item = _id })
                                                refresh()
                                                picker_ctx.pop()
                                                ctx2.repaint()
                                            end,
                                        }
                                    end
                                end
                                ctx2.push("item_picker", {
                                    title = _lc("Add Item"),
                                    items = picker_items,
                                })
                            end
                        })
                    end
                }
            end or nil,
        },
        {
            text           = _lc("Show Section Label"),
            checked_func   = function() return not Config.isLabelHidden(M.id) end,
            keep_menu_open = true,
            separator      = true,
            callback       = function()
                SUISettings:set("simpleui_hide_label_" .. M.id, not Config.isLabelHidden(M.id) or nil)
                refresh()
            end,
        },
    }

    for _, entry in ipairs(_sorted_pool) do
        local _sid = entry.id; local _lbl = entry.label
        items[#items+1] = {
            text_func = function()
                if isSelected(_sid) then return _lbl end
                local rem = MAX_RS - #getItems()
                if rem <= 2 then return _lbl .. string.format(N_lc("  (%d left)", "  (%d left)", rem), rem) end
                return _lbl
            end,
            checked_func   = function() return isSelected(_sid) end,
            keep_menu_open = true,
            callback       = function() toggleItem(_sid) end,
            sui_hidden     = ctx_menu.is_sui or nil,
        }
    end

    items[#items+1] = {
        text_func      = function() return _lc("Streak Mode") end,
        value_func     = function()
            return StreakFreeze.isFreezeModeEnabled()
                and _lc("Freezes")
                or  _lc("Real Streak Only")
        end,
        sub_item_table = {
            {
                text           = _lc("Freezes"),
                radio          = true,
                keep_menu_open = true,
                checked_func   = function() return StreakFreeze.getStreakMode() == "freezes" end,
                callback       = function()
                    StreakFreeze.setStreakMode("freezes")
                    refresh()
                end,
            },
            {
                text           = _lc("Real Streak Only"),
                radio          = true,
                keep_menu_open = true,
                checked_func   = function() return StreakFreeze.getStreakMode() == "real" end,
                callback       = function()
                    StreakFreeze.setStreakMode("real")
                    refresh()
                end,
            },
        },
    }

    items[#items+1] = {
        text           = _lc("Update Stats Now"),
        separator      = true,
        keep_menu_open = true,
        callback       = function()
            local SP = package.loaded["modules/module_stats_provider"]
            if SP and SP.invalidateFinishedCache then SP.invalidateFinishedCache() end
            if SP and SP.invalidate then SP.invalidate() end
            local SH = package.loaded["modules/module_books_shared"]
            if SH and SH.invalidateSidecarCache then SH.invalidateSidecarCache() end
            local MC = package.loaded["modules/module_currently"]
            if MC and MC.invalidateCache then MC.invalidateCache() end
            local MCD = package.loaded["modules/module_coverdeck"]
            if MCD and MCD.invalidateCache then MCD.invalidateCache() end
            
            local ScreenEngine = package.loaded["engines/sui_screen_engine"]
            if ScreenEngine and ScreenEngine.invalidateAllCfgAndRefresh then
                ScreenEngine.invalidateAllCfgAndRefresh(true)
            end
            if ctx_menu and type(ctx_menu.refresh) == "function" then ctx_menu.refresh() elseif refresh then refresh() end
            UI.Notify.toast(_lc("Stats updated successfully."), 2)
        end,
    }

    return items
end

return M