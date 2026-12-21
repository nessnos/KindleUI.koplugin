-- kui_list.lua — KindleUI
-- The Monthly TBR look, shared by every list-style home module.
--
-- One place for the pieces the Monthly TBR card is made of, so the other
-- modules (Also Reading, Recent Books in List layout, Highlight of the
-- Day, This Week, Library at a Glance…) look like it:
--
--   • rows: a small cover with a 1px black edge, the title in bold, a grey
--     line under it, an optional thin progress bar, a grey note on the
--     right, and a light grey rule under the row that starts at the text;
--   • a footer line: an action on the left ("+  Add books") and a link on
--     the right ("See all  ›"), both in the caption size;
--   • tiles: big bold numbers with a grey caption, split by thin rules;
--   • a card wrapper that turns taps / holds into row / footer hits.
--
-- Not a registry module (no M.id) — a library, like engines/sui_book_grid.

local Blitbuffer     = require("ffi/blitbuffer")
local Device         = require("device")
local Font           = require("ui/font")
local Geom           = require("ui/geometry")
local GestureRange   = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local TextWidget     = require("ui/widget/textwidget")
local Widget         = require("ui/widget/widget")
local lfs            = require("libs/libkoreader-lfs")
local Screen         = Device.screen

local Config   = require("infra/sui_config")
local SUIStyle = require("features/sui_style")

local KL = {}

local function S(n) return Screen:scaleBySize(n) end
KL.S = S

-- Same sizes as module_month_tbr.lua.
KL.ROW_COVER = 56     -- row with a cover (scaled)
KL.ROW_TEXT  = 40     -- text-only row with a single line
KL.FOOT_H    = 40     -- footer line
KL.BOX       = 24     -- checkbox size

function KL.colors()
    return {
        text = SUIStyle.COLOR.text_primary,
        sub  = SUIStyle.COLOR.text_secondary,
        rule = Blitbuffer.COLOR_GRAY_D,
        track = SUIStyle.COLOR.track or Blitbuffer.gray(0.15),
        tile = SUIStyle.COLOR.surface_flat or Blitbuffer.gray(0.08),
    }
end

function KL.titleFace() return Font:getFace(SUIStyle.FACE_BOLD, SUIStyle.FS_DETAIL) end
function KL.subFace()   return Font:getFace(SUIStyle.FACE_REGULAR, SUIStyle.FS_CAPTION) end

