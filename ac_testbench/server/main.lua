--[[
    ac_testbench - server (authoritative)

    Every test action enters here. The server:
      1. confirms the resource is allowed to run on THIS server,
      2. authorizes the player (ACE + identifier allow-list),
      3. validates the request against Config.Validation,
      4. rate-limits,
      5. logs the outcome,
      6. only then asks the client to perform the (purely cosmetic/local)
         visual part of the test.

    Nothing here trusts client input. There is no path that bypasses
    validation -- that is the whole point of an anti-cheat test bench.
]]

-- ---------------------------------------------------------------------------
-- Server lock: refuse to run anywhere but your server.
-- ---------------------------------------------------------------------------
local SERVER_LOCKED = true

CreateThread(function()
    local key = GetConvar(Config.ServerLockConvar, '')
    if key == '' or key == 'change-me-to-a-long-random-secret' then
        print('^1[ac_testbench] REFUSING TO START: convar "' ..
            Config.ServerLockConvar .. '" is not set to a private value.^0')
        print('^3[ac_testbench] Add to server.cfg: set ' ..
            Config.ServerLockConvar .. ' "<your-long-random-secret>"^0')
        return
    end

    -- Optional server-hash allow-list.
    local licenseKey = GetConvar('sv_licenseKey', '')
    local hash = #Config.AllowedServerHashes > 0 and licenseKey or nil
    if hash and not Config.AllowedServerHashes[hash] then
        print('^1[ac_testbench] REFUSING TO START: this server is not in AllowedServerHashes.^0')
        return
    end

    SERVER_LOCKED = false
    print('^2[ac_testbench] Test bench armed on this server. Admin-only, server-validated, logged.^0')
end)

-- ---------------------------------------------------------------------------
-- Authorization
-- ---------------------------------------------------------------------------
local function isAuthorized(src)
    if SERVER_LOCKED then return false, 'resource_locked' end
    if not src or src <= 0 then return false, 'no_source' end

    -- ACE permission
    if not IsPlayerAceAllowed(src, Config.AcePermission) then
        return false, 'missing_ace:' .. Config.AcePermission
    end

    -- Optional identifier allow-list (defense in depth)
    if #Config.AdminIdentifiers > 0 then
        local allow = {}
        for _, id in ipairs(Config.AdminIdentifiers) do allow[id] = true end
        local ok = false
        local num = GetNumPlayerIdentifiers(src) or 0
        for i = 0, num - 1 do
            if allow[GetPlayerIdentifier(src, i)] then ok = true break end
        end
        if not ok then return false, 'not_in_admin_allowlist' end
    end

    return true
end

-- ---------------------------------------------------------------------------
-- Rate limiting
-- ---------------------------------------------------------------------------
local buckets = {} -- [src] = { count = n, windowStart = ms }

local function rateOk(src)
    if not Config.RateLimit.enabled then return true end
    local now = GetGameTimer()
    local b = buckets[src]
    if not b or (now - b.windowStart) > Config.RateLimit.windowMs then
        buckets[src] = { count = 1, windowStart = now }
        return true
    end
    b.count = b.count + 1
    return b.count <= Config.RateLimit.maxActions
end

AddEventHandler('playerDropped', function()
    buckets[source] = nil
end)

-- ---------------------------------------------------------------------------
-- Validators (return ok, sanitizedParams, reason)
-- ---------------------------------------------------------------------------
local function num(v) return type(v) == 'number' and v == v and v or nil end -- v==v rejects NaN

local Validators = {}

function Validators.teleport(p)
    local b = Config.Validation.teleport
    local x, y, z = num(p.x), num(p.y), num(p.z)
    if not (x and y and z) then return false, nil, 'coords_not_numeric' end
    if x < b.minX or x > b.maxX or y < b.minY or y > b.maxY
       or z < b.minZ or z > b.maxZ then
        return false, nil, 'coords_out_of_bounds'
    end
    return true, { x = x + 0.0, y = y + 0.0, z = z + 0.0 }
end

function Validators.noclip(p)
    if type(p.enabled) ~= 'boolean' then return false, nil, 'enabled_not_boolean' end
    return true, { enabled = p.enabled }
