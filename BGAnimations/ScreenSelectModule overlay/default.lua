local provider = LoadActor("./Provider.lua")
-- Temporary display data for testing the module browser.
local testData = {
	Enabled = true,
	-- Set true to show only the dummy entries, without contacting GitHub.
	OnlyDummyModules = false,
	Modules = {
		{
			Id = "IncompatibleExample",
			Info = {
				Name = "Incompatible Module Example",
				Description = "A preview entry that is always incompatible with ITGmania. It cannot be installed.",
				Author = "Example",
				Version = "1.0.0",
				Updated = "2026-12-15",
				Requirements = { Modules={ "BPMChangeIndicator.lua", "UnsupportedModuleShop.lua" } },
				Incompatible = {
					Game="ITGmania",
					Modules={ "UnsupportedModuleShop.lua", "BPMChangeIndicator.lua", "ITLRankingSort.lua",
						"ScreenSwitcher.lua", "SRPGSuperPlaylists3000.lua" },
				},
				RequiredHosts = {
					"first.example.com", "second.example.com", "third.example.com",
					"fourth.example.com", "fifth.example.com", "sixth.example.com",
				},
			},
		},
	},
	Overrides = {},
}
local modules = {}
local selected = 1
local operation
local screen
local frame
local busy = false
local confirming = false
local active = true
local status = ""
local refreshAt = math.huge
local controlButtons = {}
local reloadModules = false
local installDirectory = THEME:GetCurrentThemeDirectory() .. "Modules/"
local margin = 24
local top = 92
local rowHeight = 47
local panelBottom = _screen.h-76
local rowCount = math.max(1, math.floor((panelBottom-top-24)/rowHeight))
local actionY = panelBottom-top-30
local leftWidth = math.floor(_screen.w * 0.35)
local rightX = margin + leftWidth + 20
local rightWidth = _screen.w - rightX - margin
local hostListHeight = 64
local rows = {}
local input

local function Text(key)
	return THEME:GetString("ScreenSelectModule", key)
end

local function Info(module, key)
	local value = module and module.Info and module.Info[key]
	return type(value) == "string" and value ~= "" and value or Text("Unknown")
end

local function Installed(module)
	if module.PreviewOnly then return module.TestInstalled end
	return module.Installed or (SL.ModuleInfo and SL.ModuleInfo[module.Id] ~= nil) or
		FILEMAN:DoesFileExist(installDirectory .. module.EntryPoint)
end

local function ApplyTestData(list)
	if not testData.Enabled then return end
	for _, module in ipairs(list) do
		local overrides = testData.Overrides and testData.Overrides[module.Id]
		if overrides then
			module.Info = module.Info or {}
			for field, value in pairs(overrides) do module.Info[field] = value end
		end
	end
	for index = #(testData.Modules or {}), 1, -1 do
		local module = testData.Modules[index]
		table.insert(list, 1, {
			Id=module.Id, Info=module.Info or {}, Usage=module.Usage,
			PreviewOnly=true, TestInstalled=module.Installed or false
		})
	end
end

local function SafePath(path)
	if type(path) ~= "string" or path == "" or path:find("[\\:%c]") or
		path:sub(1, 1) == "/" or path:find("//", 1, true) then return false end
	for part in path:gmatch("[^/]+") do
		if part == "." or part == ".." then return false end
	end
	return true
end

local function ErrorText(error, detail)
	return Text(error or "InvalidCatalog") .. (detail and (" (" .. detail .. ")") or "")
end

local function SetVersionText(actor, module, showLabel)
	local version = Text("Version") .. ": " .. Info(module, "Version")
	local updated = " · " .. (showLabel and (Text("Updated") .. ": ") or "") .. Info(module, "Updated")
	actor:settext(version .. updated)
	actor:ClearAttributes()
	actor:AddAttribute(version:utf8len(), { Length=updated:utf8len(), Diffuse=color("#999999") })
end