-- Real line height of a face (TextWidget's own measure), cached by font.
local _line_h = {}
function KL.lineHeight(face)
    local key = tostring(face and face.hash or face) .. ":" .. tostring(face and face.size)
    local h = _line_h[key]
    if h then return h end
    local ok, tw = pcall(TextWidget.new, TextWidget, { text = "Ag", face = face })
    if ok and tw then
        h = tw:getSize().h
        tw:free()
    end
    h = h or math.ceil(((face and face.size) or 16) * 1.4)
    _line_h[key] = h
    return h
end

function KL.fmtTime(secs)
    secs = math.floor(secs or 0)
    if secs <= 0 then return "0m" end
    local h = math.floor(secs / 3600)
    local m = math.floor((secs % 3600) / 60)
    if h > 0 and m > 0 then return string.format("%dh %dm", h, m) end
    if h > 0 then return string.format("%dh", h) end
    return string.format("%dm", m)
end

function KL.fmtPct(pct)
    if not pct then return nil end
    local p = math.floor(pct * 100 + 0.5)
    if p < 1 and pct > 0 then return "<1%" end
    return string.format("%d%%", p)
end

-- ---------------------------------------------------------------------------
-- Book data
-- ---------------------------------------------------------------------------

-- Title and authors from the cover browser's metadata, or the file name.
function KL.bookMeta(fp)
    local title, authors
    local ok_bim, bim = pcall(require, "bookinfomanager")
    local bi = ok_bim and bim and bim.getBookInfo and bim:getBookInfo(fp, false)
    if bi then title, authors = bi.title, bi.authors end
    if not title or title == "" then title = fp:match("([^/]+)%.[^.]+$") or fp end
    if type(authors) == "string" then
        authors = authors:gsub("\n.*", " et al.")
        if authors == "" then authors = nil end
    end
    return title, authors
end

-- Status from the sidecar: "complete", "reading", "abandoned", "new", or
-- "missing" when the file is gone; and the percentage read.
function KL.bookStatus(fp)
    if not fp or lfs.attributes(fp, "mode") ~= "file" then return "missing", nil end
    local SH = package.loaded["modules/module_books_shared"]
    local cached = SH and SH._cacheGet and SH._cacheGet(fp)
    local summary, pct
    if cached then summary, pct = cached.summary, cached.percent end
    if summary == nil and pct == nil then
        local ok_DS, DocSettings = pcall(require, "docsettings")
        if ok_DS and DocSettings and DocSettings.hasSidecarFile and DocSettings:hasSidecarFile(fp) then
            local ok, ds = pcall(DocSettings.open, DocSettings, fp)
            if ok and ds then
                summary = ds:readSetting("summary")
                pct = ds:readSetting("percent_finished")
            end
        end
    end
    local status = type(summary) == "table" and summary.status or nil
    if not status and pct and pct > 0 then status = "reading" end
    return status or "new", pct
end

-- ---------------------------------------------------------------------------
-- Covers (kept for the session, like the Monthly TBR thumbnails)
-- ---------------------------------------------------------------------------
local _covers, _ncovers = {}, 0
function KL.coverBB(fp, w, h)
    local key = fp .. "|" .. w .. "x" .. h
    local bb = _covers[key]
    if bb ~= nil then return bb or nil end
    local ok, got = pcall(Config.getCroppedCoverBB, fp, w, h, "center")
    bb = ok and got or nil
    if bb then
        if _ncovers > 300 then _covers, _ncovers = {}, 0 end
        _covers[key] = bb
        _ncovers = _ncovers + 1
    elseif not Config.cover_extraction_pending then
        _covers[key] = false
    end
    return bb
end

function KL.resetCovers() _covers, _ncovers = {}, 0 end

local function blitCover(bb, cbb, x, y, w, h)
    if Screen.night_mode then
        bb:invertblitFrom(cbb, x, y, 0, 0, w, h)
    else
        bb:blitFrom(cbb, x, y, 0, 0, w, h)
    end
end
KL.blitCover = blitCover

-- Thin progress bar: grey track, black fill (the KindleOS bar).
function KL.paintBar(bb, x, y, w, h, pct)
    local c = KL.colors()
    if w <= 0 then return end
    bb:paintRect(x, y, w, h, c.track)
    local fw = math.floor(w * math.max(0, math.min(1, pct or 0)) + 0.5)
    if pct and pct > 0 and fw < h then fw = h end
    if fw > 0 then bb:paintRect(x, y, math.min(w, fw), h, c.text) end
end

-- ---------------------------------------------------------------------------
-- Row list
-- ---------------------------------------------------------------------------
-- rows: { {
--     fp        = path?     (cover; tap opens it unless on_row says otherwise)
--     title     = string
--     sub       = string?   (grey line under the title)
--     right     = string?   (grey, right-aligned, vertically centred)
--     pct       = number?   (0..1 — thin bar under the title)
--     dim       = bool?     (greyed title, struck through, lightened cover)
--     check     = nil|true|false (draws a TBR checkbox on the left)
--     data      = any       (handed back in hits)
-- }, … }
-- opts: width, covers (bool), bars (bool: rows reserve room for a bar),
--       footer = { left = "…", right = "…" } (either optional)
local ListWidget = Widget:extend{ width = 0, height = 0 }
KL.ListWidget = ListWidget

-- Row height for the options, so getHeight() and build() always agree.
function KL.rowHeight(opts)
    local th = KL.lineHeight(KL.titleFace())
    local sh = KL.lineHeight(KL.subFace())
    local text_h = th + (opts.subs == false and 0 or sh) + (opts.bars and S(9) or 0)
    local base = opts.covers and S(KL.ROW_COVER) or S(opts.subs == false and KL.ROW_TEXT or 50)
    return math.max(base, text_h + S(12))
end

function KL.listHeight(n, opts)
    local h = n * KL.rowHeight(opts)
    if opts.footer then h = h + S(KL.FOOT_H) end
    return h
end

function ListWidget:getSize() return Geom:new{ w = self.width, h = self.height } end

function ListWidget:init()
    local c = KL.colors()
    self.row_h = KL.rowHeight(self)
    local title_face, sub_face = KL.titleFace(), KL.subFace()
    local has_check = false
    for _i, r in ipairs(self.rows or {}) do if r.check ~= nil then has_check = true end end
    self.has_check = has_check
    self.box = S(KL.BOX)
    self.thumb_h = self.row_h - S(10)
    self.thumb_w = self.covers and math.floor(self.thumb_h / 1.5) or 0
    local x0 = has_check and (self.box + S(12)) or 0
    self.cover_x = x0
    self.text_x = x0 + (self.covers and (self.thumb_w + S(10)) or 0)
    local text_w = math.max(S(40), self.width - self.text_x - S(2))
    self._rows = {}
    -- one right-hand column for every row, so progress bars line up
    local rights, col_w = {}, 0
    for i, r in ipairs(self.rows or {}) do
        local right = r.right and r.right ~= "" and TextWidget:new{
            text = r.right, face = sub_face, fgcolor = c.sub,
            max_width = math.floor(self.width * 0.35), truncate_with_ellipsis = true } or nil
        rights[i] = right
        if right then col_w = math.max(col_w, right:getSize().w + S(10)) end
    end
    for i, r in ipairs(self.rows or {}) do
        local right = rights[i]
        local rw = right and col_w or 0
        if self.bars and r.pct then rw = col_w end
        local tw = math.max(S(30), text_w - rw)
        self._rows[i] = {
            src = r,
            title = TextWidget:new{ text = r.title or "?", face = title_face, max_width = tw,
                truncate_with_ellipsis = true, fgcolor = r.dim and c.sub or c.text },
            sub = r.sub and r.sub ~= "" and TextWidget:new{ text = r.sub, face = sub_face,
                max_width = tw, truncate_with_ellipsis = true, fgcolor = c.sub } or nil,
            right = right,
            bar_w = tw,
        }
    end
    local f = self.footer
    if f then
        self._fl = f.left and TextWidget:new{ text = f.left, face = sub_face,
            fgcolor = f.dim and c.sub or c.text,
            max_width = math.floor(self.width * (f.right and 0.55 or 1)), truncate_with_ellipsis = true } or nil
        self._fr = f.right and TextWidget:new{ text = f.right, face = sub_face, fgcolor = c.sub,
            max_width = math.floor(self.width * 0.6), truncate_with_ellipsis = true } or nil
    end
end

local function drawTick(bb, bx, by, box)
    -- the Monthly TBR check mark (SVG, pixel fallback inside that module)
    local TBR = package.loaded["modules/module_month_tbr"]
    if TBR and TBR._drawTick then return TBR._drawTick(bb, bx, by, box) end
    local t = math.max(2, math.floor(box * 0.12))
    bb:paintRect(bx + math.floor(box * 0.25), by + math.floor(box * 0.5), t, math.floor(box * 0.22), Blitbuffer.COLOR_WHITE)
    bb:paintRect(bx + math.floor(box * 0.25), by + math.floor(box * 0.68), math.floor(box * 0.5), t, Blitbuffer.COLOR_WHITE)
end

function ListWidget:paintTo(bb, x, y)
    self.dimen = Geom:new{ x = x, y = y, w = self.width, h = self.height }
    local c = KL.colors()
    local row_h = self.row_h
    self.hits = {}
    self._missing = false
    local n = #self._rows
    for i, r in ipairs(self._rows) do
        local src = r.src
        local ry = y + (i - 1) * row_h
        if self.has_check and src.check ~= nil then
            local box = self.box
            local bx, by = x + S(2), ry + math.floor((row_h - box) / 2)
            if src.check then
                bb:paintRect(bx, by, box, box, c.text)
                drawTick(bb, bx, by, box)
            else
                bb:paintBorder(bx, by, box, box, math.max(2, S(2)), c.text)
            end
            self.hits[#self.hits + 1] = { x = x, y = ry, w = box + S(12), h = row_h, kind = "check", row = src, index = i }
        end
        if self.covers then
            local cx, cy = x + self.cover_x, ry + S(5)
            local cw, ch = self.thumb_w, self.thumb_h
            local cbb = src.fp and KL.coverBB(src.fp, cw, ch)
            if cbb then
                blitCover(bb, cbb, cx, cy, cw, ch)
                if src.dim then bb:lightenRect(cx, cy, cw, ch, 0.4) end
            else
                if src.fp and Config.cover_extraction_pending then self._missing = true end
                bb:paintRect(cx, cy, cw, ch, Blitbuffer.COLOR_GRAY_E)
            end
            bb:paintBorder(cx, cy, cw, ch, 1, c.text)
        end
        local tx = x + self.text_x
        local tsz = r.title:getSize()
        local bar_h = (self.bars and src.pct) and S(3) or 0
        local bar_gap = bar_h > 0 and S(6) or 0
        local block = tsz.h + bar_gap + bar_h + (r.sub and r.sub:getSize().h or 0)
        local ty = ry + math.floor((row_h - block) / 2)
        r.title:paintTo(bb, tx, ty)
        if src.dim then
            bb:paintRect(tx, ty + math.floor(tsz.h / 2), tsz.w, math.max(1, S(1)), c.sub)
        end
        ty = ty + tsz.h
        if bar_h > 0 then
            ty = ty + math.floor(bar_gap / 2)
            KL.paintBar(bb, tx, ty, r.bar_w, bar_h, src.pct)
            ty = ty + bar_h + math.ceil(bar_gap / 2)
        end
        if r.sub then r.sub:paintTo(bb, tx, ty) end
        if r.right then
            local rs = r.right:getSize()
            r.right:paintTo(bb, x + self.width - rs.w - S(2), ry + math.floor((row_h - rs.h) / 2))
        end
        local hx = x + (self.has_check and (self.box + S(12)) or 0)
        self.hits[#self.hits + 1] = { x = hx, y = ry, w = self.width - (hx - x), h = row_h, kind = "row", row = src, index = i }
        if i < n or self.footer then
            bb:paintRect(tx, ry + row_h - 1, self.width - (tx - x), 1, c.rule)
        end
    end
    if self.footer then
        local fy = y + n * row_h
        local fh = S(KL.FOOT_H)
        if self._fl then
            local s = self._fl:getSize()
            self._fl:paintTo(bb, x + S(2), fy + math.floor((fh - s.h) / 2))
            self.hits[#self.hits + 1] = { x = x, y = fy, w = s.w + S(30), h = fh, kind = "footer_left" }
        end
        if self._fr then
            local s = self._fr:getSize()
            self._fr:paintTo(bb, x + self.width - s.w - S(2), fy + math.floor((fh - s.h) / 2))
            self.hits[#self.hits + 1] = { x = x + self.width - s.w - S(30), y = fy, w = s.w + S(30), h = fh, kind = "footer_right" }
        end
    end
end

-- true when every cover is resolved (for the home screen's cover poll)
function ListWidget:coversDone()
    if not self.covers then return true end
    for _i, r in ipairs(self._rows or {}) do
        local fp = r.src.fp
        if fp and KL.coverBB(fp, self.thumb_w, self.thumb_h) == nil and Config.cover_extraction_pending then
            return false
        end
    end
    return true
end

function ListWidget:free()
    for _i, r in ipairs(self._rows or {}) do
        r.title:free()
        if r.sub then r.sub:free() end
        if r.right then r.right:free() end
    end
    if self._fl then self._fl:free() end
    if self._fr then self._fr:free() end
end

-- ---------------------------------------------------------------------------
-- Hit testing shared by every card
-- ---------------------------------------------------------------------------
function KL.hitAt(w, pos)
    if not (pos and w and w.hits) then return nil end
    -- last match wins: footer links and checkboxes are added after rows
    local found
    for _i, h in ipairs(w.hits) do
        if pos.x >= h.x and pos.x < h.x + h.w and pos.y >= h.y and pos.y < h.y + h.h then found = h end
    end
    return found
end

-- Wraps a painted widget (anything with .hits filled by paintTo) into a
-- tappable card. handlers: tap(hit) → bool, hold(hit) → bool. A hold that
-- returns false is left to the home screen (module settings).
local _card_n = 0
function KL.card(widget, w, h, handlers)
    _card_n = _card_n + 1
    local tap_ev, hold_ev = "TapKuiCard" .. _card_n, "HoldKuiCard" .. _card_n
    local card = InputContainer:new{
        dimen = Geom:new{ w = w, h = h },
        [1]   = widget,
    }
    card.ges_events = {
        [tap_ev]  = { GestureRange:new{ ges = "tap",  range = function() return card.dimen end } },
        [hold_ev] = { GestureRange:new{ ges = "hold", range = function() return card.dimen end } },
    }
    card["on" .. tap_ev] = function(_self, _args, ges)
        local hit = KL.hitAt(widget, ges and ges.pos)
        if handlers.tap then
            local r = handlers.tap(hit, ges)
            if r ~= nil then return r end
        end
        return hit ~= nil
    end
    card["on" .. hold_ev] = function(_self, _args, ges)
        if not handlers.hold then return false end
        local hit = KL.hitAt(widget, ges and ges.pos)
        return handlers.hold(hit, ges) and true or false
    end
    card._kui_widget = widget
    return card
end

-- Opens a row's book the usual way (tap on a book).
function KL.openRow(ctx, row)
    if not (row and row.fp) then return false end
    if lfs.attributes(row.fp, "mode") ~= "file" then return false end
    if ctx and ctx.open_fn then ctx.open_fn(row.fp) return true end
    return false
end

-- Long press on a book row: the book menu, when the module's "Long Press"
-- setting says so (the same setting as the cover rows).
function KL.holdRow(ctx, mod_id, row)
    if not (row and row.fp and ctx and ctx.hold_fn) then return false end
    if Config.getCoverHoldMode(mod_id, ctx.pfx) ~= "book_dialog" then return false end
    ctx.hold_fn(row.fp, mod_id)
    return true
end

-- ---------------------------------------------------------------------------
-- Tiles: a row of numbers with grey captions, split by thin rules
-- ---------------------------------------------------------------------------
-- tiles: { { value = "4,646", caption = "books", sub = "13.5 GB free"?, key = any }, … }
local TilesWidget = Widget:extend{ width = 0, height = 0 }
KL.TilesWidget = TilesWidget

-- Columns × rows for n tiles in `width`: as many per row as fit at ~110px
-- (scaled) each, then balanced (4 tiles that don't fit go 2 + 2, not 3 + 1).
function KL.tilesGrid(width, n)
    n = math.max(1, n)
    local fit = math.max(1, math.floor(width / S(110)))
    local cols = math.min(n, fit)
    local rows = math.ceil(n / cols)
    cols = math.ceil(n / rows)
    return cols, rows
end

function KL.tilesHeight(has_sub, rows)
    local vh = KL.lineHeight(Font:getFace(SUIStyle.FACE_BOLD, SUIStyle.FS_TITLE))
    local ch = KL.lineHeight(KL.subFace())
    return (vh + ch * (has_sub and 2 or 1) + S(20)) * (rows or 1)
end

function TilesWidget:getSize() return Geom:new{ w = self.width, h = self.height } end

function TilesWidget:init()
    local c = KL.colors()
    local n = math.max(1, #self.tiles)
    self.cols, self.rows = KL.tilesGrid(self.width, n)
    self.cell_w = math.floor(self.width / self.cols)
    self.cell_h = math.floor(self.height / self.rows)
    local inner = math.max(S(20), self.cell_w - S(16))
    local vface = Font:getFace(SUIStyle.FACE_BOLD, SUIStyle.FS_TITLE)
    self._t = {}
    for i, t in ipairs(self.tiles) do
        self._t[i] = {
            src = t,
            value = TextWidget:new{ text = t.value or "—", face = vface, fgcolor = c.text,
                max_width = inner, truncate_with_ellipsis = true },
            caption = TextWidget:new{ text = t.caption or "", face = KL.subFace(), fgcolor = c.sub,
                max_width = inner, truncate_with_ellipsis = true },
            sub = t.sub and TextWidget:new{ text = t.sub, face = KL.subFace(), fgcolor = c.sub,
                max_width = inner, truncate_with_ellipsis = true } or nil,
        }
    end
end

function TilesWidget:paintTo(bb, x, y)
    self.dimen = Geom:new{ x = x, y = y, w = self.width, h = self.height }
    local c = KL.colors()
    self.hits = {}
    local cols = self.cols
    for i, t in ipairs(self._t) do
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        local cx = x + col * self.cell_w
        local cy = y + row * self.cell_h
        local pad = (col == 0) and S(2) or S(12)
        local vs, cs = t.value:getSize(), t.caption:getSize()
        local block = vs.h + cs.h + (t.sub and t.sub:getSize().h or 0)
        local ty = cy + math.floor((self.cell_h - block) / 2)
        t.value:paintTo(bb, cx + pad, ty)
        t.caption:paintTo(bb, cx + pad, ty + vs.h)
        if t.sub then t.sub:paintTo(bb, cx + pad, ty + vs.h + cs.h) end
        if t.src.bar then
            -- a small usage bar under the caption block (e.g. storage)
            local bw = math.min(self.cell_w - pad - S(12), S(80))
            KL.paintBar(bb, cx + pad, ty + block + S(4), bw, S(3), t.src.bar)
        end
        if col < cols - 1 and i < #self._t then
            bb:paintRect(cx + self.cell_w - 1, cy + S(8), 1, self.cell_h - S(16), c.rule)
        end
        if row > 0 and col == 0 then
            bb:paintRect(x, cy, self.width, 1, c.rule)
        end
        self.hits[#self.hits + 1] = { x = cx, y = cy, w = self.cell_w, h = self.cell_h, kind = "tile", tile = t.src, index = i }
    end
end

function TilesWidget:free()
    for _i, t in ipairs(self._t or {}) do
        t.value:free(); t.caption:free()
        if t.sub then t.sub:free() end
    end
end

-- ---------------------------------------------------------------------------
-- "See all": every book of a list, full screen (KOReader's own menu).
-- ---------------------------------------------------------------------------
function KL.showBookMenu(title, fps, ctx)
    local Menu = require("ui/widget/menu")
    local UIManager = require("ui/uimanager")
    local menu
    local items = {}
    for _i, fp in ipairs(fps or {}) do
        local t, a = KL.bookMeta(fp)
        local status, pct = KL.bookStatus(fp)
        local mandatory
        if status == "complete" then mandatory = require("infra/sui_i18n").translate("Finished")
        elseif pct and pct > 0 then mandatory = KL.fmtPct(pct) end
        local _fp = fp
        items[#items + 1] = {
            text = a and (t .. "  —  " .. a) or t,
            mandatory = mandatory,
            callback = function()
                UIManager:close(menu)
                if ctx and ctx.open_fn then ctx.open_fn(_fp) end
            end,
        }
    end
    menu = Menu:new{
        title = title,
        item_table = items,
        covers_fullscreen = true,
        is_borderless = true,
        is_popout = false,
        width = Screen:getWidth(),
        height = Screen:getHeight(),
    }
    UIManager:show(menu)
end

-- ---------------------------------------------------------------------------
-- Footer-only widget (a single "+  Add …  /  See all ›" line), for empty
-- states that still look like the TBR's "Plan your December TBR".
-- ---------------------------------------------------------------------------
function KL.emptyList(width, left, right)
    return ListWidget:new{ width = width, height = S(KL.FOOT_H), rows = {}, footer = { left = left, right = right } }
end

return KL