end

function Validators.vehicle(p)
    local model = type(p.model) == 'string' and p.model:lower() or nil
    if not model then return false, nil, 'model_not_string' end
    if not Config.Validation.vehicles[model] then
        return false, nil, 'model_not_allowed'
    end
    return true, { model = model }
end

function Validators.weapon(p)
    local weapon = type(p.weapon) == 'string' and p.weapon:upper() or nil
    if not weapon then return false, nil, 'weapon_not_string' end
    if not Config.Validation.weapons[weapon] then
        return false, nil, 'weapon_not_allowed'
    end
    local ammo = num(p.ammo) or 0
    ammo = math.max(0, math.min(math.floor(ammo), Config.Validation.maxAmmo))
    return true, { weapon = weapon, ammo = ammo }
end

function Validators.money(p)
    local m = Config.Validation.money
    local amount = num(p.amount)
    if not amount then return false, nil, 'amount_not_numeric' end
    amount = math.floor(amount)
    -- For the money probe an out-of-range value is a *failed* test result:
    -- your real economy/anti-cheat should reject it. We surface that clearly.
    if amount < m.min or amount > m.max then
        return false, { amount = amount }, 'amount_out_of_bounds'
    end
    return true, { amount = amount }
end

-- ---------------------------------------------------------------------------
-- Central request handler
-- ---------------------------------------------------------------------------
-- actionType -> { validator, clientEvent (optional cosmetic callback) }
local Actions = {
    teleport = { validator = Validators.teleport, clientEvent = 'ac_testbench:client:doTeleport' },
    noclip   = { validator = Validators.noclip,   clientEvent = 'ac_testbench:client:doNoclip' },
    vehicle  = { validator = Validators.vehicle,  clientEvent = 'ac_testbench:client:doVehicle' },
    weapon   = { validator = Validators.weapon,   clientEvent = 'ac_testbench:client:doWeapon' },
    money    = { validator = Validators.money,    clientEvent = nil }, -- pure server probe
}

local function handle(src, actionType, rawParams)
    local def = Actions[actionType]
    if not def then
        Logger.log(src, actionType or 'unknown', rawParams, 'INVALID', 'unknown_action')
        return
    end

    -- 1) authorize
    local authed, why = isAuthorized(src)
    if not authed then
        Logger.log(src, actionType, rawParams, 'DENIED', why)
        TriggerClientEvent('ac_testbench:client:result', src, actionType, false, why)
        return
    end

    -- 2) rate limit
    if not rateOk(src) then
        Logger.log(src, actionType, rawParams, 'DENIED', 'rate_limited')
        TriggerClientEvent('ac_testbench:client:result', src, actionType, false, 'rate_limited')
        return
    end

    -- 3) validate
    local ok, params, reason = def.validator(rawParams or {})
    if not ok then
        Logger.log(src, actionType, params or rawParams, 'INVALID', reason)
        TriggerClientEvent('ac_testbench:client:result', src, actionType, false, reason)
        return
    end

    -- 4) log success and perform cosmetic/local part
    Logger.log(src, actionType, params, 'ALLOWED')
    if def.clientEvent then
        TriggerClientEvent(def.clientEvent, src, params)
    end
    TriggerClientEvent('ac_testbench:client:result', src, actionType, true, 'ok')
end

-- Single entry event. Client sends only {action, params}; server decides all.
RegisterNetEvent('ac_testbench:server:request', function(actionType, params)
    handle(source, actionType, params)
end)

-- ---------------------------------------------------------------------------
-- Authorize opening the menu (client never self-authorizes)
-- ---------------------------------------------------------------------------
RegisterNetEvent('ac_testbench:server:requestOpen', function()
    local src = source
    local authed, why = isAuthorized(src)
    Logger.log(src, 'open_menu', {}, authed and 'ALLOWED' or 'DENIED', why)
    TriggerClientEvent('ac_testbench:client:openResult', src, authed == true)
end)

-- Console-side command to authorize a player (handy on a test server).
RegisterCommand('actestbench_open', function(source)
    if source > 0 then
        TriggerEvent('ac_testbench:server:requestOpen')
    end
end, false)
