Ascend = exports['ascend-base']:GetCoreObject({ 'Functions', 'Commands' })
sharedItems = exports['ascend-base']:GetShared('Items')

-- Functions
exports('GetDealers', function()
    return Config.Dealers
end)

-- Callbacks
Ascend.Functions.CreateCallback('ascend-drugs:server:RequestConfig', function(_, cb)
    cb(Config.Dealers)
end)

-- Events
RegisterNetEvent('ascend-drugs:server:updateDealerItems', function(itemData, amount, dealer)
    local src = source
    local Player = exports['ascend-base']:GetPlayer(src)
    if not Player then return end
    if Config.Dealers[dealer]['products'][itemData.slot].amount - 1 >= 0 then
        Config.Dealers[dealer]['products'][itemData.slot].amount = Config.Dealers[dealer]['products'][itemData.slot].amount - amount
        TriggerClientEvent('ascend-drugs:client:setDealerItems', -1, itemData, amount, dealer)
    else
        exports['ascend-inventory']:RemoveItem(src, itemData.name, amount, false, 'ascend-drugs:server:updateDealerItems')
        Player.AddMoney('cash', amount * Config.Dealers[dealer]['products'][itemData.slot].price, 'ascend-drugs:server:updateDealerItems')
        TriggerClientEvent('Ascend:Notify', src, Lang:t('error.item_unavailable'), 'error')
    end
end)

RegisterNetEvent('ascend-drugs:server:giveDeliveryItems', function(deliveryData)
    local src = source
    local Player = exports['ascend-base']:GetPlayer(src)
    if not Player then return end
    local item = Config.DeliveryItems[deliveryData.item].item
    if not item then return end
    exports['ascend-inventory']:AddItem(src, item, deliveryData.amount, false, false, 'ascend-drugs:server:giveDeliveryItems')
    TriggerClientEvent('ascend-inventory:client:ItemBox', src, sharedItems[item], 'add')
end)

RegisterNetEvent('ascend-drugs:server:successDelivery', function(deliveryData, inTime)
    local src = source
    local Player = exports['ascend-base']:GetPlayer(src)
    if not Player then return end
    local item = Config.DeliveryItems[deliveryData.item].item
    local itemAmount = deliveryData.amount
    local payout = deliveryData.itemData.payout * itemAmount
    local copsOnline = Ascend.Functions.GetDutyCount('police')
    local invItem = Player.GetItemByName(item)
    if inTime then
        if invItem and invItem.amount >= itemAmount then -- on time correct amount
            exports['ascend-inventory']:RemoveItem(src, item, itemAmount, false, 'ascend-drugs:server:successDelivery')
            if copsOnline > 0 then
                local copModifier = copsOnline * Config.PoliceDeliveryModifier
                if Config.UseMarkedBills then
                    local info = { worth = math.floor(payout * copModifier) }
                    exports['ascend-inventory']:AddItem(src, 'markedbills', 1, false, info, 'ascend-drugs:server:successDelivery')
                else
                    Player.AddMoney('cash', math.floor(payout * copModifier), 'ascend-drugs:server:successDelivery')
                end
            else
                if Config.UseMarkedBills then
                    local info = { worth = payout }
                    exports['ascend-inventory']:AddItem(src, 'markedbills', 1, false, info, 'ascend-drugs:server:successDelivery')
                else
                    Player.AddMoney('cash', payout, 'ascend-drugs:server:successDelivery')
                end
            end
            TriggerClientEvent('ascend-inventory:client:ItemBox', src, sharedItems[item], 'remove')
            TriggerClientEvent('Ascend:Notify', src, Lang:t('success.order_delivered'), 'success')
            SetTimeout(math.random(5000, 10000), function()
                TriggerClientEvent('ascend-drugs:client:sendDeliveryMail', src, 'perfect', deliveryData)
                Player.AddRep('dealer', Config.DeliveryRepGain)
            end)
        else
            TriggerClientEvent('Ascend:Notify', src, Lang:t('error.order_not_right'), 'error') -- on time incorrect amount
            if invItem then
                local newItemAmount = invItem.amount
                local modifiedPayout = deliveryData.itemData.payout * newItemAmount
                exports['ascend-inventory']:RemoveItem(src, item, newItemAmount, false, 'ascend-drugs:server:successDelivery')
                TriggerClientEvent('ascend-inventory:client:ItemBox', src, sharedItems[item], 'remove')
                Player.AddMoney('cash', math.floor(modifiedPayout / Config.WrongAmountFee), 'ascend-drugs:server:successDelivery')
            end
            SetTimeout(math.random(5000, 10000), function()
                TriggerClientEvent('ascend-drugs:client:sendDeliveryMail', src, 'bad', deliveryData)
                Player.RemoveRep('dealer', Config.DeliveryRepLoss)
            end)
        end
    else
        if invItem and invItem.amount >= itemAmount then -- late correct amount
            TriggerClientEvent('Ascend:Notify', src, Lang:t('error.too_late'), 'error')
            exports['ascend-inventory']:RemoveItem(src, item, itemAmount, false, 'ascend-drugs:server:successDelivery')
            Player.AddMoney('cash', math.floor(payout / Config.OverdueDeliveryFee), 'ascend-drugs:server:successDelivery')
            TriggerClientEvent('ascend-inventory:client:ItemBox', src, sharedItems[item], 'remove')
            SetTimeout(math.random(5000, 10000), function()
                TriggerClientEvent('ascend-drugs:client:sendDeliveryMail', src, 'late', deliveryData)
                Player.RemoveRep('dealer', Config.DeliveryRepLoss)
            end)
        else
            if invItem then -- late incorrect amount
                local newItemAmount = invItem.amount
                local modifiedPayout = deliveryData.itemData.payout * newItemAmount
                TriggerClientEvent('Ascend:Notify', src, Lang:t('error.too_late'), 'error')
                exports['ascend-inventory']:RemoveItem(src, item, itemAmount, false, 'ascend-drugs:server:successDelivery')
                Player.AddMoney('cash', math.floor(modifiedPayout / Config.OverdueDeliveryFee), 'ascend-drugs:server:successDelivery')
                TriggerClientEvent('ascend-inventory:client:ItemBox', src, sharedItems[item], 'remove')
                SetTimeout(math.random(5000, 10000), function()
                    TriggerClientEvent('ascend-drugs:client:sendDeliveryMail', src, 'late', deliveryData)
                    Player.RemoveRep('dealer', Config.DeliveryRepLoss)
                end)
            end
        end
    end
end)

