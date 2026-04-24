local QBCore = exports['qb-core']:GetCoreObject()
local isBankOpen = false
local isATMOpen = false

-- Create bank zones
function CreateBankZones()
    for k, v in pairs(Config.BankLocations) do
        exports.ox_target:addBoxZone({
            coords = vec3(v.x, v.y, v.z),
            size = vec3(1.5, 1.5, 2),
            rotation = 0,
            debug = false,
            options = {
                {
                    name = 'simple_bank_' .. k,
                    icon = 'fas fa-university',
                    label = 'Open Bank',
                    event = 'simple-bank:openBank'
                },
            },
        })
    end
end

-- Create ATM zones
function CreateATMZones()
    Citizen.CreateThread(function()
        while true do
            local sleep = 1000
            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)
            
            for _, model in pairs(Config.ATMModels) do
                local atm = GetClosestObjectOfType(playerCoords, 2.0, GetHashKey(model), false, false, false)
                if atm ~= 0 then
                    local atmCoords = GetEntityCoords(atm)
                    local distance = #(playerCoords - atmCoords)
                    
                    if distance < 1.5 then
                        sleep = 0
                        exports.ox_target:addBoxZone({
                            coords = atmCoords,
                            size = vec3(0.5, 0.5, 1),
                            rotation = GetEntityHeading(atm),
                            debug = false,
                            options = {
                                {
                                    name = 'simple_atm_' .. tostring(atm),
                                    icon = 'fas fa-credit-card',
                                    label = 'Use ATM',
                                    event = 'simple-bank:openATM'
                                },
                            },
                        })
                    end
                end
            end
            Citizen.Wait(sleep)
        end
    end)
end

-- Open bank UI
RegisterNetEvent('simple-bank:openBank', function()
    if not isBankOpen then
        isBankOpen = true
        SetNuiFocus(true, true)
        SendNUIMessage({
            action = 'openBank',
            isATM = false
        })
    end
end)

-- Open ATM UI
RegisterNetEvent('simple-bank:openATM', function()
    if not isATMOpen then
        isATMOpen = true
        SetNuiFocus(true, true)
        SendNUIMessage({
            action = 'openBank',
            isATM = true
        })
    end
end)

-- Close bank UI
RegisterNUICallback('closeBank', function(data, cb)
    isBankOpen = false
    isATMOpen = false
    SetNuiFocus(false, false)
    cb('ok')
end)

-- Get balance
RegisterNUICallback('getBalance', function(data, cb)
    QBCore.Functions.TriggerCallback('simple-bank:getBalance', function(balances)
        cb(balances)
    end)
end)

-- Withdraw money
RegisterNUICallback('withdraw', function(data, cb)
    local amount = tonumber(data.amount)
    QBCore.Functions.TriggerCallback('simple-bank:withdraw', function(success, message)
        cb({success = success, message = message})
    end, amount)
end)

-- Deposit money
RegisterNUICallback('deposit', function(data, cb)
    local amount = tonumber(data.amount)
    QBCore.Functions.TriggerCallback('simple-bank:deposit', function(success, message)
        cb({success = success, message = message})
    end, amount)
end)

-- Transfer money
RegisterNUICallback('transfer', function(data, cb)
    local targetId = data.targetId
    local amount = tonumber(data.amount)
    QBCore.Functions.TriggerCallback('simple-bank:transfer', function(success, message)
        cb({success = success, message = message})
    end, targetId, amount)
end)

-- Get players for transfer
RegisterNUICallback('getPlayers', function(data, cb)
    QBCore.Functions.TriggerCallback('simple-bank:getPlayers', function(players)
        cb(players)
    end)
end)

-- Get transactions
RegisterNUICallback('getTransactions', function(data, cb)
    print('[SIMPLE-BANK] Client NUI callback triggered!')
    QBCore.Functions.TriggerCallback('simple-bank:getTransactions', function(transactions)
        print('[SIMPLE-BANK] Server callback returned to client, transactions:', #transactions)
        if transactions and type(transactions) == 'table' then
            print('[SIMPLE-BANK] Sending transactions back to NUI')
            cb(transactions)
        else
            print('[SIMPLE-BANK] No transactions to send, sending empty array')
            cb({})
        end
    end)
end)

-- Initialize
CreateThread(function()
    CreateBankZones()
    CreateATMZones()
end)
