--[[
    ac_testbench - logger

    Records every test action with: timestamp, server player id, name, all
    identifiers, the action, its parameters and the validation result.
]]

Logger = {}

local function jsonEncodeSafe(tbl)
    local ok, str = pcall(json.encode, tbl)
    if ok then return str end
    return '{"error":"json_encode_failed"}'
end

-- Collect every identifier the server knows for this player.
local function getIdentifiers(src)
    local ids = {}
    local num = GetNumPlayerIdentifiers(src) or 0
    for i = 0, num - 1 do
        local id = GetPlayerIdentifier(src, i)
        if id then
            local kind = id:match('^(%a+):') or 'unknown'
            ids[kind] = id
        end
    end
    return ids
end

local function appendToFile(line)
    if not Config.Logging.toFile then return end
    local res = GetCurrentResourceName()
    local existing = LoadResourceFile(res, Config.Logging.fileName) or ''
    SaveResourceFile(res, Config.Logging.fileName, existing .. line .. '\n', -1)
end

local function postWebhook(record)
    local url = Config.Logging.webhook
    if not url or url == '' then return end
    local content = ('`[%s]` **%s** by **%s** (id %s) -> **%s**\n```%s```')
        :format(record.timestampISO, record.action, record.playerName,
                record.playerId, record.result, jsonEncodeSafe(record.params))
    PerformHttpRequest(url, function() end, 'POST',
        json.encode({ content = content }),
        { ['Content-Type'] = 'application/json' })
end

-- result: 'ALLOWED' | 'DENIED' | 'INVALID' | string
-- reason: optional human-readable reason
function Logger.log(src, action, params, result, reason)
    local now = os.time()
    local record = {
        timestamp      = now,
        timestampISO   = os.date('!%Y-%m-%dT%H:%M:%SZ', now),
        playerId       = src,                                   -- server id
        playerName     = (src and src > 0) and GetPlayerName(src) or 'console/system',
        identifiers    = (src and src > 0) and getIdentifiers(src) or {},
        action         = action,
        params         = params or {},
        result         = result,
        reason         = reason or '',
    }

    if Config.Logging.toConsole then
        print(('[ac_testbench] %s | id=%s name=%s | action=%s | result=%s | %s')
            :format(record.timestampISO, record.playerId, record.playerName,
                    record.action, record.result,
                    reason and ('reason=' .. reason) or jsonEncodeSafe(params)))
    end

    appendToFile(jsonEncodeSafe(record))
    postWebhook(record)

    return record
end
