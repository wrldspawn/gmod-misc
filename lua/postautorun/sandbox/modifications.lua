local overrides = {}

do -- options to utilities
	if CLIENT then
		spawnmenu._AddToolMenuOption = spawnmenu._AddToolMenuOption or spawnmenu.AddToolMenuOption
		spawnmenu._AddToolCategory = spawnmenu._AddToolCategory or spawnmenu.AddToolCategory
		local origATMO = spawnmenu._AddToolMenuOption
		local origATC = spawnmenu._AddToolCategory

		function spawnmenu.AddToolMenuOption(tab, category, class, name, cmd, config, cpanel, data)
			if tab == "Options" then tab = "Utilities" end

			return origATMO(tab, category, class, name, cmd, config, cpanel, data)
		end

		function spawnmenu.AddToolCategory(tab, class, name)
			if tab == "Options" then tab = "Utilities" end

			return origATC(tab, class, name)
		end
	end
end
