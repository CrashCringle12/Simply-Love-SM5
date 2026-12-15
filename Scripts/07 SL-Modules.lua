function GetModuleEntries()
	local root = "/" .. THEME:GetCurrentThemeDirectory():gsub("^/+", "") .. "Modules/"
	local files = FILEMAN:GetDirListing(root)
	table.sort(files)
	local entries = {}
	for _, file in ipairs(files) do
		file = file:gsub("/$", "")
		local path = root .. file
		local entry, directory
		if (file:match("[^.]+$") or ""):lower() == "lua" then
			entry = path
		elseif FILEMAN:DoesFileExist(path .. "/default.lua") then
			entry, directory = path .. "/default.lua", path .. "/"
		elseif FILEMAN:DoesFileExist(path .. "/" .. file .. ".lua") then
			entry, directory = path .. "/" .. file .. ".lua", path .. "/"
		end
		if entry then entries[#entries+1] = { Name=file, Path=entry, Directory=directory } end
	end
	return entries
end

-- Declared hosts will appear in the list of hosts for an operator to review and approve.
function RegisterModuleHosts(info)
	if not NETWORK or type(NETWORK.RegisterHost) ~= "function" or
		type(info) ~= "table" or type(info.RequiredHosts) ~= "table" then return end
	for _, host in ipairs(info.RequiredHosts) do
		if type(host) == "string" then NETWORK:RegisterHost(host) end
	end
end

-- Compare release versions, including prereleases such as 1.4.0-BETA.
local function ParseModuleVersion(version)
	if type(version) ~= "string" then return end
	local major, minor, patch, suffix = version:match("^(%d+)%.(%d+)%.(%d+)(.*)$")
	if not major then return end
	suffix = suffix:gsub("%+.*$", "")
	if suffix ~= "" and not suffix:match("^%-[%w.%-]+$") then return end
	local result = { tonumber(major), tonumber(minor), tonumber(patch), Prerelease={} }
	for part in suffix:gmatch("[^.]+") do
		if #result.Prerelease == 0 then part = part:sub(2) end
		result.Prerelease[#result.Prerelease+1] = part
	end
	return result
end

local function CompareModuleVersions(a, b)
	for i=1,3 do
		if a[i] ~= b[i] then return a[i] < b[i] and -1 or 1 end
	end
	local left, right = a.Prerelease, b.Prerelease
	if #left == 0 and #right > 0 then return 1 end
	if #right == 0 and #left > 0 then return -1 end
	for i=1,math.max(#left, #right) do
		if not left[i] then return -1 end
		if not right[i] then return 1 end
		if left[i] ~= right[i] then
			local x, y = tonumber(left[i]), tonumber(right[i])
			if x and y then return x < y and -1 or 1 end
			if x then return -1 end
			if y then return 1 end
			return left[i] < right[i] and -1 or 1
		end
	end
	return 0
end

-- Requirements describe installation eligibility; they do not execute code.
function GetModuleRequirementErrors(info, incompatible)
	local requirements = info and info[incompatible and "Incompatible" or "Requirements"]
	if requirements == nil then return {} end
	local function Text(key) return THEME:GetString("ScreenSelectModule", key) end
	local invalid = Text(incompatible and "InvalidIncompatible" or "InvalidRequirements")
	if type(requirements) ~= "table" or requirements.Invalid then return { invalid } end
	local errors = {}
	for key in pairs(requirements) do
		if key ~= "Game" and key ~= "MinGameVersion" and key ~= "MaxGameVersion" and key ~= "Modules" then
			return { invalid }
		end
	end
	local gameMatches = true
	if requirements.Game ~= nil then
		if type(requirements.Game) ~= "string" then return { invalid } end
		gameMatches = requirements.Game == ProductFamily()
		if not incompatible and not gameMatches then errors[#errors+1] = Text("RequiresGame") .. ": " .. requirements.Game end
	end
	local current = ParseModuleVersion(ProductVersion())
	local versionMatches = true
	local versions, bounds = {}, {}
	for _, bound in ipairs({ "MinGameVersion", "MaxGameVersion" }) do
		if requirements[bound] ~= nil then
			local version = ParseModuleVersion(requirements[bound])
			if not current or not version then return { invalid } end
			versions[bound] = version
			bounds[#bounds+1] = Text(bound) .. ": " .. requirements[bound]
			local comparison = CompareModuleVersions(current, version)
			if (bound == "MinGameVersion" and comparison < 0) or (bound == "MaxGameVersion" and comparison > 0) then
				versionMatches = false
				if not incompatible then errors[#errors+1] = Text(bound) .. ": " .. requirements[bound] end
			end
		end
	end
	if incompatible then
		if versions.MinGameVersion and versions.MaxGameVersion and
			CompareModuleVersions(versions.MinGameVersion, versions.MaxGameVersion) > 0 then return { invalid } end
		if (requirements.Game or #bounds > 0) and gameMatches and versionMatches then
			local description = requirements.Game or ProductFamily()
			if #bounds > 0 then description = description .. " (" .. table.concat(bounds, "; ") .. ")" end
			errors[#errors+1] = Text("IncompatibleGame") .. ": " .. description
		end
	end
	if requirements.Modules ~= nil then
		if type(requirements.Modules) ~= "table" then return { invalid } end
		local installed = {}
		for id in pairs(SL.ModuleInfo or {}) do installed[id] = true end
		for _, entry in ipairs(GetModuleEntries()) do installed[entry.Name] = true end
		for _, id in ipairs(requirements.Modules) do
			if type(id) ~= "string" or id == "" or id:find("[/\\:%c]") or id == "." or id == ".." then
				return { invalid }
			end
			if incompatible and installed[id] then
				errors[#errors+1] = Text("IncompatibleModule") .. ": " .. id
			elseif not incompatible and not installed[id] then
				errors[#errors+1] = Text("RequiresModule") .. ": " .. id
			end
		end
	end
	return errors
end
