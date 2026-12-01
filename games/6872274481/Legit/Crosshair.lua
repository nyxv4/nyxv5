run(function()
    local old
    local Image
    local Crosshair

    local function imageId()
        local value = tostring(Image.Value or ''):gsub('^%s+', ''):gsub('%s+$', '')
        if value:match('^%d+$') then
            return 'rbxassetid://'..value
        end
        return value
    end

    local function slotsValid(show)
        local okA, a = pcall(debug.getconstant, show, 25)
        local okB, b = pcall(debug.getconstant, show, 37)
        return okA and okB and type(a) == 'string' and a == b and (a:find('rbxasset', 1, true) ~= nil or a == imageId())
    end

    Crosshair = vape.Categories.Legit:CreateModule({
        Name = 'Crosshair',
        Function = function(callback)
            local controller = bedwars.ViewmodelController
            local show = controller and controller.showCrosshair
            if callback then
                local image = imageId()
                if image == '' then
                    notif('Crosshair', 'Type an image id into the Image box first.', 5, 'warning')
                    Crosshair:Toggle()
                    return
                end
                if type(show) ~= 'function' or not slotsValid(show) then
                    notif('Crosshair', 'The game\'s crosshair code has changed and Crosshair could not find what it patches.', 6, 'warning')
                    Crosshair:Toggle()
                    return
                end
                old = debug.getconstant(show, 25)
                debug.setconstant(show, 25, image)
                debug.setconstant(show, 37, image)
            else
                if not old or type(show) ~= 'function' then
                    old = nil
                    return
                end
                debug.setconstant(show, 25, old)
                debug.setconstant(show, 37, old)
                old = nil
            end

            if controller and controller.crosshair then
                controller:hideCrosshair()
                controller:showCrosshair()
            end
        end,
        Tooltip = 'Uses a custom first person crosshair'
    })
    Image = Crosshair:CreateTextBox({
        Name = 'Image',
        Placeholder = 'image id (roblox)',
        Function = function(enter)
            if enter and Crosshair.Enabled then
                Crosshair:Toggle()
                Crosshair:Toggle()
            end
        end
    })
end)

