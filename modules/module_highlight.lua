-- module_highlight.lua — KindleUI
-- Home screen module: one of your own highlights (or a book quote), a new
-- one every day. Replaces the old Quote of the Day module.
--
-- Drawn like the Monthly TBR: the highlight in serif italics behind a thin
-- black rule, then the book it comes from as a TBR row (small cover, title
-- in bold, author in grey, the page on the right).
--
--   ‹ ›  on the title row: the previous / next highlight (back to today's
--        each time Home opens)
--   tap  → open the book at the highlight
--
-- Source (Settings → Source) — this module replaces Quote of the Day:
--   highlights    your highlights (quotes when you have none yet)
--   mixed         your highlights and the built-in book quotes
--   quotes        the built-in book quotes only ("Quote of the Day")
--   custom        your own quotes file (<settings>/simpleui/sui_quotes/)
--   custom_mixed  your own quotes file and your highlights
-- The data (highlight pool, quote files) lives in modules/module_quote.lua,
-- which is no longer a home module of its own.

local Device     = require("device")
local Font       = require("ui/font")
local Geom       = require("ui/geometry")
local TextBoxWidget = require("ui/widget/textboxwidget")
local Widget     = require("ui/widget/widget")
local Screen     = Device.screen
local _          = require("infra/sui_i18n").translate
local N_         = require("infra/sui_i18n").ngettext

local Config      = require("infra/sui_config")
local UI          = require("infra/sui_core")
local SUISettings = require("infra/sui_store")
local SUIStyle    = require("features/sui_style")
local KL          = require("engines/kui_list")

local M = {}

M.id          = "highlight_day"
M.name        = _("Highlight of the Day")
M.label       = _("Highlight of the Day")
M.enabled_key = "highlight_day_enabled"
M.default_on  = false
M.has_covers  = true

local S = KL.S
local SETTING_LINES = "highlight_day_lines"
local SETTING_SERIF = "highlight_day_serif"
local SETTING_SOURCE = "highlight_day_source"
local SETTING_CUSTOM = "highlight_day_custom_file"
local SOURCES = { highlights = true, mixed = true, quotes = true, custom = true, custom_mixed = true }

local function getSource(pfx)
    local v = SUISettings:readSetting((pfx or "simpleui_hs_") .. SETTING_SOURCE)
    return SOURCES[v] and v or "highlights"
end
local function getCustomFile(pfx)
    return SUISettings:readSetting((pfx or "simpleui_hs_") .. SETTING_CUSTOM) or ""
end
local function quotesOnly(pfx)
    local src = getSource(pfx)
    return src == "quotes" or src == "custom"
end
local LINES_DEF, LINES_MIN, LINES_MAX = 5, 2, 12

local function maxLines(pfx)
    local v = tonumber(SUISettings:readSetting(pfx .. SETTING_LINES)) or LINES_DEF
    return math.max(LINES_MIN, math.min(LINES_MAX, math.floor(v)))
end
local function useSerif(pfx) return SUISettings:readSetting(pfx .. SETTING_SERIF) ~= false end

-- ---------------------------------------------------------------------------
-- Picking: the same highlight all day (the pool is sorted, so it doesn't
-- depend on the order it was read in), ‹ › step through the others.
-- ---------------------------------------------------------------------------
local _offset, _offset_gen = 0, nil
local function currentOffset()
    local ok, SE = pcall(require, "engines/sui_screen_engine")
    local gen = ok and SE and SE.open_generation or 0
    if gen ~= _offset_gen then _offset_gen = gen; _offset = 0 end
    return _offset
end

local function quoteLib()
    local ok, Q = pcall(require, "modules/module_quote")
    return ok and Q or nil
end

local function sortedHighlights()
    local Q = quoteLib()
    local src = Q and Q.getHighlightPool and Q.getHighlightPool() or {}
    local list = {}
    for _i, h in ipairs(src) do
        if type(h.text) == "string" and h.text ~= "" then
            list[#list + 1] = { text = h.text, title = h.title, authors = h.authors,
                filepath = h.filepath, pos0 = h.pos0, page = h.page, kind = "highlight" }
        end
    end
    table.sort(list, function(a, b)
        local ta, tb = a.title or "", b.title or ""
        if ta ~= tb then return ta < tb end
        return a.text < b.text
    end)
    return list