local function Refresh()
	if not active or not frame then return end
	local first = math.max(1, math.min(selected-2, #modules-rowCount+1))
	for row, actors in ipairs(rows) do
		local index = first + row - 1
		local module = modules[index]
		actors.frame:visible(module ~= nil)
		if module then
			actors.index = index
			actors.background:diffuse(index == selected and GetCurrentColor() or color("#20252B"))
			actors.background:diffusealpha(index == selected and 0.3 or 1)
			actors.marker:visible(index == selected)
			local name = module.Info and module.Info.Name
			actors.name:settext(name and name ~= "" and name or module.Id:gsub("%.lua$", ""))
			SetVersionText(actors.version, module, false)
			local installed = Installed(module)
			local conflicts = GetModuleRequirementErrors(module.Info, true)
			local unavailable = module.InstallError or #GetModuleRequirementErrors(module.Info) > 0 or #conflicts > 0
			actors.action:visible(not installed or #conflicts > 0)
			actors.action:diffuse(unavailable and color("#F05B65") or color("#5CD98A"))
			if unavailable then
				actors.firstBar:xy(0, 0):zoomto(3, 15):rotationz(45)
				actors.secondBar:xy(0, 0):zoomto(3, 15):rotationz(-45)
			else
				actors.firstBar:xy(-4, 2):zoomto(3, 7):rotationz(-45)
				actors.secondBar:xy(2, -1):zoomto(3, 14):rotationz(45)
			end
		end
	end
	local module = modules[selected]
	frame:GetChild("Details"):visible(module ~= nil)
	if module then
		local details = frame:GetChild("Details")
		details:GetChild("Name"):settext(Info(module, "Name"))
		details:GetChild("Filename"):settext(module.EntryPoint or module.Id)
		details:GetChild("Author"):settext(Text("Author") .. ": " .. Info(module, "Author"))
		SetVersionText(details:GetChild("Version"), module, true)
		details:GetChild("Description"):settext(Info(module, "Description"))
		local usage = module.Usage
		local managers = usage and usage.Managers
		details:GetChild("Managers"):settext(Text("DetectedManagers") .. ": " ..
			(managers and (#managers > 0 and table.concat(managers, ", ") or Text("NoneDetected")) or Text("Unknown")))
		local declared = module.Info and module.Info.RequiredHosts
		if type(declared) == "string" then declared = { declared } end
		local hosts = {}
		for _, host in ipairs(type(declared) == "table" and declared or {}) do
			if type(host) == "string" and host ~= "" then hosts[#hosts+1] = "! " .. host end
		end
		local network = #hosts > 0 or (usage and usage.UsesNetwork)
		local hostText = #hosts > 0 and table.concat(hosts, "\n") or
			(network and ("! " .. Text("HostsUndeclared")) or Text("NotDeclared"))
		local installed = Installed(module)
		local errors = GetModuleRequirementErrors(module.Info)
		local conflicts = GetModuleRequirementErrors(module.Info, true)
		local requiredModules, incompatibleWith = {}, {}
		local requirements = module.Info and module.Info.Requirements
		for _, id in ipairs(type(requirements) == "table" and type(requirements.Modules) == "table" and requirements.Modules or {}) do
			if type(id) == "string" then requiredModules[#requiredModules+1] = id end
		end
		local incompatible = module.Info and module.Info.Incompatible
		if type(incompatible) == "table" then
			for _, id in ipairs(type(incompatible.Modules) == "table" and incompatible.Modules or {}) do
				if type(id) == "string" then incompatibleWith[#incompatibleWith+1] = id end
			end
			if incompatible.Game or incompatible.MinGameVersion or incompatible.MaxGameVersion then
				local game = type(incompatible.Game) == "string" and incompatible.Game or ProductFamily()
				for _, bound in ipairs({ "MinGameVersion", "MaxGameVersion" }) do
					if type(incompatible[bound]) == "string" then game = game .. "\n" .. Text(bound) .. ": " .. incompatible[bound] end
				end
				incompatibleWith[#incompatibleWith+1] = game
			end
		end
		if #incompatibleWith == 0 and #conflicts > 0 then incompatibleWith = conflicts end
		local columns = {
			{ Name="Hosts", Visible=network == true, Text=hostText, Color=color("#F4BE63") },
			{ Name="RequiredModules", Visible=#requiredModules > 0, Text=table.concat(requiredModules, "\n"), Color=color("#CCCCCC") },
			{ Name="Incompatible", Visible=#incompatibleWith > 0, Text=table.concat(incompatibleWith, "\n"),
				Color=#conflicts > 0 and color("#F05B65") or color("#AAAAAA") },
		}
		local count = 0
		for _, column in ipairs(columns) do if column.Visible then count = count + 1 end end
		local width = count > 0 and (rightWidth-12*(count-1))/count or rightWidth
		local x = 0
		for _, column in ipairs(columns) do
			details:GetChild(column.Name):x(x):playcommand("Set", {
				Id=module.Id, Text=column.Text, Width=width, Color=column.Color, Visible=column.Visible,
			})
			if column.Visible then x = x + width + 12 end
		end
		for _, conflict in ipairs(conflicts) do errors[#errors+1] = conflict end
		details:GetChild("Install"):settext(busy and Text("Downloading") or
			Text(#conflicts > 0 and "Incompatible" or (installed and "Installed" or
			(#errors > 0 and "RequirementsNotMet" or (confirming and "ConfirmInstall" or "Install")))))
		details:GetChild("Install"):diffuse(#conflicts > 0 and color("#F05B65") or GetCurrentColor())
		if status == "" then
			frame:GetChild("Status"):settext(#errors > 0 and table.concat(errors, "; ") or (module.InstallError or ""))
		end
	end
	frame:GetChild("Count"):settext(#modules > 0 and (selected .. " / " .. #modules) or "")
	if status ~= "" or not module then frame:GetChild("Status"):settext(status) end
end

local function LoadCatalog(force)
	local selectedId = modules[selected] and modules[selected].Id
	busy = true
	status = Text("Loading")
	Refresh()
	local function ReceiveCatalog(list, error, detail, expires)
		if not active then return end
		operation = nil
		busy = false
		refreshAt = expires or GetTimeSinceStart()+3600
		if not list then
			modules = {}
			status = ErrorText(error, detail)
		else
			modules = {}
			for _, module in ipairs(list) do
				local valid = type(module) == "table" and type(module.Id) == "string" and
					SafePath(module.EntryPoint) and module.EntryPoint:match("%.lua$") and
					type(module.Files) == "table" and #module.Files > 0
				local hasEntryPoint = false
				local paths = {}
				for _, file in ipairs(valid and module.Files or {}) do
					if type(file) ~= "table" or not SafePath(file.Path) or paths[file.Path] then
						valid = false
						break
					end
					paths[file.Path] = true
					hasEntryPoint = hasEntryPoint or file.Path == module.EntryPoint
				end
				if valid and hasEntryPoint then modules[#modules+1] = module end
			end
			status = error and ErrorText(error, detail) or ""
		end
		ApplyTestData(modules)
		selected = 1
		for index, module in ipairs(modules) do
			if module.Id == selectedId then selected = index; break end
		end
		if list and #modules == 0 and not error then status = Text("Empty") end
		Refresh()
	end
	if testData.Enabled and testData.OnlyDummyModules then
		ReceiveCatalog({})
	else
		operation = provider.List(ReceiveCatalog, force)
	end
end

local function ChangeInstallation()
	local module = modules[selected]
	if not module or busy then return end
	local installed = Installed(module)
	if installed then return end
	local errors = GetModuleRequirementErrors(module.Info)
	for _, conflict in ipairs(GetModuleRequirementErrors(module.Info, true)) do errors[#errors+1] = conflict end
	if #errors > 0 then
		confirming = false
		status = table.concat(errors, "; ")
		Refresh()
		return
	end
	if not module.PreviewOnly then
		for _, file in ipairs(module.Files) do
			if FILEMAN:DoesFileExist(installDirectory .. file.Path) then
				module.InstallError = Text("ExistingFiles")
				status = Text("ExistingFiles")
				Refresh()
				return
			end
		end
	end
	if not confirming then
		confirming = true
		status = Text("InstallNotice")
		Refresh()
		return
	end
	confirming = false
	if module.PreviewOnly then
		module.TestInstalled = true
		module.InstallError = nil
		status = Text("InstalledNotice")
		Refresh()
		return
	end
	busy = true
	module.InstallError = nil
	status = Text("Downloading")
	Refresh()
	local staged = {}
	operation = provider.Download(module, function(path, download, index, total)
		if not active or not SafePath(path) then return false end
		local staging = "Save/ModuleBrowser/" .. path .. ".download"
		if not FILEMAN:Copy(download, staging) then return false end
		staged[path] = staging
		status = Text("Downloading") .. " " .. index .. " / " .. total
		Refresh()
		return true
	end, function(success, error, detail)
		if not active then return end
		operation = nil
		if success then
			-- Copy supporting files first. The loader cannot see a partial module.
			for _, file in ipairs(module.Files) do
				if file.Path ~= module.EntryPoint then
					success = staged[file.Path] and FILEMAN:Copy(staged[file.Path], installDirectory .. file.Path)
					if not success then break end
				end
			end
			if success then
				success = staged[module.EntryPoint] and
					FILEMAN:Copy(staged[module.EntryPoint], installDirectory .. module.EntryPoint)
			end
		end
		if success then
			module.Installed = true
			reloadModules = true
			SL.ModuleInfo[module.Id] = module.Info or {}
			RegisterModuleHosts(module.Info)
		end
		busy = false
		module.InstallError = not success and ErrorText(error or "WriteError", detail) or nil
		status = success and Text("InstalledNotice") or module.InstallError
		Refresh()
	end)
end

input = function(event)
	if not active or SCREENMAN:GetTopScreen() ~= screen or screen:IsTransitioning() then return false end
	local device = event.DeviceInput and event.DeviceInput.button
	if device == "DeviceButton_left ctrl" or device == "DeviceButton_right ctrl" then
		controlButtons[device] = event.type ~= "InputEventType_Release"
		return true
	end
	local button = event.GameButton
	local firstPress = event.type == "InputEventType_FirstPress"
	if not firstPress and event.type ~= "InputEventType_Repeat" then return false end
	if firstPress and device == "DeviceButton_r" and
		(controlButtons["DeviceButton_left ctrl"] or controlButtons["DeviceButton_right ctrl"]) then
		if not busy then
			confirming = false
			LoadCatalog(true)
		end
		return true
	end
	if firstPress and event.DeviceInput then
		if event.DeviceInput.button == "DeviceButton_mousewheel up" then
			button = "MenuUp"
		elseif event.DeviceInput.button == "DeviceButton_mousewheel down" then
			button = "MenuDown"
		end
	end
	if firstPress and not busy and event.DeviceInput and
		event.DeviceInput.button == "DeviceButton_left mouse button" then
		local x, y = INPUTFILTER:GetMouseX(), INPUTFILTER:GetMouseY()
		if x >= rightX and x <= rightX+rightWidth and
			y >= top+actionY-6 and y <= top+actionY+28 then
			ChangeInstallation()
			return true
		end
		for _, actors in ipairs(rows) do
			if actors.frame:GetVisible() then
				local rowX, rowY = actors.frame:GetX(), actors.frame:GetY()
				if x >= rowX and x <= rowX+leftWidth and y >= rowY and y <= rowY+rowHeight-3 then
					if selected ~= actors.index then confirming = false end
					selected = actors.index
					status = ""
					if x >= rowX+leftWidth-28 then ChangeInstallation() else confirming = false end
					Refresh()
					return true
				end
			end
		end
	end
	if firstPress and (button == "Back" or button == "Select" or (event.DeviceInput and
		event.DeviceInput.button == "DeviceButton_escape")) then
		if confirming then
			confirming = false
			status = ""
			Refresh()
		else
			screen:RemoveInputCallback(input)
			screen:StartTransitioningScreen("SM_GoToPrevScreen")
		end
	elseif not busy then
		if (button == "MenuUp" or button == "Up") and #modules > 0 then
			selected = (selected-2) % #modules + 1
			confirming = false
			status = ""
			Refresh()
		elseif (button == "MenuDown" or button == "Down") and #modules > 0 then
			selected = selected % #modules + 1
			confirming = false
			status = ""
			Refresh()
		elseif button == "Start" and firstPress then
			if #modules == 0 then LoadCatalog() else ChangeInstallation() end
		end
	end
	return true
end

local af = Def.ActorFrame{
	InitCommand=function(self) frame = self end,
	OnCommand=function(self)
		screen = SCREENMAN:GetTopScreen()
		screen:AddInputCallback(input)
		self:queuecommand("LoadCatalog")
		self:SetUpdateFunction(function()
			if active and SCREENMAN:GetTopScreen() == screen and not busy and not confirming and
				GetTimeSinceStart() >= refreshAt then LoadCatalog() end
		end)
	end,
	LoadCatalogCommand=function(self) LoadCatalog() end,
	OffCommand=function(self)
		active = false
		self:SetUpdateFunction(nil)
		if operation then operation:Cancel() end
		if screen then screen:RemoveInputCallback(input) end
		if reloadModules then
			reloadModules = false
			-- Rebuild the system overlay so its module loader picks up the installed files.
			THEME:ReloadMetrics()
			SCREENMAN:ReloadOverlayScreens()
			MESSAGEMAN:Broadcast("ScreenChanged")
		end
	end
}

af[#af+1] = Def.Quad{
	InitCommand=function(self)
		self:xy(_screen.cx, (top-10+panelBottom)/2):zoomto(_screen.w-margin*2, panelBottom-top+10)
		self:diffuse(DarkUI() and color("#10151B") or color("#17212B"))
	end
}

for row = 1, rowCount do
	local actors = {}
	rows[row] = actors
	af[#af+1] = Def.ActorFrame{
		InitCommand=function(self) actors.frame = self; self:xy(margin+4, top+(row-1)*rowHeight) end,
		Def.Quad{
			InitCommand=function(self)
				actors.background = self
				self:halign(0):valign(0):zoomto(leftWidth, rowHeight-3)
			end
		},
		Def.Quad{
			InitCommand=function(self)
				actors.marker = self
				self:halign(0):valign(0):zoomto(3, rowHeight-3):diffuse(GetCurrentColor())
			end
		},
		Def.BitmapText{
			Font="Common Normal",
			InitCommand=function(self)
				actors.name = self
				self:xy(10, 11):halign(0):zoom(0.85):maxwidth((leftWidth-42)/0.85)
			end
		},
		Def.BitmapText{
			Font="Common Normal",
			InitCommand=function(self)
				actors.version = self
				self:xy(10, 30):halign(0):zoom(0.6):maxwidth((leftWidth-20)/0.6)
			end
		},
		Def.ActorFrame{
			InitCommand=function(self) actors.action = self; self:xy(leftWidth-14, 13) end,
			Def.Quad{ InitCommand=function(self) actors.firstBar = self end },
			Def.Quad{ InitCommand=function(self) actors.secondBar = self end }
		}
	}
end

local details = Def.ActorFrame{
	Name="Details",
	InitCommand=function(self) self:xy(rightX, top) end
}
local fields = {
	{ "Name", 10, 1 }, { "Filename", 35, 0.65 },
	{ "Author", 58, 0.75 }, { "Version", 78, 0.75 },
	{ "Description", 108, 0.8 }, { "Managers", 162, 0.65 },
	{ "Install", actionY, 0.85 }
}
for _, field in ipairs(fields) do
	details[#details+1] = Def.BitmapText{
		Name=field[1],
		Font="Common Normal",
		InitCommand=function(self)
			self:y(field[2]):halign(0):valign(0):zoom(field[3])
			if field[1] == "Description" then
				self:_wrapwidthpixels(rightWidth):maxheight(48/field[3])
			elseif field[1] == "Managers" then
				self:_wrapwidthpixels(rightWidth):maxheight(28/field[3])
			else
				self:maxwidth(rightWidth/field[3])
			end
			if field[1] == "Install" then self:diffuse(GetCurrentColor()) end
		end
	}
end
local function MetadataList(name, title)
	return Def.ActorFrame{
		Name=name,
		InitCommand=function(self) self:y(194) end,
		SetCommand=function(self, params)
			self:visible(params.Visible):diffuse(params.Color)
			if not params.Visible then
				self:GetChild("List"):stoptweening()
				self:GetChild("List").moduleId = nil
				return
			end
			self:GetChild("Title"):maxwidth(params.Width/0.65)
			self:GetChild("TopMask"):zoomto(params.Width, _screen.h)
			self:GetChild("BottomMask"):zoomto(params.Width, _screen.h)
			self:GetChild("List"):playcommand("Set", params)
		end,
		Def.BitmapText{
			Name="Title", Font="Common Normal", Text=Text(title) .. ":",
			InitCommand=function(self) self:align(0, 0):zoom(0.65) end,
		},
		-- Show four lines before scrolling the rest of the list.
		Def.Quad{
			Name="TopMask",
			InitCommand=function(self) self:y(16):align(0, 1):MaskSource() end,
		},
		Def.Quad{
			Name="BottomMask",
			InitCommand=function(self) self:y(16+hostListHeight):align(0, 0):MaskSource() end,
		},
		Def.BitmapText{
			Name="List", Font="Common Normal",
			InitCommand=function(self) self:align(0, 0):y(16):zoom(0.65):MaskDest() end,
			SetCommand=function(self, params)
				if self.moduleId == params.Id and self:GetText() == params.Text and self.width == params.Width then return end
				self.moduleId, self.width = params.Id, params.Width
				self:stoptweening():y(16):_wrapwidthpixels(params.Width):maxwidth(params.Width/0.65):settext(params.Text)
				self.travel = math.max(0, self:GetZoomedHeight()-hostListHeight)
				self:playcommand("Scroll")
			end,
			ScrollCommand=function(self)
				if self.travel <= 0 then return end
				self:sleep(1.5):linear(self.travel/12):y(16-self.travel)
					:sleep(1.5):linear(self.travel/12):y(16):queuecommand("Scroll")
			end,
			OffCommand=function(self) self:stoptweening() end,
		},
	}
end
details[#details+1] = MetadataList("Hosts", "RequiredHosts")
details[#details+1] = MetadataList("RequiredModules", "RequiredModules")
details[#details+1] = MetadataList("Incompatible", "IncompatibleWith")
af[#af+1] = details
af[#af+1] = Def.BitmapText{
	Name="Count", Font="Common Normal",
	InitCommand=function(self) self:xy(margin+leftWidth/2, panelBottom-13):zoom(0.65) end
}
af[#af+1] = Def.BitmapText{
	Name="Status", Font="Common Normal",
	InitCommand=function(self)
		self:xy(_screen.cx, _screen.h-51):zoom(0.7):_wrapwidthpixels(_screen.w-margin*2):maxheight(35/0.7)
	end
}
af[#af+1] = Def.BitmapText{
	Font="Common Normal",
	InitCommand=function(self)
		self:xy(_screen.cx, _screen.h-18):zoom(0.65):maxwidth((_screen.w-margin*2)/0.65):settext(Text("HelpText"))
	end
}

return af
