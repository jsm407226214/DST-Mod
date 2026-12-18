-- 同步用的紧凑编码：把 {"k3x9":{"e":true,"c":3}} 这种 JSON 压成 "5|k3x9=1.3"
-- 头部是这条通道的版本号，客户端据此判断自己要不要再要一次全量(见 network_rpc 的 RequestFullSync)。
-- 键只用短名(k+3位)或控制项标识(字母数字)，值是数字，所以不需要任何转义。
-- 效果值：0 = 未吞噬；1 = 已吞噬但没有计数；1.<cur> = 已吞噬且计数为 cur
local M = {}

local function Pack(ver, parts)
    return tostring(ver or 0) .. "|" .. table.concat(parts, ",")
end

-- 返回版本号 和 剩余内容；格式不对时版本号为 nil(调用方按“需要全量”处理)
function M.Split(str)
    if type(str) ~= "string" then return nil end
    local sep = string.find(str, "|", 1, true)
    if sep == nil then return nil end
    return tonumber(string.sub(str, 1, sep - 1)), string.sub(str, sep + 1)
end

local function ForEachEntry(body, fn)
    for entry in string.gmatch(body or "", "([^,]+)") do
        local eq = string.find(entry, "=", 1, true)
        if eq ~= nil then
            fn(string.sub(entry, 1, eq - 1), string.sub(entry, eq + 1))
        end
    end
end

function M.EncodeEffects(ver, t)
    local parts = {}
    for key, effect in pairs(t or {}) do
        if effect.e then
            parts[#parts + 1] = key .. (effect.c ~= nil and ("=1." .. tostring(effect.c)) or "=1")
        else
            parts[#parts + 1] = key .. "=0"
        end
    end
    return Pack(ver, parts)
end

function M.DecodeEffects(str)
    local ver, body = M.Split(str)
    local out = {}
    ForEachEntry(body, function(key, value)
        if value == "0" then
            out[key] = { e = false }
        else
            local dot = string.find(value, ".", 1, true)
            if dot ~= nil then
                out[key] = { e = true, c = tonumber(string.sub(value, dot + 1)) }
            else
                out[key] = { e = true }
            end
        end
    end)
    return ver, out
end

function M.EncodeShows(ver, t)
    local parts = {}
    for key, effect in pairs(t or {}) do
        parts[#parts + 1] = key .. "=" .. (effect.s and 1 or 0)
    end
    return Pack(ver, parts)
end

function M.DecodeShows(str)
    local ver, body = M.Split(str)
    local out = {}
    ForEachEntry(body, function(key, value)
        out[key] = { s = tonumber(value) ~= 0 }
    end)
    return ver, out
end

function M.EncodeControls(ver, t)
    local parts = {}
    for key, value in pairs(t or {}) do
        parts[#parts + 1] = key .. "=" .. tostring(tonumber(value) or 0)
    end
    return Pack(ver, parts)
end

function M.DecodeControls(str)
    local ver, body = M.Split(str)
    local out = {}
    ForEachEntry(body, function(key, value)
        out[key] = tonumber(value) or 0
    end)
    return ver, out
end

return M
