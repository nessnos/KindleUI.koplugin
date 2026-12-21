-- kui_migrations.lua — KindleUI
-- One-time moves of home-screen modules that were merged into others.
-- Run once, before the module registry reads any layout (moduleregistry
-- _load). Each move has its own "done" flag, so it never runs twice.
--
--   v2.9.1  Quote of the Day ("quote")  → Highlight of the Day ("highlight_day")
--           Your Library ("glance")     → Reading Stats ("reading_stats")
--
-- What a move touches, on the Home screen and every Custom Screen:
--   • the layout (pages[*].modules — width / position kept) and the legacy
--     flat module order;
--   • the sides of every Two Columns module;
--   • the module's own settings (enabled, frame, background, and the
--     quote source / custom quotes file) copied to the new module.

local SUISettings = require("infra/sui_store")

local M = {}

-- Every screen: { pfx = "simpleui_hs_", layout_key = "simpleui_layout" }, …
local function screens()
    local out = { { pfx = "simpleui_hs_", layout_key = "simpleui_layout" } }
    local ok, CS = pcall(require, "infra/sui_custom_screens")
    if ok and CS and CS.list then
        local ok_l, list = pcall(CS.list)
        for _i, sc in ipairs(ok_l and list or {}) do
            if sc.pfx and sc.layout_key then out[#out + 1] = { pfx = sc.pfx, layout_key = sc.layout_key } end
        end
    end
    return out
end

local function entryId(e) return type(e) == "table" and e.id or e end

-- Replaces old_id with new_id in one layout. When new_id is already on the
-- layout, the old module is just taken out. Returns true if old_id was there.
local function moveInLayout(layout_key, old_id, new_id)
    local layout = SUISettings:readSetting(layout_key)
    if type(layout) ~= "table" or type(layout.pages) ~= "table" then return false end
    local has_new, found = false, false
    for _p, page in ipairs(layout.pages) do
        for _i, e in ipairs(type(page.modules) == "table" and page.modules or {}) do
            if entryId(e) == new_id then has_new = true end
        end
    end
    for _p, page in ipairs(layout.pages) do
        if type(page.modules) == "table" then
            for i = #page.modules, 1, -1 do
                local e = page.modules[i]
                if entryId(e) == old_id then
                    found = true
                    if has_new then
                        table.remove(page.modules, i)
                    else
                        if type(e) == "table" then e.id = new_id else page.modules[i] = new_id end
                        has_new = true
                    end
                end
            end
        end
    end
    if found then SUISettings:saveSetting(layout_key, layout) end
    return found
end

local function moveInOrder(key, old_id, new_id)
    local order = SUISettings:readSetting(key)
    if type(order) ~= "table" then return false end
    local has_new, found = false, false
    for _i, id in ipairs(order) do if id == new_id then has_new = true end end
    for i = #order, 1, -1 do
        if order[i] == old_id then
            found = true
            if has_new then table.remove(order, i) else order[i] = new_id; has_new = true end
        end
    end
    if found then SUISettings:saveSetting(key, order) end
    return found
end

local function moveInTwoCols(old_id, new_id)
    local found = false
    local insts = SUISettings:readSetting("kindleui_two_col_row_instances")
    for _i, inst in ipairs(type(insts) == "table" and insts or {}) do
        for _j, side in ipairs({ "left", "right" }) do
            local k = "kindleui_twocol_" .. inst .. "_" .. side
            if SUISettings:readSetting(k) == old_id then
                SUISettings:saveSetting(k, new_id)
                found = true
            end
        end
    end
    return found
end

local function copyIfUnset(from, to)
    local v = SUISettings:readSetting(from)
    if v ~= nil and SUISettings:readSetting(to) == nil then SUISettings:saveSetting(to, v) end
end

-- Moves a module everywhere; returns the list of screen prefixes where it
-- was placed (or enabled).
local function moveModule(old_id, new_id)
    local placed = {}
    for _i, sc in ipairs(screens()) do
        local here = moveInLayout(sc.layout_key, old_id, new_id)
        here = moveInOrder(sc.pfx .. "module_order", old_id, new_id) or here
        if here then placed[#placed + 1] = sc.pfx end
        -- module chrome: frame, background
        for _j, suffix in ipairs({ "_show_frame", "_backdrop", "_solid_bg", "_scale" }) do
            copyIfUnset(sc.pfx .. old_id .. suffix, sc.pfx .. new_id .. suffix)
        end
        -- width in a bento row
        copyIfUnset(sc.pfx .. "bento_width_" .. old_id, sc.pfx .. "bento_width_" .. new_id)
    end
    if moveInTwoCols(old_id, new_id) and #placed == 0 then placed[1] = "simpleui_hs_" end
    return placed
end

-- ---------------------------------------------------------------------------
-- Quote of the Day → Highlight of the Day
-- ---------------------------------------------------------------------------
local QUOTE_SOURCES = { quotes = "quotes", highlights = "highlights", mixed = "mixed",
    custom = "custom", custom_mixed = "custom_mixed" }

local function quoteToHighlight()
    moveModule("quote", "highlight_day")
    for _i, sc in ipairs(screens()) do
        local pfx = sc.pfx
        local was_on = SUISettings:readSetting(pfx .. "quote_enabled") == true
        if was_on then
            SUISettings:saveSetting(pfx .. "highlight_day_enabled", true)
            SUISettings:saveSetting(pfx .. "quote_enabled", false)
            -- keep what it showed: Quote of the Day's default was the
            -- built-in quotes
            local src = SUISettings:readSetting(pfx .. "simpleui_quote_source") or "quotes"
            if SUISettings:readSetting(pfx .. "highlight_day_source") == nil then
                SUISettings:saveSetting(pfx .. "highlight_day_source", QUOTE_SOURCES[src] or "quotes")
            end
            copyIfUnset(pfx .. "simpleui_quote_custom_file", pfx .. "highlight_day_custom_file")
        end
    end
end

-- ---------------------------------------------------------------------------
-- Your Library → Reading Stats (Row style)
-- ---------------------------------------------------------------------------
local GLANCE_TO_STAT = { books = "lib_books", authors = "lib_authors", series = "lib_series",
    storage = "lib_free", finished = "year_books", reading = "status_reading", unread = "status_unread" }

local function glanceToStats()
    -- was Reading Stats already placed somewhere? then it keeps its own items
    local stats_placed = {}
    for _i, sc in ipairs(screens()) do
        local layout = SUISettings:readSetting(sc.layout_key)
        if type(layout) == "table" and type(layout.pages) == "table" then
            for _p, page in ipairs(layout.pages) do
                for _j, e in ipairs(type(page.modules) == "table" and page.modules or {}) do
                    if entryId(e) == "reading_stats" then stats_placed[sc.pfx] = true end
                end
            end
        end
    end
    for _i, sc in ipairs(screens()) do
        local pfx = sc.pfx
        local glance_on = SUISettings:readSetting(pfx .. "glance_enabled") == true
        if glance_on and not stats_placed[pfx] then
            local tiles = SUISettings:readSetting(pfx .. "glance_tiles")
            if type(tiles) ~= "table" or #tiles == 0 then tiles = { "books", "authors", "series", "storage" } end
            local items = {}
            for _j, t in ipairs(tiles) do
                if GLANCE_TO_STAT[t] then items[#items + 1] = GLANCE_TO_STAT[t] end
            end
            SUISettings:saveSetting(pfx .. "reading_stats_items", items)
            SUISettings:saveSetting(pfx .. "reading_stats_enabled", true)
        end
        if glance_on then SUISettings:saveSetting(pfx .. "glance_enabled", false) end
    end
    moveModule("glance", "reading_stats")
end

local MIGRATIONS = {
    { flag = "kindleui_mig_quote_to_highlight", fn = quoteToHighlight },
    { flag = "kindleui_mig_glance_to_stats",    fn = glanceToStats },
}

function M.run()
    for _i, mig in ipairs(MIGRATIONS) do
        if not SUISettings:readSetting(mig.flag) then
            mig.fn()
            SUISettings:saveSetting(mig.flag, true)
        end
    end
end

return M
