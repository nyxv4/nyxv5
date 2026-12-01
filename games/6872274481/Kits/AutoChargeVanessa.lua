run(function()
    local AutoChargeVanessa
    local ChargeDelay
    local old, overcharge
    
    AutoChargeVanessa = vape.Categories.Kits:CreateModule({
        Name = 'AutoChargeVanessa',
        Function = function(callback)
            if callback then
                old = bedwars.TripleShotProjectileController.getChargeTime
                overcharge = bedwars.TripleShotProjectileController.overchargeStartTime
                
                bedwars.TripleShotProjectileController.getChargeTime = function()
                    return ChargeDelay.Value
                end
                
                bedwars.TripleShotProjectileController.overchargeStartTime = tick()
            else
                bedwars.TripleShotProjectileController.getChargeTime = old
                bedwars.TripleShotProjectileController.overchargeStartTime = overcharge
            end
        end,
        Tooltip = 'Charges your bow with custom delay and enables triple shot as Vanessa'
    })

    ChargeDelay = AutoChargeVanessa:CreateSlider({
        Name = 'Charge Delay',
        Min = 0,
        Max = 1,
        Default = 0,
        Decimal = 100,
        Suffix = function(val)
            return val == 1 and 'sec' or 'secs'
        end,
        Tooltip = 'Delay required before achieving full bow charge'
    })
end)

