run(function()
	local Main = vape.Libraries.mergedModule(vape.Categories.Utility, {
		Name = 'InfoEditor',
		Tooltip = 'Changes what your name, nametag and level look like on your screen'
	})

run(function()
	local CoreGui = coreGui
	local LocalPlayer = lplr
	local Players = playersService
	local NickHider
	local Replacement
	local ChatTags
	local Level
	local HideOthers
	local Kit
	local Hidden = setmetatable({}, {__mode = "k"})
	local Swapped = setmetatable({}, {__mode = "k"})
	local Watched = setmetatable({}, {__mode = "k"})
	local Patterns: {string} = {}
	local Plain: {string} = {}
	local Shortest: number = math.huge
	local TextClasses: {[string]: boolean} = {TextLabel = true, TextButton = true, TextBox = true}
	local Fake: string = "hidden"
	local Writing: Instance?
	local OldUsername, OldDisplayName, OldClanTag, OldLevel

	local Refreshing: boolean = false

	local function QueueRefresh()
		if Refreshing or not NickHider or not NickHider.Enabled then
			return
		end
		Refreshing = true

		task.delay(0.35, function()
			Refreshing = false
			if NickHider.Enabled then
				NickHider:Toggle()
				NickHider:Toggle()
			end
		end)
	end

	local function ShouldHidePlayer(Player: Player?)
		return Player and (Player.UserId == LocalPlayer.UserId or HideOthers.Enabled)
	end

	local function AddPlayerNames(Player: Player)
		for _, v: string in {Player.Name, Player.DisplayName} do
			if v ~= "" then
				local LowerName: string = v:lower()
				if not table.find(Plain, LowerName) then
					table.insert(Plain, LowerName)
					Shortest = math.min(Shortest, #LowerName)
				end
			end
			for _, Variant: string in {v, v:lower(), v:upper()} do
				local Pattern: string = (Variant:gsub("%W", "%%%0"))
				if Variant ~= "" and not table.find(Patterns, Pattern) then
					table.insert(Patterns, Pattern)
				end
			end
		end
	end

	local function ReplaceText(Object: Instance)
		if Writing == Object then
			return
		end

		local Text: string = Object.Text
		if type(Text) ~= "string" or #Text < Shortest then
			return
		end

		local Hit: boolean = false
		for _, v: string in Plain do
			if Text:find(v, 1, true) then
				Hit = true
				break
			end
		end
		if not Hit then
			local LowerText: string = Text:lower()
			for _, v: string in Plain do
				if LowerText:find(v, 1, true) then
					Hit = true
					break
				end
			end
		end
		if not Hit then
			return
		end

		local NewText: string = Text
		for _, v: string in Patterns do
			if NewText:find(v) then
				NewText = NewText:gsub(v, Fake)
			end
		end
		if NewText == Text then
			return
		end

		Swapped[Object] = Text
		Object:SetAttribute("NickHiderOriginalText", Text)
		Writing = Object
		Object.Text = NewText
		Writing = nil

		if not Watched[Object] then
			Watched[Object] = Object:GetPropertyChangedSignal("Text"):Connect(function()
				ReplaceText(Object)
			end)
		end
	end

	local function HideObject(Object: Instance)
		if TextClasses[Object.ClassName] then
			ReplaceText(Object)
		end
	end

	local function HideKit(Object: Instance)
		if not Kit.Enabled or Object.Name ~= "PlayerKitFrame" or Hidden[Object] ~= nil then
			return
		end

		task.defer(function()
			local Label = Object.Parent and Object.Parent:FindFirstChild("PlayerName", true)
			if not NickHider.Enabled or not Kit.Enabled or not Label or not Label.Text:find(Fake, 1, true) then
				return
			end

			Hidden[Object] = Object.Visible
			Object.Visible = false
		end)
	end

	local function Watch(Root: Instance?)
		if not Root then
			return
		end

		if vape.ThreadFix then
			setthreadidentity(8)
		end
		NickHider:Clean(Root.DescendantAdded:Connect(function(Object: Instance)
			if NickHider.Enabled then
				HideObject(Object)
				HideKit(Object)
			end
		end))

		local Clock: number = os.clock()
		for _, v: Instance in Root:GetDescendants() do
			HideObject(v)
			HideKit(v)

			if os.clock() - Clock > 0.002 then
				task.wait()
				if not NickHider.Enabled then
					return
				end
				Clock = os.clock()

				if vape.ThreadFix then
					setthreadidentity(8)
				end
			end
		end
	end

	NickHider = Main:Part({
		Label = 'Hide name',
		Name = "NickHider",
		ConfigName = "NameHider",
		Function = function(Callback: boolean)
			if Callback then
				table.clear(Patterns)
				table.clear(Plain)
				Shortest = math.huge
				for _, Player: Player in Players:GetPlayers() do
					if Player == LocalPlayer or HideOthers.Enabled then
						AddPlayerNames(Player)
					end
				end

				Fake = Replacement.Value ~= "" and Replacement.Value or "hidden"
				for _, v: string in Patterns do
					if Fake:find(v) then
						Fake = "hidden"
						break
					end
				end

				local GamePlayer = bedwars.GamePlayerUtil and bedwars.GamePlayerUtil.getGamePlayer(LocalPlayer)
				GamePlayer = GamePlayer and getmetatable(GamePlayer)
				GamePlayer = GamePlayer and GamePlayer.__index
				if GamePlayer and not OldUsername then
					OldUsername, OldDisplayName = GamePlayer.getUsername, GamePlayer.getDisplayName
					OldClanTag, OldLevel = GamePlayer.getClanTag, GamePlayer.getLevel
					GamePlayer.getUsername = function(self, ...)
						local Player: Player? = self:getPlayer()
						return ShouldHidePlayer(Player) and Fake or OldUsername(self, ...)
					end
					GamePlayer.getDisplayName = function(self, ...)
						local Player: Player? = self:getPlayer()
						return ShouldHidePlayer(Player) and Fake or OldDisplayName(self, ...)
					end
					GamePlayer.getClanTag = function(self, ...)
						local Player: Player? = self:getPlayer()
						return (Player and Player.UserId == LocalPlayer.UserId) and ChatTags.Enabled and "" or OldClanTag(self, ...)
					end
					GamePlayer.getLevel = function(self, ...)
						local Player: Player? = self:getPlayer()
						if Player and (HideOthers.Enabled or (Player.UserId == LocalPlayer.UserId and Level.Enabled)) then
							return -1
						end
						return OldLevel(self, ...)
					end
				end

				for _, v: Instance in {LocalPlayer:FindFirstChildOfClass("PlayerGui"), CoreGui, gethui and gethui() or nil, LocalPlayer.Character} do
					Watch(v)
				end

				NickHider:Clean(LocalPlayer.CharacterAdded:Connect(function(Character: Model)
					if NickHider.Enabled then
						Watch(Character)
					end
				end))
				NickHider:Clean(Players.PlayerAdded:Connect(function()
					if HideOthers.Enabled then
						QueueRefresh()
					end
				end))
				NickHider:Clean(Players.PlayerRemoving:Connect(function()
					if HideOthers.Enabled then
						QueueRefresh()
					end
				end))
			else
				local GamePlayer = bedwars.GamePlayerUtil and bedwars.GamePlayerUtil.getGamePlayer(LocalPlayer)
				GamePlayer = GamePlayer and getmetatable(GamePlayer)
				GamePlayer = GamePlayer and GamePlayer.__index
				if OldUsername and GamePlayer then
					GamePlayer.getUsername, GamePlayer.getDisplayName = OldUsername, OldDisplayName
					GamePlayer.getClanTag, GamePlayer.getLevel = OldClanTag, OldLevel
					OldUsername, OldDisplayName, OldClanTag, OldLevel = nil, nil, nil, nil
				end
				if vape.ThreadFix then
					setthreadidentity(8)
				end

				for _, v: RBXScriptConnection in Watched do
					v:Disconnect()
				end
				table.clear(Watched)

				for Object: GuiObject, Visible: boolean in Hidden do
					if Object.Parent then
						Object.Visible = Visible
					end
				end
				table.clear(Hidden)

				for Object: Instance, OriginalText: string in Swapped do
					if Object.Parent then
						Writing = Object
						Object.Text = OriginalText
						Object:SetAttribute("NickHiderOriginalText", nil)
					end
				end
				Writing = nil
				table.clear(Swapped)
			end
		end,
		Tooltip = 'Replaces your name everywhere on your screen',
		ExtraText = function()
			return Replacement.Value ~= "" and Replacement.Value or "hidden"
		end
	})

	Replacement = NickHider:CreateTextBox({
		Name = "Name",
		Function = QueueRefresh,
		Default = "hidden"
	})
	local Hide = NickHider:CreateMultiDropdown({
		Name = "Hide",
		List = {"Others", "Chat tags", "Level", "Kit"},
		Default = {},
		Function = QueueRefresh,
		Tooltip = 'What to hide on your screen'
	})
	local function flag(name)
		return setmetatable({}, {__index = function(_, key)
			if key == "Enabled" then
				return Hide:Has(name)
			end
		end})
	end
	HideOthers, ChatTags, Level, Kit = flag("Others"), flag("Chat tags"), flag("Level"), flag("Kit")
end)

run(function()
	local NameTagSpoofer
	local CustomNameBox
	local trackedElements = setmetatable({}, {__mode = 'k'})
	local trackedUsernames = setmetatable({}, {__mode = 'k'})
	local hiddenLabels = setmetatable({}, {__mode = 'k'})
	local watched = setmetatable({}, {__mode = 'k'})
	local applying = setmetatable({}, {__mode = 'k'})

	local function getCustomName()
		if CustomNameBox and type(CustomNameBox.Value) == "string" and CustomNameBox.Value ~= "" then
			return CustomNameBox.Value
		end
		return "Me"
	end

	local function containsLocalName(text)
		return type(text) == 'string' and (text:find(lplr.Name, 1, true) ~= nil
			or text:find(lplr.DisplayName, 1, true) ~= nil)
	end

	local function setText(element, value)
		if not element.Parent or element.Text == value then return end
		applying[element] = true
		element.Text = value
		applying[element] = nil
	end

	local applyObject
	local function watchText(element)
		if watched[element] then return end
		watched[element] = true
		NameTagSpoofer:Clean(element:GetPropertyChangedSignal('Text'):Connect(function()
			if NameTagSpoofer.Enabled and not applying[element] then applyObject(element) end
		end))
	end

	local CANDIDATE_NAMES = {PlayerName = true, EntityName = true, DisplayName = true, PlayerUsername = true, ['@'] = true}

	applyObject = function(element)
		if not element or not CANDIDATE_NAMES[element.Name] or not element.Parent then return end
		if element:IsA('TextLabel') and table.find({'PlayerName', 'EntityName', 'DisplayName'}, element.Name) then
			watchText(element)
			local original = trackedElements[element]
			if original then
				if containsLocalName(element.Text) then original.Text = element.Text end
				setText(element, getCustomName())
			elseif containsLocalName(element.Text) then
				trackedElements[element] = {Text = element.Text}
				setText(element, getCustomName())
			end
		elseif element:IsA('TextBox') and element.Name == 'PlayerUsername' then
			watchText(element)
			local original = trackedUsernames[element]
			if original then
				if containsLocalName(element.Text) then original.Text = element.Text end
				setText(element, '@'..getCustomName())
			elseif containsLocalName(element.Text) then
				trackedUsernames[element] = {Text = element.Text}
				setText(element, '@'..getCustomName())
			end
		elseif element:IsA('TextLabel') and element.Name == '@'
			and element.Parent and element.Parent.Name == 'PlayerUsername' then
			if hiddenLabels[element] == nil then hiddenLabels[element] = element.Visible end
			element.Visible = false
		end
	end

	local function processRoot(root)
		if not root then return end
		applyObject(root)
		for _, descendant in root:GetDescendants() do applyObject(descendant) end
	end

	local function attachCharacter(character)
		if not character then return end
		processRoot(character)
		NameTagSpoofer:Clean(character.DescendantAdded:Connect(applyObject))
	end

	local function restore()
		for element, original in trackedElements do
			if element.Parent then pcall(setText, element, original.Text) end
		end
		for element, original in trackedUsernames do
			if element.Parent then pcall(setText, element, original.Text) end
		end
		for element, visible in hiddenLabels do
			if element.Parent then pcall(function() element.Visible = visible end) end
		end
		table.clear(trackedElements)
		table.clear(trackedUsernames)
		table.clear(hiddenLabels)
		table.clear(watched)
		table.clear(applying)
	end

	NameTagSpoofer = Main:Part({
		Label = 'Custom nametag',
		Default = false,
		Name = 'NameTagSpoofer',
		Function = function(callback)
			if callback then
				processRoot(lplr.PlayerGui)
				attachCharacter(lplr.Character)
				NameTagSpoofer:Clean(lplr.PlayerGui.DescendantAdded:Connect(applyObject))
				NameTagSpoofer:Clean(lplr.CharacterAdded:Connect(attachCharacter))
				NameTagSpoofer:Clean(restore)
			else
				restore()
			end
		end,
		Tooltip = 'Changes your name in various places'
	})

	CustomNameBox = NameTagSpoofer:CreateTextBox({
		Name = 'Custom Name',
		Default = 'Me',
		Placeholder = 'Enter name...',
		Function = function()
			if not NameTagSpoofer.Enabled then return end
			for element in trackedElements do if element.Parent then setText(element, getCustomName()) end end
			for element in trackedUsernames do if element.Parent then setText(element, '@'..getCustomName()) end end
		end
	})
end)

run(function()
    local SetPlayerLevel
    local originalLevel = nil
    local customLevel = 1
    local applying = false

    local function apply()
        if not SetPlayerLevel.Enabled then return end
        applying = true
        lplr:SetAttribute('PlayerLevel', customLevel)
        applying = false
    end

    SetPlayerLevel = Main:Part({
		Label = 'Set level',
		Default = false,
        Name = 'SetPlayerLevel',
        Function = function(state)
            if state then
                originalLevel = lplr:GetAttribute('PlayerLevel')
                apply()
                SetPlayerLevel:Clean(lplr:GetAttributeChangedSignal('PlayerLevel'):Connect(function()
                    local current = lplr:GetAttribute('PlayerLevel')
                    if applying or current == customLevel then return end
                    originalLevel = current
                    apply()
                end))
            else
                if originalLevel ~= nil then
                    applying = true
                    lplr:SetAttribute('PlayerLevel', originalLevel)
                    applying = false
                end
                originalLevel = nil
            end
        end,
        Tooltip = 'Changes your player level, only on your screen'
    })

    SetPlayerLevel:CreateSlider({
        Name = 'Level',
        Min = 1,
        Max = 1000,
        Default = 1,
        Decimal = 1,
        Function = function(val)
            customLevel = math.floor(val)
            apply()
        end
    })
end)

run(function()
	local RemovePlayerLevel
	local hidden = setmetatable({}, {__mode = 'k'})
	local watched = setmetatable({}, {__mode = 'k'})

	local function hide(descendant)
		if descendant:IsA("TextLabel") and descendant.Name == "PlayerLevel" then
			if hidden[descendant] == nil then
				hidden[descendant] = descendant.Visible
			end
			descendant.Visible = false
		end
	end

	local function watch(gui)
		if watched[gui] then return end
		watched[gui] = true
		for _, descendant in gui:GetDescendants() do
			hide(descendant)
		end
		RemovePlayerLevel:Clean(gui.DescendantAdded:Connect(hide))
	end

	RemovePlayerLevel = Main:Part({
		Label = 'Hide tab list levels',
		Default = false,
		Name = 'RemovePlayerLevelUI',
		Function = function(callback)
			if callback then
				local existingTabList = lplr.PlayerGui:FindFirstChild("TabListScreenGui")
				if existingTabList then
					watch(existingTabList)
				end

				RemovePlayerLevel:Clean(lplr.PlayerGui.ChildAdded:Connect(function(gui)
					if gui.Name == "TabListScreenGui" then
						watch(gui)
					end
				end))
			else
				for label, visible in hidden do
					pcall(function()
						label.Visible = visible
					end)
				end
				table.clear(hidden)
				table.clear(watched)
			end
		end,
		Tooltip = 'Removes player levels from the player list'
	})
end)

end)

