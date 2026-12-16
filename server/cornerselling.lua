local StolenDrugs = {}

local function getAvailableDrugs(source)
    local AvailableDrugs = {}
    local Player = exports['ascend-base']:GetPlayer(source)

    if not Player then return nil end

    for k in pairs(Config.DrugsPrice) do
        local item = Player.GetItemByName(k)

        if item then
            AvailableDrugs[#AvailableDrugs + 1] = {
                item = item.name,
                amount = item.amount,
                label = sharedItems[item.name]['label']
            }
        end
    end
    return table.type(AvailableDrugs) ~= 'empty' and AvailableDrugs or nil
end

Ascend.Functions.CreateCallback('ascend-drugs:server:cornerselling:getAvailableDrugs', function(source, cb)
    cb(getAvailableDrugs(source))
end)

RegisterNetEvent('ascend-drugs:server:giveStealItems', function(drugType, amount)
    local src = source
    local Player = exports['ascend-base']:GetPlayer(src)
    if not Player or StolenDrugs == {} then return end
    for k, v in pairs(StolenDrugs) do
        if drugType == v.item and amount == v.amount then
            exports['ascend-inventory']:AddItem(src, drugType, amount, false, false, 'ascend-drugs:server:giveStealItems')
            table.remove(StolenDrugs, k)
        end
    end
end)

RegisterNetEvent('ascend-drugs:server:sellCornerDrugs', function(drugType, amount, price)
    local src = source
    local Player = exports['ascend-base']:GetPlayer(src)
    local availableDrugs = getAvailableDrugs(src)
    if not availableDrugs or not Player then return end
    local item = availableDrugs[drugType].item
    local hasItem = Player.GetItemByName(item)
    if hasItem.amount >= amount then
        TriggerClientEvent('Ascend:Notify', src, Lang:t('success.offer_accepted'), 'success')
        exports['ascend-inventory']:RemoveItem(src, item, amount, false, 'ascend-drugs:server:sellCornerDrugs')
        Player.AddMoney('cash', price, 'ascend-drugs:server:sellCornerDrugs')
        TriggerClientEvent('ascend-inventory:client:ItemBox', src, sharedItems[item], 'remove')
        TriggerClientEvent('ascend-drugs:client:refreshAvailableDrugs', src, getAvailableDrugs(src))
    else
        TriggerClientEvent('ascend-drugs:client:cornerselling', src)
    end
end)

RegisterNetEvent('ascend-drugs:server:robCornerDrugs', function(drugType, amount)
    local src = source
    local Player = exports['ascend-base']:GetPlayer(src)
    local availableDrugs = getAvailableDrugs(src)
    if not availableDrugs or not Player then return end
    local item = availableDrugs[drugType].item
    exports['ascend-inventory']:RemoveItem(src, item, amount, false, 'ascend-drugs:server:robCornerDrugs')
    table.insert(StolenDrugs, { item = item, amount = amount })
    TriggerClientEvent('ascend-inventory:client:ItemBox', src, sharedItems[item], 'remove')
    TriggerClientEvent('ascend-drugs:client:refreshAvailableDrugs', src, getAvailableDrugs(src))
end)