end

local function quoteItems(raw)
    local list = {}
    for _i, q in ipairs(raw or {}) do
        if type(q) == "table" and type(q.q) == "string" and q.q ~= "" then
            list[#list + 1] = { text = q.q, authors = q.a, title = q.b, kind = "quote" }
        end
    end
    return list
end

-- The items to pick from, for the source. Cached for the session per
-- source (the highlight pool itself is cached by module_quote).
local _pool, _pool_key = nil, nil
local function pool(pfx)
    local src = getSource(pfx)
    local file = getCustomFile(pfx)
    local Q = quoteLib()
    local hl_src = Q and Q.getHighlightPool and Q.getHighlightPool() or nil
    local key = src .. "|" .. file .. "|" .. tostring(hl_src)
    if _pool and _pool_key == key then return _pool end
    local list = {}
    local function add(t) for _i, e in ipairs(t) do list[#list + 1] = e end end
    if src == "highlights" or src == "mixed" or src == "custom_mixed" then add(sortedHighlights()) end
    if src == "mixed" or (src == "highlights" and #list == 0) or src == "quotes" then
        add(quoteItems(Q and Q.loadQuotes and Q.loadQuotes()))
    end
    if src == "custom" or src == "custom_mixed" then
        add(quoteItems(Q and Q.loadCustomQuotes and Q.loadCustomQuotes(file)))
    end
    _pool, _pool_key = list, key
    return list
end

function M.invalidateCache() _pool = nil end

local function dayNumber()
    local t = os.date("*t")
    return math.floor(os.time{ year = t.year, month = t.month, day = t.day, hour = 12 } / 86400)
end

local function pick(pfx)
    local list = pool(pfx)
    local n = #list
    if n == 0 then return nil, 0, 0 end
    -- a fixed stride so consecutive days land far apart in the list
    local base = (dayNumber() * 7919) % n
    local i = ((base + currentOffset()) % n) + 1
    return list[i], i, n
end

local function cleanText(text)
    local LEADING  = '^["\'\u{201C}\u{2018}\u{201E}\u{201A}\u{00AB}\u{2039}%s]+'
    local TRAILING = '["\'\u{201D}\u{2019}\u{201E}\u{201A}\u{00BB}\u{203A}%s]+$'
    text = text:gsub(LEADING, ''):gsub(TRAILING, '')
    text = text:gsub('^[\u{2014}\u{2013}]%s*', '')
    text = text:gsub('%s+', ' ')
    return "\u{201C}" .. text .. "\u{201D}"
end

-- ---------------------------------------------------------------------------
-- Label row
-- ---------------------------------------------------------------------------
local function defaultLabel(pfx)
    return quotesOnly(pfx) and _("Quote of the Day") or _("Highlight of the Day")
end

function M.label_func(ctx)
    return defaultLabel(ctx and ctx.pfx)
end

function M.label_sub_func(ctx)
    local pfx = ctx and ctx.pfx
    local h, i, n = pick(pfx)
    if not h then return nil end
    if currentOffset() ~= 0 then return string.format(_("%d of %d"), i, n) end
    if h.kind == "quote" then return _("Today's quote") end
    local books, nb = {}, 0
    for _i, e in ipairs(pool(pfx)) do
        if e.filepath and not books[e.filepath] then books[e.filepath] = true; nb = nb + 1 end
    end
    return string.format(N_("Today's pick · %d book with highlights", "Today's pick · %d books with highlights", nb), nb)
end

function M.label_right_func() return "" end

local NAV_SPAN = 10000
function M.label_nav_func(ctx, screen)
    if #pool(ctx and ctx.pfx) < 2 then return nil end
    return {
        mod_id        = M.id,
        page          = math.floor(NAV_SPAN / 2) + currentOffset(),
        npages        = NAV_SPAN,
        has_wallpaper = ctx and ctx.has_wallpaper,
        turnPageFn    = function(delta)
            _offset = currentOffset() + delta
            if screen and screen._refreshImmediate then
                screen:_refreshImmediate(true)
            elseif ctx and ctx.refresh_fn then
                ctx.refresh_fn()
            end
        end,
    }
end

-- ---------------------------------------------------------------------------
-- Widget
-- ---------------------------------------------------------------------------
local function quoteFace(pfx)
    local fs = SUIStyle.FS_BODY
    if useSerif(pfx) then
        local ok, face = pcall(Font.getFace, Font, "NotoSerif-Italic.ttf", fs)
        if ok and face then return face end
    end
    return Font:getFace(SUIStyle.FACE_REGULAR, fs)
end

local RULE_W, INDENT = 3, 14

local HighlightWidget = Widget:extend{ width = 0, height = 0 }

function HighlightWidget:getSize() return Geom:new{ w = self.width, h = self.height } end

function HighlightWidget:paintTo(bb, x, y)
    self.dimen = Geom:new{ x = x, y = y, w = self.width, h = self.height }
    local c = KL.colors()
    local qh = self.quote:getSize().h
    bb:paintRect(x, y, S(RULE_W), qh, c.text)
    self.quote:paintTo(bb, x + S(INDENT), y)
    local gap = S(6)
    self.source:paintTo(bb, x, y + qh + gap)
    self.hits = { { x = x, y = y, w = self.width, h = self.height, kind = "open" } }
end

function HighlightWidget:free()
    if self.quote and self.quote.free then self.quote:free() end
    if self.source and self.source.free then self.source:free() end
end

local SOURCE_OPTS = { covers = true, bars = false }

local textBox
local function emptyWidget(w, ctx)
    local src = getSource(ctx and ctx.pfx)
    local text = (src == "custom" or src == "custom_mixed")
        and _("No quotes found. Put a quotes file in the sui_quotes folder and pick it under Source.")
        or _("No highlights yet. Highlight a passage while you read and it will show up here.")
    return textBox({
        text = text,
        face = KL.subFace(), fgcolor = KL.colors().sub, width = w,
    }, ctx)
end

function textBox(args, ctx)
    if ctx and ctx.has_wallpaper and UI.makeAlphaTextBox then
        local ok, tb = pcall(UI.makeAlphaTextBox, args)
        if ok and tb then return tb end
    end
    return TextBoxWidget:new(args)
end

local function makeQuote(text, w, pfx, ctx)
    local args = {
        text = text, face = quoteFace(pfx), width = w - S(INDENT),
        fgcolor = SUIStyle.COLOR.text_primary, alignment = "left",
    }
    -- cap the height at N lines, with an ellipsis at the end
    local probe = TextBoxWidget:new{ text = "Ag", face = args.face, width = args.width }
    local line_h = probe:getSize().h
    probe:free()
    local full = TextBoxWidget:new(args)
    local too_tall = full:getSize().h > line_h * maxLines(pfx)
    full:free()
    if too_tall then
        args.height = line_h * maxLines(pfx)
        args.height_adjust = true
        args.height_overflow_show_ellipsis = true
    end
    return textBox(args, ctx)
end

function M.build(w, ctx)
    local pfx = (ctx and ctx.pfx) or "simpleui_hs_"
    Config.applyLabelToggle(M, defaultLabel(pfx))
    local h = pick(pfx)
    if not h then
        return emptyWidget(w, ctx)
    end
    local quote = makeQuote(cleanText(h.text), w, pfx, ctx)
    local authors = h.authors
    if type(authors) == "string" then authors = authors:gsub("\n.*", " et al.") end
    local row, opts
    if h.kind == "quote" then
        -- a book quote: no cover; the book in bold, the author in grey
        -- (or just "— Author" when there's no book)
        if h.title and h.title ~= "" then
            row = { title = h.title, sub = authors }
        else
            row = { title = "\u{2014} " .. (authors or _("Unknown")) }
        end
        opts = { covers = false, bars = false, subs = row.sub ~= nil }
    else
        row = {
            fp = h.filepath, title = h.title or "?", sub = authors,
            -- only a real page number (PDF / DjVu); in EPUBs "page" is the
            -- highlight's position in the book's file (an XPointer such as
            -- "/body/DocFragment[12]/…"), which isn't for reading
            right = tonumber(h.page) and string.format(_("p. %d"), math.floor(tonumber(h.page))) or nil,
        }
        opts = SOURCE_OPTS
    end
    local src_h = KL.listHeight(1, opts)
    local source = KL.ListWidget:new{ width = w, height = src_h, rows = { row },
        covers = opts.covers, bars = false, subs = opts.subs }
    local total = quote:getSize().h + S(6) + src_h
    local hw = HighlightWidget:new{ width = w, height = total, quote = quote, source = source }
    return KL.card(hw, w, total, {
        tap = function(hit)
            if h.kind == "quote" then
                -- the next quote, right away
                _offset = currentOffset() + 1
                if ctx and ctx.refresh_fn then ctx.refresh_fn() end
            elseif hit and ctx and ctx.open_fn and h.filepath then
                ctx.open_fn(h.filepath, h.pos0, h.page)
            end
            return true
        end,
        hold = function(hit)
            return hit and h.filepath and KL.holdRow(ctx, M.id, { fp = h.filepath })
        end,
    })
end

function M.updateCovers(widget, _ctx)
    local hw = widget and (widget._kui_widget or widget)
    if hw and hw.source and hw.source.coversDone then return hw.source:coversDone() end
    return true
end

function M.getHeight(ctx)
    -- estimate (the card measures itself when built)
    local pfx = (ctx and ctx.pfx) or "simpleui_hs_"
    local lh = KL.lineHeight(quoteFace(pfx))
    return lh * math.min(3, maxLines(pfx)) + S(6) + KL.listHeight(1, SOURCE_OPTS)
end

function M.getMenuItems(ctx_menu)
    local pfx = ctx_menu.pfx
    local _lc = ctx_menu._
    local refresh = ctx_menu.refresh
    local source_item = Config.makeRadioSubmenuItem{
        text    = _lc("Source"),
        options = {
            { value = "highlights",   label = _lc("My Highlights") },
            { value = "mixed",        label = _lc("My Highlights and Book Quotes") },
            { value = "quotes",       label = _lc("Book Quotes (Quote of the Day)") },
            { value = "custom",       label = _lc("My Quotes File") },
            { value = "custom_mixed", label = _lc("My Quotes File and My Highlights") },
        },
        get     = function() return getSource(pfx) end,
        set     = function(v) SUISettings:saveSetting(pfx .. SETTING_SOURCE, v); _pool = nil end,
        refresh = refresh,
    }
    local file_item = {
        text_func = function() return _lc("Quotes File") end,
        value_func = function()
            local f = getCustomFile(pfx)
            return f ~= "" and f or _lc("None")
        end,
        enabled_func = function()
            local src = getSource(pfx)
            return src == "custom" or src == "custom_mixed"
        end,
        sub_item_table_func = function()
            local Q = quoteLib()
            local files = Q and Q.listCustomQuoteFiles and Q.listCustomQuoteFiles() or {}
            local items = {}
            for _i, name in ipairs(files) do
                local _name = name
                items[#items + 1] = {
                    text = _name,
                    radio = true,
                    keep_menu_open = true,
                    checked_func = function() return getCustomFile(pfx) == _name end,
                    callback = function()
                        SUISettings:saveSetting(pfx .. SETTING_CUSTOM, _name)
                        _pool = nil
                        refresh()
                    end,
                }
            end
            if #items == 0 then
                items[1] = { text = _lc("No .lua files in the sui_quotes folder"), enabled = false }
            end
            return items
        end,
        separator = true,
    }
    return {
        source_item,
        file_item,
        Config.makeStepperItem{
            text_func     = function() return _lc("Lines Shown") end,
            get           = function() return maxLines(pfx) end,
            set           = function(v) SUISettings:saveSetting(pfx .. SETTING_LINES, v) end,
            title         = _lc("Lines Shown"),
            info          = _lc("Longer highlights are cut after this many lines."),
            value_min     = LINES_MIN,
            value_max     = LINES_MAX,
            value_step    = 1,
            default_value = LINES_DEF,
            refresh       = refresh,
        },
        {
            text           = _lc("Serif Italics"),
            checked_func   = function() return useSerif(pfx) end,
            keep_menu_open = true,
            separator      = true,
            callback       = function()
                SUISettings:saveSetting(pfx .. SETTING_SERIF, not useSerif(pfx))
                refresh()
            end,
        },
        Config.makeCoverHoldModeItem{ mod_id = M.id, pfx = pfx, refresh = refresh, _lc = _lc },
        Config.makeLabelToggleItem(M.id, defaultLabel(pfx), refresh, _lc),
    }
end

return M
