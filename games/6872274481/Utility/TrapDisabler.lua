run(function()
	TrapDisabler = vape.Categories.Utility:CreateModule({
		Name = "TrapDisabler",
		Tooltip = 'Stops traps reporting you when you walk into them'
	})

	local TrapSnap = TrapDisabler:CreateToggle({
		Name = "Snap traps",
		Default = true,
		Tooltip = "Stops trapper snap traps from marking you"
	})
	local TrapMine = TrapDisabler:CreateToggle({
		Name = "Landmines",
		Default = true,
		Tooltip = "Stops invisible landmines from detonating on you"
	})
	local TrapTeleport = TrapDisabler:CreateToggle({
		Name = "Teleport blocks",
		Tooltip = "Stops teleport blocks from moving you"
	})
	local TrapPortal = TrapDisabler:CreateToggle({
		Name = "Void portals",
		Tooltip = 'Stops void portals moving you, including your own'
	})
	store.trapReports = {
		StepOnSnapTrap = TrapSnap,
		TriggerInvisibleLandmine = TrapMine,
		StepOnTeleportBlock = TrapTeleport,
		StepOnVoidPortal = TrapPortal
	}
end)

