--[[
    ac_testbench - configuration (shared)

    This resource is an ADMIN test bench. Everything below is designed so the
    test bench only ever runs on YOUR server, only for explicitly authorized
    admins, and so that every action passes through server-side validation.
]]

Config = {}

-- ---------------------------------------------------------------------------
-- 1) SERVER LOCK
-- ---------------------------------------------------------------------------
-- The resource refuses to start unless the convar below is set to the secret
-- value you choose in server.cfg. This is a guard so the resource cannot be
-- copied to a foreign server and "just work".
--
--   set ac_testbench_key "change-me-to-a-long-random-secret"
--
Config.ServerLockConvar = 'ac_testbench_key'

-- Optional extra lock: list of server endpoints / license keys (sv_licenseKey
-- hash) that are allowed to run this. Leave empty to rely only on the convar.
-- You can fill this with the value printed by the resource on first start.
Config.AllowedServerHashes = {
    -- ['abcdef0123456789...'] = true,
}

-- ---------------------------------------------------------------------------
-- 2) AUTHORIZATION (who may use the test bench)
-- ---------------------------------------------------------------------------
-- Primary gate: FiveM ACE permission. Recommended. In server.cfg:
--
--   add_ace group.admin actestbench.use allow
--   add_principal identifier.fivem:1234567 group.admin
--
Config.AcePermission = 'actestbench.use'

-- Secondary gate (defense in depth): explicit identifier allow-list. A player
-- must ALSO appear here. Use your own admin identifiers. Empty table = rely on
-- ACE only. Recommended: fill this in for a private test server.
Config.AdminIdentifiers = {
    -- 'license:0000000000000000000000000000000000000000',
    -- 'fivem:1234567',
}

-- ---------------------------------------------------------------------------
-- 3) VALIDATION BOUNDS (server enforces these on every request)
-- ---------------------------------------------------------------------------
Config.Validation = {
    -- Teleport: reject coordinates outside the GTA:V map bounds / sane range.
    teleport = {
        minX = -8000.0, maxX = 8000.0,
        minY = -8000.0, maxY = 8000.0,
        minZ = -500.0,  maxZ = 8000.0,
    },

    -- Vehicle spawn: only models on this allow-list may be spawned.
    vehicles = {
        ['adder']   = true,
        ['kuruma']  = true,
        ['police']  = true,
        ['blista']  = true,
        ['sultan']  = true,
    },

    -- Weapon give: only these weapons, ammo capped.
    weapons = {
        ['WEAPON_PISTOL']        = true,
        ['WEAPON_COMBATPISTOL']  = true,
        ['WEAPON_SMG']           = true,
        ['WEAPON_CARBINERIFLE']  = true,
        ['WEAPON_FLASHLIGHT']    = true,
    },
    maxAmmo = 250,

    -- Money event test: this is the core anti-cheat probe. The server treats
    -- any amount outside [min,max] as a FAILED test (i.e. your hardening
    -- should reject it) and logs it accordingly.
    money = {
        min = 1,
        max = 100000,
    },
}

-- ---------------------------------------------------------------------------
-- 4) RATE LIMITING (per player, per action)
-- ---------------------------------------------------------------------------
Config.RateLimit = {
    enabled = true,
    windowMs = 10000, -- 10s window
    maxActions = 15,  -- max actions per window per player
}

-- ---------------------------------------------------------------------------
-- 5) LOGGING
-- ---------------------------------------------------------------------------
Config.Logging = {
    toConsole = true,
    toFile = true,
    fileName = 'logs/ac_testbench.log', -- JSON-lines, relative to resource
    -- Optional: post each event to a webhook (e.g. Discord). Leave '' to skip.
    webhook = '',
}

-- ---------------------------------------------------------------------------
-- 6) NUI
-- ---------------------------------------------------------------------------
-- Command that asks the SERVER to authorize opening the menu. The client never
-- opens the menu on its own authority.
Config.OpenCommand = 'actestbench'
