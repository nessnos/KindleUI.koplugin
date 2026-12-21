-- module_this_week.lua — KindleUI
-- Home screen module: your reading this week, day by day.
--
-- Drawn like the Monthly TBR: the title with a grey summary under it
-- ("4h 12m read · 12-day streak"), then seven bars, Monday → Sunday, the
-- time over each bar and the day under it (today in bold, underlined).
-- The footer line says your best day on the left and the daily average on
-- the right, like the TBR's "+ Add books" line.
--
--   tap → Reading Insights (or the Streak Manager when tapping the footer)
--
-- Data: the Reading statistics database (engines/sui_heatmap_data.lua) and
-- the shared stats provider (streak, averages).

local Device   = require("device")
local Font     = require("ui/font")
local Geom     = require("ui/geometry")
local TextWidget = require("ui/widget/textwidget")
local Widget   = require("ui/widget/widget")
local Screen   = Device.screen
local _        = require("infra/sui_i18n").translate
local N_       = require("infra/sui_i18n").ngettext

local Config      = require("infra/sui_config")
local SUISettings = require("infra/sui_store")
local SUIStyle    = require("features/sui_style")
local KL          = require("engines/kui_list")

local M = {}

M.id          = "this_week"
M.name        = _("This Week")
M.label       = _("This Week")
M.enabled_key = "this_week_enabled"
M.default_on  = false
-- the screen engine opens the statistics database and fetches the shared
-- stats (streak, averages) when a module asks for them
M.needs       = { db = true, stats = true }

local S = KL.S
local SETTING_RANGE = "this_week_range"   -- "week" (Mon–Sun) | "last7"
local SETTING_FOOT  = "this_week_footer"

local function range(pfx) return SUISettings:readSetting(pfx .. SETTING_RANGE) or "week" end
local function showFooter(pfx) return SUISettings:readSetting(pfx .. SETTING_FOOT) ~= false end

local DAY_LETTERS = { _("Mon"), _("Tue"), _("Wed"), _("Thu"), _("Fri"), _("Sat"), _("Sun") }

-- ---------------------------------------------------------------------------
-- Data
-- ---------------------------------------------------------------------------
-- { days = { {label, secs, today, future}, ×7 }, total, best_i, max }
local function weekData(ctx)
    local pfx = (ctx and ctx.pfx) or "simpleui_hs_"
    local now = os.time()
    local t = os.date("*t", now)
    local first
    if range(pfx) == "last7" then
        first = os.time{ year = t.year, month = t.month, day = t.day - 6, hour = 12 }
    else
        local wd = (t.wday + 5) % 7     -- 0 = Monday
        first = os.time{ year = t.year, month = t.month, day = t.day - wd, hour = 12 }
    end
    local data = {}
    local ok_hd, HD = pcall(require, "engines/sui_heatmap_data")
    if ok_hd and HD then
        local ok, d = pcall(HD.getDailyReadingData, first, first + 6 * 86400, ctx and ctx.db_conn)
        if ok and type(d) == "table" then data = d end
    end
    local today = os.date("%Y-%m-%d", now)
    local out = { days = {}, total = 0, max = 0, best_i = nil }
    for i = 0, 6 do
        local ts = first + i * 86400
        local key = os.date("%Y-%m-%d", ts)
        local secs = data[key] or 0
        local wd = (os.date("*t", ts).wday + 5) % 7 + 1   -- 1 = Monday
        out.days[i + 1] = {
            label = DAY_LETTERS[wd], secs = secs,
            today = key == today, future = key > today,
        }
        out.total = out.total + secs
        if secs > out.max then out.max = secs; out.best_i = i + 1 end
    end
    return out
end

-- ---------------------------------------------------------------------------
-- Label row
-- ---------------------------------------------------------------------------
function M.label_func(ctx)
    local pfx = (ctx and ctx.pfx) or "simpleui_hs_"
    return range(pfx) == "last7" and _("Last 7 Days") or _("This Week")
end

