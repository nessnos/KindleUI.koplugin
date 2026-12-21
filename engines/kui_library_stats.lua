-- kui_library_stats.lua — KindleUI
-- Library numbers for Reading Stats' "Library — …" items: books in the
-- library, authors and series in the library's index, free space.
-- Worked out once each time Home opens, and only the ones asked for.

local LS = {}

local _cache, _gen = {}, nil

local function generation()
    local ok, SE = pcall(require, "engines/sui_screen_engine")
    return ok and SE and SE.open_generation or 0
end

local function cached(key, fn)
    local gen = generation()
    if _gen ~= gen then _cache, _gen = {}, gen end
    local v = _cache[key]
    if v == nil then
        local ok, got = pcall(fn)
        v = ok and got or false
        _cache[key] = v
    end
    return v or nil
end

function LS.invalidate() _cache = {} end

function LS.books()
    return cached("books", function()
        local Scan = require("engines/sui_library_scan")
        local home = Scan.resolveHomeDir()
        return home and #Scan.getFileList(home) or 0
    end) or 0
end

function LS.meta(kind)
    return cached("meta_" .. kind, function()
        local Tiles = require("engines/kui_kobo_tiles")
        return #Tiles.listMetaValues(kind)
    end) or 0
end

-- { available = bytes, total = bytes } or nil
function LS.storage()
    return cached("storage", function()
        local util = require("util")
        local Device = require("device")
        if type(util.diskUsage) ~= "function" then return false end
        local u = util.diskUsage(Device.home_dir or "/")
        if not (u and type(u.available) == "number" and u.available > 0) then return false end
        return u
    end)
end

function LS.fmtCount(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end

function LS.fmtSize(bytes)
    local gb = bytes / 1024 / 1024 / 1024
    if gb >= 100 then return string.format("%d GB", math.floor(gb + 0.5)) end
    if gb >= 1 then return (string.format("%.1f GB", gb):gsub("%.0 GB", " GB")) end
    return string.format("%d MB", math.floor(bytes / 1024 / 1024 + 0.5))
end

-- Fills the stats table with the library fields the selected ids need.
local LIB_IDS = { lib_books = true, lib_authors = true, lib_series = true, lib_free = true }
LS.IDS = LIB_IDS

function LS.fill(stats, stat_ids)
    for _i, id in ipairs(stat_ids or {}) do
        if id == "lib_books" then stats.lib_books = LS.books()
        elseif id == "lib_authors" then stats.lib_authors = LS.meta("author")
        elseif id == "lib_series" then stats.lib_series = LS.meta("series")
        elseif id == "lib_free" then
            local u = LS.storage()
            stats.lib_free = u and LS.fmtSize(u.available) or "—"
            stats.lib_used = u and u.total and u.total > 0 and (1 - u.available / u.total) or nil
        end
    end
    return stats
end

return LS
