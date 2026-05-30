--[[
    ac_testbench - client

    The client is "dumb": it renders the NUI menu and, ONLY after the server
    has authorized + validated + logged a request, performs the local/cosmetic
    part of the test (move the ped, toggle a free-cam, spawn an allowed vehicle,
    give an allowed weapon). It never decides authorization itself.
]]

local menuOpen = false

local function setMenu(state)
    menuOpen = state
    SetNuiFocus(state, state)
    SendNUIMessage({ action = 'setVisible', visible = state })
end

-- Open command: ask the SERVER whether this player may open the menu.
RegisterCommand(Config.OpenCommand, function()
    TriggerServerEvent('ac_testbench:server:requestOpen')
end, false)

RegisterNetEvent('ac_testbench:client:openResult', function(allowed)
    if allowed then
        setMenu(true)
    else
        SendNUIMessage({ action = 'denied', message = 'Not authorized (server denied).' })
    end
end)

-- Close from NUI
RegisterNUICallback('close', function(_, cb)
    setMenu(false)
    cb('ok')
end)

-- Generic NUI -> server bridge. The NUI can only ask; the server decides.
RegisterNUICallback('action', function(data, cb)
    -- data = { type = 'teleport'|'noclip'|'vehicle'|'weapon'|'money', params = {...} }
    if type(data) == 'table' and type(data.type) == 'string' then
        TriggerServerEvent('ac_testbench:server:request', data.type, data.params or {})
    end
    cb('ok')
end)

-- Surface server results back into the NUI log panel.
RegisterNetEvent('ac_testbench:client:result', function(actionType, success, reason)
    SendNUIMessage({
        action = 'result',
        type = actionType,
        success = success,
        reason = reason,
    })
end)

-- ESC to close
CreateThread(function()
    while true do
        Wait(0)
        if menuOpen then
            if IsControlJustReleased(0, 322) then -- ESC
                setMenu(false)
            end
        else
            Wait(250)
        end
    end
end)

-- ===========================================================================
-- Cosmetic / local test effects (only run after server authorization)
-- ===========================================================================

RegisterNetEvent('ac_testbench:client:doTeleport', function(p)
    local ped = PlayerPedId()
    -- Resolve ground Z to avoid falling through the map during the test.
    SetEntityCoordsNoOffset(ped, p.x + 0.0, p.y + 0.0, p.z + 0.0, false, false, false)
end)

-- NoClip simulation: a local free-cam style movement. Purely client-side
-- visual test of how your anti-cheat reacts to abnormal client movement.
local noclip = false
RegisterNetEvent('ac_testbench:client:doNoclip', function(p)
    noclip = p.enabled and true or false
    local ped = PlayerPedId()
    SetEntityInvincible(ped, noclip)
    FreezeEntityPosition(ped, noclip)
    SetEntityVisible(ped, not noclip, false)
end)

CreateThread(function()
    while true do
        if noclip then
            Wait(0)
            local ped = PlayerPedId()
            local speed = 1.0
            if IsControlPressed(0, 21) then speed = 3.0 end -- LSHIFT
            local x, y, z = table.unpack(GetEntityCoords(ped))
            local dx, dy, dz = 0.0, 0.0, 0.0
            local heading = GetGameplayCamRot(2)
            local rad = math.rad(heading.z)
            if IsControlPressed(0, 32) then -- W
                dx = dx - math.sin(rad) * speed; dy = dy + math.cos(rad) * speed
            end
            if IsControlPressed(0, 33) then -- S
                dx = dx + math.sin(rad) * speed; dy = dy - math.cos(rad) * speed
            end
            if IsControlPressed(0, 34) then dx = dx - math.cos(rad) * speed; dy = dy - math.sin(rad) * speed end -- A
            if IsControlPressed(0, 35) then dx = dx + math.cos(rad) * speed; dy = dy + math.sin(rad) * speed end -- D
            if IsControlPressed(0, 22) then dz = dz + speed end -- SPACE up
            if IsControlPressed(0, 36) then dz = dz - speed end -- CTRL down
            SetEntityCoordsNoOffset(ped, x + dx, y + dy, z + dz, false, false, false)
        else
            Wait(250)
        end
    end
end)

RegisterNetEvent('ac_testbench:client:doVehicle', function(p)
    local model = GetHashKey(p.model)
    RequestModel(model)
    local timeout = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < timeout do Wait(10) end
    if not HasModelLoaded(model) then return end
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local veh = CreateVehicle(model, coords.x, coords.y, coords.z, GetEntityHeading(ped), true, false)
    SetPedIntoVehicle(ped, veh, -1)
    SetModelAsNoLongerNeeded(model)
end)

RegisterNetEvent('ac_testbench:client:doWeapon', function(p)
    local ped = PlayerPedId()
    GiveWeaponToPed(ped, GetHashKey(p.weapon), p.ammo or 0, false, true)
end)