RegisterNetEvent('ascend-drugs:server:dealerShop', function(currentDealer)
    local src = source
    local Player = exports['ascend-base']:GetPlayer(src)
    if not Player then return end
    local playerPed = GetPlayerPed(src)
    local playerCoords = GetEntityCoords(playerPed)
    local dealerData = Config.Dealers[currentDealer]
    if not dealerData then return end
    local dist = #(playerCoords - vector3(dealerData.coords.x, dealerData.coords.y, dealerData.coords.z))
    if dist > 5.0 then return end
    local curRep = Player.GetRep('dealer')
    local repItems = {}
    for k in pairs(dealerData.products) do
        if curRep >= dealerData['products'][k].minrep then
            repItems[#repItems + 1] = dealerData['products'][k]
        end
    end
    exports['ascend-inventory']:CreateShop({
        name = dealerData.name,
        label = dealerData.name,
        slots = #repItems,
        coords = dealerData.coords,
        items = repItems,
    })
    exports['ascend-inventory']:OpenShop(src, dealerData.name)
end)

-- Commands

Ascend.Commands.Add('newdealer', Lang:t('info.newdealer_command_desc'), { {
    name = Lang:t('info.newdealer_command_help1_name'),
    help = Lang:t('info.newdealer_command_help1_help')
}, {
    name = Lang:t('info.newdealer_command_help2_name'),
    help = Lang:t('info.newdealer_command_help2_help')
}, {
    name = Lang:t('info.newdealer_command_help3_name'),
    help = Lang:t('info.newdealer_command_help3_help')
} }, true, function(source, args)
    local ped = GetPlayerPed(source)
    local coords = GetEntityCoords(ped)
    local Player = exports['ascend-base']:GetPlayer(source)
    if not Player then return end
    local dealerName = args[1]
    local minTime = tonumber(args[2])
    local maxTime = tonumber(args[3])
    local time = json.encode({ min = minTime, max = maxTime })
    local pos = json.encode({ x = coords.x, y = coords.y, z = coords.z })
    local result = MySQL.scalar.await('SELECT name FROM dealers WHERE name = ?', { dealerName })
    if result then return TriggerClientEvent('Ascend:Notify', source, Lang:t('error.dealer_already_exists'), 'error') end
    MySQL.insert('INSERT INTO dealers (name, coords, time, createdby) VALUES (?, ?, ?, ?)', { dealerName, pos, time, Player.PlayerData.citizenid }, function()
        Config.Dealers[dealerName] = {
            ['name'] = dealerName,
            ['coords'] = {
                ['x'] = coords.x,
                ['y'] = coords.y,
                ['z'] = coords.z
            },
            ['time'] = {
                ['min'] = minTime,
                ['max'] = maxTime
            },
            ['products'] = Config.Products
        }
        TriggerClientEvent('ascend-drugs:client:RefreshDealers', -1, Config.Dealers)
    end)
end, 'admin')

Ascend.Commands.Add('deletedealer', Lang:t('info.deletedealer_command_desc'), { {
    name = Lang:t('info.deletedealer_command_help1_name'),
    help = Lang:t('info.deletedealer_command_help1_help')
} }, true, function(source, args)
    local dealerName = args[1]
    local result = MySQL.scalar.await('SELECT * FROM dealers WHERE name = ?', { dealerName })
    if result then
        MySQL.query('DELETE FROM dealers WHERE name = ?', { dealerName })
        Config.Dealers[dealerName] = nil
        TriggerClientEvent('ascend-drugs:client:RefreshDealers', -1, Config.Dealers)
        TriggerClientEvent('Ascend:Notify', source, Lang:t('success.dealer_deleted', { dealerName = dealerName }), 'success')
    else
        TriggerClientEvent('Ascend:Notify', source, Lang:t('error.dealer_not_exists_command', { dealerName = dealerName }), 'error')
    end
end, 'admin')

Ascend.Commands.Add('dealers', Lang:t('info.dealers_command_desc'), {}, false, function(source, _)
    local DealersText = ''
    if Config.Dealers ~= nil and next(Config.Dealers) ~= nil then
        for _, v in pairs(Config.Dealers) do
            DealersText = DealersText .. Lang:t('info.list_dealers_name_prefix') .. v['name'] .. '<br>'
        end
        TriggerClientEvent('chat:addMessage', source, {
            template = '<div class="chat-message advert"><div class="chat-message-body"><strong>' .. Lang:t('info.list_dealers_title') .. '</strong><br><br> ' .. DealersText .. '</div></div>',
            args = {}
        })
    else
        TriggerClientEvent('Ascend:Notify', source, Lang:t('error.no_dealers'), 'error')
    end
end, 'admin')

Ascend.Commands.Add('dealergoto', Lang:t('info.dealergoto_command_desc'), { {
    name = Lang:t('info.dealergoto_command_help1_name'),
    help = Lang:t('info.dealergoto_command_help1_help')
} }, true, function(source, args)
    local DealerName = tostring(args[1])
    if Config.Dealers[DealerName] then
        local ped = GetPlayerPed(source)
        SetEntityCoords(ped, Config.Dealers[DealerName]['coords']['x'], Config.Dealers[DealerName]['coords']['y'], Config.Dealers[DealerName]['coords']['z'])
        TriggerClientEvent('Ascend:Notify', source, Lang:t('success.teleported_to_dealer', { dealerName = DealerName }), 'success')
    else
        TriggerClientEvent('Ascend:Notify', source, Lang:t('error.dealer_not_exists'), 'error')
    end
end, 'admin')

CreateThread(function()
    Wait(500)
    local dealers = MySQL.query.await('SELECT * FROM dealers', {})
    if dealers[1] then
        for _, v in pairs(dealers) do
            local coords = json.decode(v.coords)
            local time = json.decode(v.time)

            Config.Dealers[v.name] = {
                ['name'] = v.name,
                ['coords'] = {
                    ['x'] = coords.x,
                    ['y'] = coords.y,
                    ['z'] = coords.z
                },
                ['time'] = {
                    ['min'] = time.min,
                    ['max'] = time.max
                },
                ['products'] = Config.Products
            }
        end
    end
    TriggerClientEvent('ascend-drugs:client:RefreshDealers', -1, Config.Dealers)
end)
