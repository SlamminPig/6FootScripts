local cloneref = cloneref or function(c) return c end
local Service = setmetatable({}, {__index = function(_, x) return cloneref(game:GetService(x)) end})
local httpService = Service.HttpService
local Toggles, Options = Toggles, Options

local SaveManager = {} do
	SaveManager.Folder = 'LinoriaLibSettings'
	SaveManager.Ignore = {}
	SaveManager.AllowedGameIds = {}
	SaveManager.AutoSave = false
	SaveManager.Aliases = {}
	SaveManager.AutoSaveDelay = 2
	SaveManager.Kept = {}
	SaveManager.Picks = {}
	SaveManager.Parser = {
		Toggle = {
			Save = function(idx, object) 
				return { type = 'Toggle', idx = idx, value = object.Value } 
			end,
			Load = function(idx, data)
				if Toggles[idx] then 
					Toggles[idx]:SetValue(data.value)
				end
			end,
		},
		Slider = {
			Save = function(idx, object)
				return { type = 'Slider', idx = idx, value = tostring(object.Value) }
			end,
			Load = function(idx, data)
				if Options[idx] then 
					Options[idx]:SetValue(data.value)
				end
			end,
		},
		Dropdown = {
			Save = function(idx, object)
				local value, picks = object.Value, SaveManager.Picks[idx]

				if object.Multi and type(picks) == 'table' then
					value = table.clone(value)

					for name, picked in next, picks do
						if picked and not table.find(object.Values, name) then
							value[name] = true
						end
					end
				elseif not object.Multi and not value and picks and not table.find(object.Values, picks) then
					value = picks
				end

				return { type = 'Dropdown', idx = idx, value = value, multi = object.Multi }
			end,
			Load = function(idx, data)
				if Options[idx] then 
					SaveManager.Picks[idx] = data.value
					Options[idx]:SetValue(data.value)
				end
			end,
		},
		ColorPicker = {
			Save = function(idx, object)
				return { type = 'ColorPicker', idx = idx, value = object.Value:ToHex(), transparency = object.Transparency }
			end,
			Load = function(idx, data)
				if Options[idx] then 
					Options[idx]:SetValueRGB(Color3.fromHex(data.value), data.transparency)
				end
			end,
		},
		KeyPicker = {
			Save = function(idx, object)
				return { type = 'KeyPicker', idx = idx, mode = object.Mode, key = object.Value }
			end,
			Load = function(idx, data)
				if Options[idx] then 
					if type(data.key) == 'string' then
						Options[idx]:SetValue({ data.key, data.mode })
					end
				end
			end,
		},

		Segmented = {
			Save = function(idx, object)
				return { type = 'Segmented', idx = idx, value = object.Value }
			end,
			Load = function(idx, data)
				if Options[idx] then
					Options[idx]:SetValue(data.value)
				end
			end,
		},
		Stepper = {
			Save = function(idx, object)
				return { type = 'Stepper', idx = idx, value = object.Value }
			end,
			Load = function(idx, data)
				if Options[idx] then
					Options[idx]:SetValue(data.value)
				end
			end,
		},

		Input = {
			Save = function(idx, object)
				return { type = 'Input', idx = idx, text = object.Value }
			end,
			Load = function(idx, data)
				if Options[idx] and type(data.text) == 'string' then
					Options[idx]:SetValue(data.text)
				end
			end,
		},
	}

	function SaveManager:SetIgnoreIndexes(list)
		for _, key in next, list do
			self.Ignore[key] = true
		end
	end

	function SaveManager:SetAliases(map)
		for old, new in next, map do
			self.Aliases[old] = new
		end
	end

	function SaveManager:ResolveAlias(idx)
		for _ = 1, 5 do
			local target = self.Aliases[idx]
			if target == nil or target == idx then
				break
			end
			idx = target
		end

		return idx
	end

	function SaveManager:SetAllowedGameIds(list)
		for _, id in next, list do
			self.AllowedGameIds[id] = true
		end
	end

	function SaveManager:SetFolder(folder)
		self.Folder = folder:gsub('/+$', '')
		self:BuildFolderTree()
		self:ApplyWatermarkFile()
		self:ApplyUISettingsFile()
		self:ApplyTabFile()
		self:ApplyGroupboxFile()
		self:ApplyAutoSave()
	end

	function SaveManager:ApplyGroupboxFile()
		if self.Library and self.Library.SetGroupboxSaveFile then
			self.Library:SetGroupboxSaveFile(self.Folder .. '/settings/groupboxes.txt')
		end
	end

	function SaveManager:ApplyAutoSave()
		self.CurrentConfig = nil
		self.AutoSavePending = false
		self.AutoSave = isfile(self.Folder .. '/settings/autosave.txt')

		local toggle = Toggles and Toggles.SaveManager_AutoSave
		if toggle and toggle.Value ~= self.AutoSave then
			toggle:SetValue(self.AutoSave)
		end
	end

	function SaveManager:SetAutoSave(enabled)
		enabled = enabled == true
		self.AutoSave = enabled

		local path = self.Folder .. '/settings/autosave.txt'
		if enabled then
			pcall(writefile, path, 'true')
		elseif isfile(path) then
			pcall(delfile, path)
		end

		local toggle = Toggles and Toggles.SaveManager_AutoSave
		if toggle and toggle.Value ~= enabled then
			toggle:SetValue(enabled)
		end

		if enabled then
			self:EnsureAutoSaveConfig()
		end
	end

	function SaveManager:EnsureAutoSaveConfig()
		if not self.AutoSave then
			return false
		end

		if self.CurrentConfig then
			return true
		end

		local name = type(self.AutoSaveName) == 'string' and self.AutoSaveName or 'autosave'
		if isfile(self.Folder .. '/settings/' .. name .. '.json') then
			if not self.AutoSaveWarned and self.Library then
				self.AutoSaveWarned = true
				self.Library:Notify('Autosave is on but no config is loaded. Load a config to keep your changes', 8, nil, 'warning')
			end

			return false
		end

		if not self:Save(name) then
			return false
		end

		local autoload = self.Folder .. '/settings/autoload.txt'
		local setAutoload = not isfile(autoload) and pcall(writefile, autoload, name)

		if self.Library then
			self.Library:SafeCallback(function()
				if setAutoload and self.AutoloadLabel then
					self.AutoloadLabel:SetText('Current autoload config: ' .. name)
				end

				local list = Options and Options.SaveManager_ConfigList
				if list then
					list:SetValues(self:RefreshConfigList())
					list:SetValue(name)
				end
			end)

			self.Library:Notify(string.format('Autosave created config %q', name), 4)
		end

		return true
	end

	function SaveManager:CaptureDefaults()
		self.Defaults = self:Export()
		return self.Defaults ~= nil
	end

	function SaveManager:ResetToDefaults()
		if not self.Defaults then
			return false, 'defaults are not available'
		end

		return self:Import(self.Defaults)
	end

	function SaveManager:FlushAutoSave()
		if not self.AutoSavePending then
			return
		end

		self.AutoSavePending = false

		if self.AutoSave and self.CurrentConfig then
			self:Save(self.CurrentConfig)
		end
	end

	function SaveManager:QueueAutoSave()
		if not self.AutoSave then
			return
		end

		if not self.CurrentConfig and not self:EnsureAutoSaveConfig() then
			return
		end

		self.AutoSaveVersion = (self.AutoSaveVersion or 0) + 1
		self.AutoSavePending = true

		local version = self.AutoSaveVersion

		task.delay(tonumber(self.AutoSaveDelay) or 2, function()
			if version ~= self.AutoSaveVersion then
				return
			end

			if self.Library and self.Library.Unloaded then
				return
			end

			self:FlushAutoSave()
		end)
	end

	function SaveManager:ApplyWatermarkFile()
		if self.Library and self.Library.SetWatermarkSaveFile then
			self.Library:SetWatermarkSaveFile(self.Folder .. '/settings/watermark.txt')
		end
	end

	function SaveManager:ApplyUISettingsFile()
		if self.Library and self.Library.SetUISettingsFile then
			local root = self.Folder:match('^[^/]+')
			if root then
				self.Library:SetUISettingsFile(root .. '/settings/LinoriaUI.json')
			end
		end
	end

	function SaveManager:ApplyTabFile()
		if self.Library and self.Library.SetTabSaveFile then
			self.Library:SetTabSaveFile(self.Folder .. '/settings/lasttab.txt')
		end
	end

	function SaveManager:Export()
		local data = {
			game = game.GameId,
			objects = {}
		}

		for idx, toggle in next, Toggles do
			if self.Ignore[idx] then continue end
			if not self.Parser[toggle.Type] then continue end

			table.insert(data.objects, self.Parser[toggle.Type].Save(idx, toggle))
		end

		for idx, option in next, Options do
			if not self.Parser[option.Type] then continue end
			if self.Ignore[idx] then continue end

			table.insert(data.objects, self.Parser[option.Type].Save(idx, option))
		end

		for idx, option in next, self.Kept do
			if not Toggles[idx] and not Options[idx] and not self.Ignore[idx] then
				table.insert(data.objects, option)
			end
		end

		local success, encoded = pcall(httpService.JSONEncode, httpService, data)
		if not success then
			return nil, 'failed to encode data'
		end
		return encoded
	end

	function SaveManager:Import(json)
		if type(json) ~= 'string' or json:gsub('%s', '') == '' then
			return false, 'nothing to import'
		end

		local success, decoded = pcall(httpService.JSONDecode, httpService, json)
		if not success or type(decoded) ~= 'table' or type(decoded.objects) ~= 'table' then
			return false, 'decode error'
		end

		if decoded.game ~= nil and decoded.game ~= game.GameId and not self.AllowedGameIds[decoded.game] then
			return false, 'config is for a different game'
		end

		local toggles = {}
		local present = {}

		self.Kept = {}

		for _, option in next, decoded.objects do
			if type(option) == 'table' and option.idx ~= nil then
				present[option.idx] = true
			end
		end

		for _, option in next, decoded.objects do
			if type(option) == 'table' and option.idx ~= nil then
				local target = self:ResolveAlias(option.idx)

				if target ~= option.idx then
					if present[target] then
						option = nil
					else
						local renamed = {}
						for key, value in next, option do
							renamed[key] = value
						end
						renamed.idx = target
						option = renamed
					end
				end
			end

			if type(option) == 'table' and self.Parser[option.type] and not self.Ignore[option.idx] then
				if not Toggles[option.idx] and not Options[option.idx] then
					self.Kept[option.idx] = option
				elseif option.type == 'Toggle' then
					table.insert(toggles, option)
				else
					task.spawn(function() self.Parser[option.type].Load(option.idx, option) end)
				end
			end
		end

		for _, option in ipairs(toggles) do
			if not option.value then
				task.spawn(function() self.Parser[option.type].Load(option.idx, option) end)
			end
		end

		for _, option in ipairs(toggles) do
			if option.value then
				task.spawn(function() self.Parser[option.type].Load(option.idx, option) end)
			end
		end

		return true
	end

	function SaveManager:Save(name)
		if (not name) then
			return false, 'no config file is selected'
		end

		name = tostring(name):gsub('[\\/:*?"<>|]', '')
		if name:gsub(' ', '') == '' then
			return false, 'invalid config name'
		end

		local fullPath = self.Folder .. '/settings/' .. name .. '.json'

		local encoded, err = self:Export()
		if not encoded then
			return false, err
		end

		local success = pcall(writefile, fullPath, encoded)
		if not success then
			return false, 'write file error'
		end

		self.CurrentConfig = name

		return true
	end

	function SaveManager:Load(name)
		if (not name) then
			return false, 'no config file is selected'
		end

		local file = self.Folder .. '/settings/' .. name .. '.json'
		if not isfile(file) then return false, 'invalid file' end

		local read, content = pcall(readfile, file)
		if not read then return false, 'read file error' end

		if name ~= self.CurrentConfig then
			self:FlushAutoSave()
		end

		local success, err = self:Import(content)
		if success then
			self.CurrentConfig = name
			self.AutoSavePending = false
		end

		return success, err
	end

	function SaveManager:Delete(name)
		if (not name) then
			return false, 'no config file is selected'
		end
		
		local file = self.Folder .. '/settings/' .. name .. '.json'
		if not isfile(file) then return false, 'invalid file' end

		local success, decoded = pcall(delfile, file)
		if not success then return false, 'delete file error' end

		local autoload = self.Folder .. '/settings/autoload.txt'
		if isfile(autoload) then
			local read, current = pcall(readfile, autoload)
			if read and current == name and pcall(delfile, autoload) and self.AutoloadLabel then
				self.AutoloadLabel:SetText('Current autoload config: none')
			end
		end

		if self.CurrentConfig == name then
			self.CurrentConfig = nil
			self.AutoSavePending = false
		end
		
		return true
	end

	function SaveManager:IgnoreThemeSettings()
		self:SetIgnoreIndexes({ 
			"BackgroundColor", "MainColor", "AccentColor", "OutlineColor", "FontColor",
			"ThemeManager_ThemeList", 'ThemeManager_CustomThemeList', 'ThemeManager_CustomThemeName', 'ThemeManager_Font', 'ThemeManager_Rainbow', 'ThemeManager_RainbowSpeed',
		})
	end

	function SaveManager:BuildFolderTree()
		local paths = {}
		local parts = self.Folder:split('/')
		for idx = 1, #parts do
			paths[#paths + 1] = table.concat(parts, '/', 1, idx)
		end
		paths[#paths + 1] = self.Folder .. '/themes'
		paths[#paths + 1] = self.Folder .. '/settings'

		for i = 1, #paths do
			if not isfolder(paths[i]) then
				pcall(makefolder, paths[i])
			end
		end
	end

	function SaveManager:RefreshConfigList()
		local success, list = pcall(listfiles, self.Folder .. '/settings')
		local out = {}

		if not success or type(list) ~= 'table' then
			return out
		end

		for i = 1, #list do
			local name = list[i]:match('([^\\/]+)%.json$')
			if name and not (name == 'LinoriaUI' and not self.Folder:find('/', 1, true)) then
				table.insert(out, name)
			end
		end

		return out
	end

	function SaveManager:SetLibrary(library)
		Toggles, Options = getgenv().Toggles, getgenv().Options
		self.Library = library
		library.SaveManager = self
		self:SetIgnoreIndexes({ 'MenuKeybind' })
		self:ApplyWatermarkFile()
		self:ApplyUISettingsFile()
		self:ApplyTabFile()
		self:ApplyGroupboxFile()
		self:ApplyAutoSave()

		if type(library.OnUnload) == 'function' then
			library:OnUnload(function()
				self:FlushAutoSave()
			end)
		end
	end

	function SaveManager:LoadAutoloadConfig()
		if isfile(self.Folder .. '/settings/autoload.txt') then
			local read, name = pcall(readfile, self.Folder .. '/settings/autoload.txt')
			if not read then
				return self.Library:Notify('Failed to load autoload config: read file error', nil, nil, 'error')
			end

			local success, err = self:Load(name)
			if not success then
				return self.Library:Notify('Failed to load autoload config: ' .. tostring(err), nil, nil, 'error')
			end

			self.Library:Notify(string.format('Auto loaded config %q', name))
		end
	end


	function SaveManager:BuildConfigSection(tab)
		assert(self.Library, 'Must set SaveManager.Library')

		if not self.Defaults and not self.CurrentConfig then
			self:CaptureDefaults()
		end

		local section = tab:AddRightGroupbox('Configuration')

		section:AddInput('SaveManager_ConfigName',    { Text = 'Config name' })
		section:AddButton('Create config', function()
			local name = Options.SaveManager_ConfigName.Value

			if name:gsub(' ', '') == '' then 
				return self.Library:Notify('Invalid config name (empty)', 2)
			end

			local success, err = self:Save(name)
			if not success then
				return self.Library:Notify('Failed to create config: ' .. err, nil, nil, 'error')
			end

			self.Library:Notify(string.format('Created config %q', name))

			local saved = name:gsub('[\\/:*?"<>|]', '')

			Options.SaveManager_ConfigList:SetValues(self:RefreshConfigList())
			Options.SaveManager_ConfigList:SetValue(saved)
		end)

		section:AddDivider()

		section:AddDropdown('SaveManager_ConfigList', { Text = 'Config list', Values = self:RefreshConfigList(), AllowNull = true })
		section:AddButton('Load config', function()
			local name = Options.SaveManager_ConfigList.Value

			local success, err = self:Load(name)
			if not success then
				return self.Library:Notify('Failed to load config: ' .. err, nil, nil, 'error')
			end

			self.Library:Notify(string.format('Loaded config %q', name))
		end)
		section:AddButton('Overwrite config', function()
			local name = Options.SaveManager_ConfigList.Value

			local success, err = self:Save(name)
			if not success then
				return self.Library:Notify('Failed to overwrite config: ' .. err, nil, nil, 'error')
			end

			self.Library:Notify(string.format('Overwrote config %q', name))
		end):AddButton({
			Text = 'Delete config',
			Func = function()
				local name = Options.SaveManager_ConfigList.Value

				local success, err = self:Delete(name)
				if not success then
					return self.Library:Notify('Failed to delete config: ' .. err, nil, nil, 'error')
				end

				self.Library:Notify(string.format('Deleted config %q', name))
				Options.SaveManager_ConfigList:SetValues(self:RefreshConfigList())
				Options.SaveManager_ConfigList:SetValue(nil)
			end,
			DoubleClick = true
		})
		section:AddButton('Refresh list', function()
			Options.SaveManager_ConfigList:SetValues(self:RefreshConfigList())
			Options.SaveManager_ConfigList:SetValue(nil)
		end)

		section:AddButton('Set as autoload', function()
			local name = Options.SaveManager_ConfigList.Value
			if not name then
				return self.Library:Notify('Select a config first', 2)
			end
			if not pcall(writefile, self.Folder .. '/settings/autoload.txt', name) then
				return self.Library:Notify('Failed to set autoload: write file error', nil, nil, 'error')
			end
			SaveManager.AutoloadLabel:SetText('Current autoload config: ' .. name)
			self.Library:Notify(string.format('Set %q to auto load', name))
		end)
		section:AddButton('Reset autoload', function()
			local path = self.Folder .. '/settings/autoload.txt'
			local success = not isfile(path) or pcall(delfile, path)
			if not success then 
				return self.Library:Notify('Failed to reset autoload: delete file error', nil, nil, 'error')
			end
				
			self.Library:Notify('Set autoload to none')
			SaveManager.AutoloadLabel:SetText('Current autoload config: none')
		end)

		SaveManager.AutoloadLabel = section:AddLabel('Current autoload config: none', true)

		section:AddToggle('SaveManager_AutoSave', {
			Text = 'Autosave',
			Default = self.AutoSave,
			Tooltip = 'Saves changes to the loaded config',
			Callback = function(value)
				if value ~= self.AutoSave then
					self:SetAutoSave(value)
				end
			end,
		})

		if self.Defaults then
			section:AddButton({
				Text = 'Reset to defaults',
				DoubleClick = true,
				Func = function()
					local success, err = self:ResetToDefaults()
					if not success then
						return self.Library:Notify('Failed to reset settings: ' .. tostring(err), nil, nil, 'error')
					end

					self:QueueAutoSave()
					self.Library:Notify('Reset all settings to defaults')
				end,
			})
		end

		if isfile(self.Folder .. '/settings/autoload.txt') then
			local read, name = pcall(readfile, self.Folder .. '/settings/autoload.txt')
			if read then
				SaveManager.AutoloadLabel:SetText('Current autoload config: ' .. name)
			end
		end

		SaveManager:SetIgnoreIndexes({ 'SaveManager_ConfigList', 'SaveManager_ConfigName', 'SaveManager_ImportText', 'SaveManager_AutoSave' })
	end

	SaveManager:BuildFolderTree()
end

return SaveManager
