local QBCore = exports['qb-core']:GetCoreObject()

-- Create tables if they don't exist
MySQL.query([[
    CREATE TABLE IF NOT EXISTS simple_bank (
        citizenid VARCHAR(50) PRIMARY KEY,
        balance INT DEFAULT 0,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )
]], function(success)
    if success then
        print('[SIMPLE-BANK] Bank table created/verified successfully')
    else
        print('[SIMPLE-BANK] Bank table creation FAILED')
    end
end)

MySQL.query([[
    CREATE TABLE IF NOT EXISTS simple_transactions (
        id INT AUTO_INCREMENT PRIMARY KEY,
        citizenid VARCHAR(50) NOT NULL,
        type VARCHAR(20) NOT NULL,
        amount INT NOT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        INDEX (citizenid),
        INDEX (created_at)
    )
]], function(success)
    if success then
        print('[SIMPLE-BANK] Transactions table created/verified successfully')
    else
        print('[SIMPLE-BANK] Transactions table creation FAILED')
    end
end)

-- Test database connection
MySQL.execute('SELECT 1', {}, function(success)
    if success then
        print('[SIMPLE-BANK] Database connection test: SUCCESS')
    else
        print('[SIMPLE-BANK] Database connection test: FAILED')
    end
end)

-- Get player bank balance from QBX player data
function GetBankBalance(citizenid)
    -- Get all online players to find the one with matching citizenid
    for _, v in pairs(QBCore.Functions.GetQBPlayers()) do
        if v.PlayerData.citizenid == citizenid then
            local bankBalance = v.PlayerData.money.bank
            print('[SIMPLE-BANK] Found QBX bank balance:', bankBalance)
            return bankBalance
        end
    end
    print('[SIMPLE-BANK] Player not found, returning 0')
    return 0
end

-- Update bank balance
function UpdateBankBalance(citizenid, newBalance)
    print('[SIMPLE-BANK] Updating bank balance for', citizenid, 'to', newBalance)
    MySQL.execute('UPDATE simple_bank SET balance = ? WHERE citizenid = ?', {newBalance, citizenid}, function(success)
        if success then
            print('[SIMPLE-BANK] Database update successful')
        else
            print('[SIMPLE-BANK] Database update FAILED')
        end
    end)
end

-- Record transaction
function RecordTransaction(citizenid, type, amount)
    print('[SIMPLE-BANK] Recording transaction:', type, amount, 'for', citizenid)
    MySQL.execute('INSERT INTO simple_transactions (citizenid, type, amount) VALUES (?, ?, ?)', {citizenid, type, amount}, function(success)
        if success then
            print('[SIMPLE-BANK] Transaction recorded successfully')
        else
            print('[SIMPLE-BANK] Transaction recording FAILED')
        end
    end)
end

-- QBX Callbacks
QBCore.Functions.CreateCallback('simple-bank:getBalance', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then 
        cb({cash = 0, bank = 0})
        return 
    end
    
    local citizenid = Player.PlayerData.citizenid
    local bankBalance = GetBankBalance(citizenid)
    local cashBalance = Player.PlayerData.money.cash
    
    cb({cash = cashBalance, bank = bankBalance})
end)

QBCore.Functions.CreateCallback('simple-bank:deposit', function(source, cb, amount)
    print('[SIMPLE-BANK] Deposit callback triggered - Amount:', amount)
    
    if not amount or amount <= 0 then
        print('[SIMPLE-BANK] Invalid amount:', amount)
        cb(false, 'Invalid amount')
        return
    end
    
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then 
        print('[SIMPLE-BANK] Player not found')
        cb(false, 'Player not found')
        return 
    end
    
    local citizenid = Player.PlayerData.citizenid
    local cashMoney = Player.PlayerData.money.cash
    print('[SIMPLE-BANK] Player cash:', cashMoney, 'Deposit amount:', amount)
    
    if cashMoney >= amount then
        -- Remove from cash
        Player.Functions.RemoveMoney('cash', amount, 'bank-deposit')
        print('[SIMPLE-BANK] Removed cash:', amount)
        
        -- Add to QBX bank
        Player.Functions.AddMoney('bank', amount, 'bank-deposit')
        print('[SIMPLE-BANK] Added to QBX bank:', amount)
        
        -- Record transaction
        RecordTransaction(citizenid, 'deposit', amount)
        
        TriggerClientEvent('QBCore:Notify', source, 'Deposited $' .. amount, 'success')
        cb(true, 'Deposit successful')
    else
        print('[SIMPLE-BANK] Insufficient cash')
        TriggerClientEvent('QBCore:Notify', source, 'Insufficient cash', 'error')
        cb(false, 'Insufficient cash')
    end
end)

