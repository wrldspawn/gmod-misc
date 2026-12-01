local TAG = "postprocess_toolmenu"

local NAME_TO_CATEGORY = {
	["#effects_pp"] = "Effects",
	["#overlay_pp"] = "Overlay",
	["#shaders_pp"] = "Shaders",
	["#texturize_pp"] = "Texturize",
}

local VANILLA_FUNCTIONS = {
	["#overlay_pp"] = function(tbl)
		local cat = NAME_TO_CATEGORY[tbl.category] or tbl.category
		for name, mat in next, list.Get("OverlayMaterials") do
			local data = {
				Icon = mat.Icon,
				ConVars = {
					pp_mat_overlay = {
						On = mat.Material,
						Off = "",
					}
				}
			}
			spawnmenu.AddToolMenuOption("PostProcess", cat, name, name, nil, nil, tbl.cpanel, data)
		end
	end,
	["#texturize_pp"] = function(tbl)
		local cat = NAME_TO_CATEGORY[tbl.category] or tbl.category
		for name, mat in next, list.Get("TexturizeMaterials") do
			local data = {
				Icon = mat.Icon,
				ConVars = {
					pp_texturize = {
						On = mat.Material,
						Off = "",
					}
				}
			}
			spawnmenu.AddToolMenuOption("PostProcess", cat, name, name, nil, nil, nil, data)
		end
	end,
}

hook.Add("AddToolMenuTabs", TAG, function()
	spawnmenu.AddToolTab("PostProcess", "#spawnmenu.category.postprocess", "icon16/wand.png")
end)
hook.Add("AddToolMenuCategories", TAG, function()
	spawnmenu.AddToolCategory("PostProcess", "Effects", "#effects_pp")
	spawnmenu.AddToolCategory("PostProcess", "Overlay", "#overlay_pp")
	spawnmenu.AddToolCategory("PostProcess", "Shaders", "#shaders_pp")
	spawnmenu.AddToolCategory("PostProcess", "Texturize", "#texturize_pp")
end)
hook.Add("PopulateToolMenu", TAG, function()
	local pp_list = list.Get("PostProcess")

	for name, tbl in next, pp_list do
		local cat = NAME_TO_CATEGORY[tbl.category] or tbl.category
		if tbl.func then
			local func = VANILLA_FUNCTIONS[tbl.category]
			if func then
				func(tbl)
			else
				list.Set("PostProcess_Fallback", name, tbl)
			end
		elseif tbl.cpanel then
			local data = {
				Icon = tbl.icon,
				ConVars = {
					[tbl.convar] = {
						On = "1",
						Off = "0",
					}
				}
			}
			spawnmenu.AddToolMenuOption("PostProcess", cat, name, name, nil, nil, tbl.cpanel, data)
		elseif tbl.onclick then
			local data = {
				Icon = tbl.icon,
				OnClick = tbl.onclick,
			}
			spawnmenu.AddToolMenuOption("PostProcess", cat, name, name, nil, nil, tbl.cpanel, data)
		end
	end
end)
hook.Add("PostReloadToolsMenu", TAG, function()
	local toolMenu = g_SpawnMenu:GetToolMenu()
	local tab, tabId
	for i, t in ipairs(toolMenu.Items) do
		if t.Name == "#spawnmenu.category.postprocess" then
			tab = t.Panel
			tabId = i
			break
		end
	end

	if not tab then return end
	local items = spawnmenu.GetToolMenu("PostProcess")

	local prefix = "^ToolMenu%." .. tabId .. "%."
	for _, category in ipairs(tab.List.pnlCanvas:GetChildren()) do
		local catName = category.m_strCookieName:gsub(prefix, "")
		local catItems
		for _, cat in ipairs(items) do
			if cat.ItemName == catName then
				catItems = cat
				break
			end
		end

		for _, item in ipairs(category:GetChildren()) do
			if item == category.Header then continue end

			local entry
			for _, catItem in ipairs(catItems) do
				if catItem.ItemName == item.Name then
					entry = catItem
					break
				end
			end
			if not entry then continue end

			if entry.OnClick then
				item.DoClick = function()
					entry.OnClick()
				end
			elseif entry.ConVars then
				local check = vgui.Create("DCheckBox", item)
				check.ConVars = {}
				for name, data in next, entry.ConVars do
					local cvar = GetConVar(name)
					if not cvar then continue end

					check.ConVars[#check.ConVars + 1] = {
						Cvar = cvar,
						On = data.On,
						Off = data.Off,
					}
				end

				function check:Think()
					local allSet = true
					for _, data in ipairs(self.ConVars) do
						if data.Cvar:GetString() ~= data.On then
							allSet = false
							break
						end
					end

					self:SetChecked(allSet)
				end

				function check:OnChange(val)
					local key = val and "On" or "Off"
					for _, data in ipairs(self.ConVars) do
						data.Cvar:SetString(data[key])
					end
				end

				item._PerformLayout = item.PerformLayout
				function item:PerformLayout(w, h)
					check:SetPos(w - check:GetWide(), (h - check:GetTall()) / 2)

					return self._PerformLayout(self, w, h)
				end

				if not entry.CPanelFunction then
					function item:DoClick()
						check:Toggle()
					end
				end
			end

			if entry.Icon then
				local iconMat = Material(entry.Icon)
				if not iconMat:IsError() then
					-- DImage resizes itself to texture size grrr
					local img = vgui.Create("EditablePanel")
					img:SetSize(128, 128)
					function img:Paint(w, h)
						surface.SetMaterial(iconMat)
						surface.DrawTexturedRect(0, 0, w, h)
					end

					item:SetTooltipPanel(img)
				end
			end
		end
	end
end)

do
	local function getupvalues(f)
		local i, t = 0, {}

		while true do
			i = i + 1
			local key, val = debug.getupvalue(f, i)
			if not key then break end
			t[key] = val
		end

		return t
	end
	local function override()
		if not _G.__origAddPostProcess then
			local hooks = hook.GetTable()
			if hooks.PopulatePostProcess and hooks.PopulatePostProcess.AddPostProcess then
				_G.__origAddPostProcess = hooks.PopulatePostProcess.AddPostProcess
			end
		end

		local upvalues = getupvalues(_G.__origAddPostProcess)

		hook.Add("PopulatePostProcess", "AddPostProcess", function(pnlContent, tree, node)
			pnlContent:PopulateFromList("PostProcess_Fallback", tree, {
				SortName = "SpawnName",
				CategoryIcon = "icon16/picture.png",
				TranslateNames = upvalues.TranslateNames,
				CreateIconFunc = upvalues.CreatePostProcessIcon,
			})
		end)
	end
	hook.Add("PostGamemodeLoaded", TAG, function()
		override()
	end)
	if GAMEMODE then override() end

	local spawnmenuChecked = false
	hook.Add("SpawnMenuCreated", TAG, function()
		spawnmenuChecked = false
	end)
	hook.Add("OnSpawnMenuOpen", TAG, function()
		if spawnmenuChecked then return end

		if next(list.Get("PostProcess_Fallback")) == nil then
			local creationMenu = g_SpawnMenu:GetCreationMenu()
			local tab = creationMenu:GetCreationTab("#spawnmenu.category.postprocess").Tab
			creationMenu:CloseTab(tab)
		end

		spawnmenuChecked = true
	end)
end