function M.label_sub_func(ctx)
    local wk = weekData(ctx)
    local parts = { string.format(_("%s read"), KL.fmtTime(wk.total)) }
    local st = ctx and ctx.stats
    local streak = st and tonumber(st.streak) or 0
    if streak > 0 then
        parts[#parts + 1] = string.format(N_("%d-day streak", "%d-day streak", streak), streak)
    end
    return table.concat(parts, " · ")
end

-- ---------------------------------------------------------------------------
-- Widget
-- ---------------------------------------------------------------------------
local CHART_H = 64     -- tallest bar
local BAR_MIN = 3      -- a day with any reading is at least this tall

local function heights(pfx)
    local cap = KL.lineHeight(KL.subFace())
    local chart = cap + S(4) + S(CHART_H) + S(6) + cap + S(4)
    local foot = showFooter(pfx) and S(KL.FOOT_H) or 0
    return chart, foot
end

local WeekWidget = Widget:extend{ width = 0, height = 0 }

function WeekWidget:getSize() return Geom:new{ w = self.width, h = self.height } end

function WeekWidget:init()
    local c = KL.colors()
    local sub = KL.subFace()
    local bold = Font:getFace(SUIStyle.FACE_BOLD, SUIStyle.FS_CAPTION)
    self._days = {}
    local col_w = math.floor(self.width / 7)
    for i, d in ipairs(self.week.days) do
        self._days[i] = {
            d = d,
            day = TextWidget:new{ text = d.label, face = d.today and bold or sub,
                fgcolor = d.future and c.sub or c.text, max_width = col_w },
            time = d.secs > 0 and TextWidget:new{ text = KL.fmtTime(d.secs), face = sub,
                fgcolor = c.sub, max_width = col_w } or nil,
        }
    end
    if self.footer then
        self._fl = self.footer.left and TextWidget:new{ text = self.footer.left, face = sub, fgcolor = c.text,
            max_width = math.floor(self.width * 0.55), truncate_with_ellipsis = true } or nil
        self._fr = self.footer.right and TextWidget:new{ text = self.footer.right, face = sub, fgcolor = c.sub,
            max_width = math.floor(self.width * 0.45), truncate_with_ellipsis = true } or nil
    end
end

function WeekWidget:paintTo(bb, x, y)
    self.dimen = Geom:new{ x = x, y = y, w = self.width, h = self.height }
    local c = KL.colors()
    local cap = KL.lineHeight(KL.subFace())
    local col_w = math.floor(self.width / 7)
    local bar_w = math.min(math.floor(col_w * 0.46), S(30))
    local chart_top = y + cap + S(4)
    local chart_bottom = chart_top + S(CHART_H)
    local max = math.max(self.week.max, 1)
    local ok_hw, HW = pcall(require, "engines/sui_heatmap_widgets")
    local r = math.max(1, math.floor(bar_w / 5))
    for i, e in ipairs(self._days) do
        local d = e.d
        local cx = x + (i - 1) * col_w
        local bx = cx + math.floor((col_w - bar_w) / 2)
        -- the bar: black for days you read, a short grey stub otherwise
        local bh, color
        if d.secs > 0 then
            bh = math.max(S(BAR_MIN), math.floor(S(CHART_H) * d.secs / max + 0.5))
            color = d.today and c.text or SUIStyle.COLOR.gray
            if i == self.week.best_i then color = c.text end
        else
            bh = S(BAR_MIN)
            color = c.track
        end
        local by = chart_bottom - bh
        if ok_hw and HW.smoothSquare and bh > 2 * r then
            HW.smoothSquare(bb, bx, by, bar_w, bh, r, color)
        else
            bb:paintRect(bx, by, bar_w, bh, color)
        end
        if e.time then
            local ts = e.time:getSize()
            e.time:paintTo(bb, cx + math.floor((col_w - ts.w) / 2), by - S(4) - ts.h)
        end
        local ds = e.day:getSize()
        local dy = chart_bottom + S(6)
        e.day:paintTo(bb, cx + math.floor((col_w - ds.w) / 2), dy)
        if d.today then
            bb:paintRect(cx + math.floor((col_w - ds.w) / 2), dy + ds.h, ds.w, math.max(1, S(2)), c.text)
        end
    end
    self.hits = { { x = x, y = y, w = self.width, h = self.chart_h, kind = "chart" } }
    if self.footer then
        local fy = y + self.chart_h
        local fh = S(KL.FOOT_H)
        bb:paintRect(x, fy, self.width, 1, c.rule)
        if self._fl then
            local s = self._fl:getSize()
            self._fl:paintTo(bb, x + S(2), fy + math.floor((fh - s.h) / 2))
        end
        if self._fr then
            local s = self._fr:getSize()
            self._fr:paintTo(bb, x + self.width - s.w - S(2), fy + math.floor((fh - s.h) / 2))
        end
        self.hits[#self.hits + 1] = { x = x, y = fy, w = self.width, h = fh, kind = "footer" }
    end
end

function WeekWidget:free()
    for _i, e in ipairs(self._days or {}) do
        e.day:free()
        if e.time then e.time:free() end
    end
    if self._fl then self._fl:free() end
    if self._fr then self._fr:free() end
end

local function openInsights()
    local ok, SW = pcall(require, "screens/sui_stats_windows")
    if ok and SW and SW.showReadingInsightsWindow then
        if SW.showLoadingNotice then SW.showLoadingNotice() end
        SW.showReadingInsightsWindow()
        return
    end
    local ok_hp, HP = pcall(require, "screens/sui_heatmap_popup")
    if ok_hp and HP and HP.show then HP.show() end
end

local function openStreak()
    local ok, SW = pcall(require, "screens/sui_stats_windows")
    if ok and SW and SW.showStreakManagerWindow then
        if SW.showLoadingNotice then SW.showLoadingNotice() end
        SW.showStreakManagerWindow()
        return
    end
    openInsights()
end

local function footerTexts(wk, ctx)
    local left, right
    if wk.best_i and wk.max > 0 then
        local d = wk.days[wk.best_i]
        left = string.format(_("Best day: %s · %s"), d.label, KL.fmtTime(d.secs))
    else
        left = _("No reading yet — a few pages count!")
    end
    local st = ctx and ctx.stats
    if st and (st.avg_secs or 0) > 0 then
        right = string.format(_("Avg %s a day  ›"), KL.fmtTime(st.avg_secs))
    else
        right = _("Insights  ›")
    end
    return left, right
end

function M.build(w, ctx)
    local pfx = (ctx and ctx.pfx) or "simpleui_hs_"
    Config.applyLabelToggle(M, _("This Week"))
    local wk = weekData(ctx)
    local chart_h, foot_h = heights(pfx)
    local footer
    if foot_h > 0 then
        local l, r = footerTexts(wk, ctx)
        footer = { left = l, right = r }
    end
    local h = chart_h + foot_h
    local ww = WeekWidget:new{ width = w, height = h, week = wk, footer = footer, chart_h = chart_h }
    return KL.card(ww, w, h, {
        tap = function(hit)
            if hit and hit.kind == "footer" then openStreak() else openInsights() end
            return true
        end,
    })
end

function M.getHeight(ctx)
    local chart_h, foot_h = heights((ctx and ctx.pfx) or "simpleui_hs_")
    return chart_h + foot_h
end

function M.getMenuItems(ctx_menu)
    local pfx = ctx_menu.pfx
    local _lc = ctx_menu._
    local refresh = ctx_menu.refresh
    return {
        Config.makeRadioSubmenuItem{
            text    = _lc("Days Shown"),
            options = {
                { value = "week",  label = _lc("This Week (Monday to Sunday)") },
                { value = "last7", label = _lc("Last 7 Days") },
            },
            get     = function() return range(pfx) end,
            set     = function(v) SUISettings:saveSetting(pfx .. SETTING_RANGE, v) end,
            refresh = refresh,
        },
        {
            text           = _lc("Show Best Day and Average"),
            checked_func   = function() return showFooter(pfx) end,
            keep_menu_open = true,
            separator      = true,
            callback       = function()
                SUISettings:saveSetting(pfx .. SETTING_FOOT, not showFooter(pfx))
                refresh()
            end,
        },
        Config.makeLabelToggleItem(M.id, _("This Week"), refresh, _lc),
    }
end

return M