QBCore.Functions.CreateCallback('simple-bank:withdraw', function(source, cb, amount)
    if not amount or amount <= 0 then
        cb(false, 'Invalid amount')
        return
    end
    
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then 
        cb(false, 'Player not found')
        return 
    end
    
    local citizenid = Player.PlayerData.citizenid
    local currentBalance = GetBankBalance(citizenid)
    
    if currentBalance >= amount then
        -- Remove from QBX bank
        Player.Functions.RemoveMoney('bank', amount, 'bank-withdraw')
        print('[SIMPLE-BANK] Removed from QBX bank:', amount)
        
        -- Add to cash
        Player.Functions.AddMoney('cash', amount)
        print('[SIMPLE-BANK] Added to cash:', amount)
        
        -- Record transaction
        RecordTransaction(citizenid, 'withdraw', amount)
        
        TriggerClientEvent('QBCore:Notify', source, 'Withdrew $' .. amount, 'success')
        cb(true, 'Withdrawal successful')
    else
        TriggerClientEvent('QBCore:Notify', source, 'Insufficient funds', 'error')
        cb(false, 'Insufficient funds')
    end
end)

QBCore.Functions.CreateCallback('simple-bank:getPlayers', function(source, cb)
    local players = {}
    for _, v in pairs(QBCore.Functions.GetQBPlayers()) do
        table.insert(players, {
            id = v.PlayerData.source,
            citizenid = v.PlayerData.citizenid,
            name = v.PlayerData.charinfo.firstname .. ' ' .. v.PlayerData.charinfo.lastname
        })
    end
    cb(players)
end)

QBCore.Functions.CreateCallback('simple-bank:transfer', function(source, cb, targetId, amount)
    if not targetId or not amount or amount <= 0 then
        cb(false, 'Invalid data')
        return
    end
    
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then 
        cb(false, 'Player not found')
        return 
    end
    
    local citizenid = Player.PlayerData.citizenid
    local currentBalance = GetBankBalance(citizenid)
    
    if currentBalance >= amount then
        -- Remove from sender
        UpdateBankBalance(citizenid, currentBalance - amount)
        -- Add to receiver
        local targetBalance = GetBankBalance(targetId)
        UpdateBankBalance(targetId, targetBalance + amount)
        
        local TargetPlayer = QBCore.Functions.GetPlayerByCitizenId(targetId)
        if TargetPlayer then
            TriggerClientEvent('QBCore:Notify', TargetPlayer.PlayerData.source, 'Received $'..amount..' transfer', 'success')
        end
        
        TriggerClientEvent('QBCore:Notify', source, 'Transfer successful', 'success')
        cb(true, 'Transfer successful')
    else
        TriggerClientEvent('QBCore:Notify', source, 'Insufficient funds', 'error')
        cb(false, 'Insufficient funds')
    end
end)

QBCore.Functions.CreateCallback('simple-bank:getTransactions', function(source, cb)
    print('[SIMPLE-BANK] getTransactions callback triggered for source:', source)
    
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then 
        print('[SIMPLE-BANK] Player not found for transactions')
        cb({})
        return 
    end
    
    local citizenid = Player.PlayerData.citizenid
    print('[SIMPLE-BANK] Getting transactions for citizenid:', citizenid)
    
    -- Simple query to get transactions
    MySQL.query('SELECT type, amount, created_at FROM simple_transactions WHERE citizenid = ? ORDER BY created_at DESC LIMIT 10', {citizenid}, function(result)
        print('[SIMPLE-BANK] MySQL query result type:', type(result))
        if result then
            print('[SIMPLE-BANK] MySQL query result length:', #result)
        else
            print('[SIMPLE-BANK] MySQL query result is nil')
        end
        
        if result and type(result) == 'table' and #result > 0 then
            local transactions = {}
            for i, transaction in ipairs(result) do
                table.insert(transactions, {
                    type = transaction.type,
                    amount = tonumber(transaction.amount) or 0,
                    date = transaction.created_at
                })
                print('[SIMPLE-BANK] Found transaction:', transaction.type, transaction.amount)
            end
            print('[SIMPLE-BANK] Returning', #transactions, 'transactions')
            cb(transactions)
        else
            print('[SIMPLE-BANK] No transactions found for citizenid:', citizenid)
            cb({})
        end
    end)
end)

print('[SIMPLE-BANK] Server started with NUI callbacks')
