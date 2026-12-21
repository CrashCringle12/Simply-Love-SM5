local provider = { Name=THEME:GetString("ScreenSelectModule", "LocalProvider") }
local inspector = LoadActor(THEME:GetPathB("ScreenSelectModule", "overlay/ModuleInfo.lua"))

local function ScanFile(path, usage)
	local source = lua.ReadFile(path)
	if source then
		inspector.ReadUsage(source, usage)
	else
		usage.Complete = false
	end
end

local function ScanDirectory(path, usage)
	for _, file in ipairs(FILEMAN:GetDirListing(path)) do
		if file:lower():match("%.lua$") then ScanFile(path .. file, usage) end
	end
	for _, directory in ipairs(FILEMAN:GetDirListing(path, true)) do
		ScanDirectory(path .. directory:gsub("/$", "") .. "/", usage)
	end
end

function provider.List(callback)
	local root = "/" .. THEME:GetCurrentThemeDirectory():gsub("^/+", "") .. "Modules/"
	local modules = {}
	for _, entry in ipairs(GetModuleEntries()) do
		local info = SL.ModuleInfo and SL.ModuleInfo[entry.Name]
		info = type(info) == "table" and DeepCopy(info) or {}
		if type(info.Name) ~= "string" or info.Name == "" then
			info.Name = entry.Name:gsub("%.lua$", "")
		end
		local path = entry.Path:sub(#root+1)
		local usage = { Managers={}, UsesNetwork=false, Complete=true }
		if entry.Directory then
			ScanDirectory(entry.Directory, usage)
		else
			ScanFile(entry.Path, usage)
		end
		modules[#modules+1] = {
			Id=entry.Name, EntryPoint=path, Files={ { Path=path } },
			Info=info, Installed=true, Usage=usage,
		}
	end
	callback(modules)
	return { Cancel=function() end }
end

return provider
