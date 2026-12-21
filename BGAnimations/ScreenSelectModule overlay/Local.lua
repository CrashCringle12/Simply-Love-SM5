local provider = { Name=THEME:GetString("ScreenSelectModule", "LocalProvider") }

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
		modules[#modules+1] = {
			Id=entry.Name, EntryPoint=path, Files={ { Path=path } },
			Info=info, Installed=true,
		}
	end
	callback(modules)
	return { Cancel=function() end }
end

return provider
