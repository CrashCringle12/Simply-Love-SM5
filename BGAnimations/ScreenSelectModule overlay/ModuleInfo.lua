-- Read literal metadata without running the module or evaluating expressions.
local function ReadString(source, position)
	local quote = source:sub(position, position)
	if quote == '"' or quote == "'" then
		local parts = {}
		local escapes = { n="\n", r="\r", t="\t", ['"']='"', ["'"]="'", ["\\"]="\\" }
		position = position + 1
		while position <= #source do
			local character = source:sub(position, position)
			if character == quote then return table.concat(parts), position+1 end
			if character == "\\" then
				position = position + 1
				character = source:sub(position, position)
				character = escapes[character] or character
			end
			parts[#parts+1] = character
			position = position + 1
		end
	else
		local equals = source:sub(position):match("^%[(=*)%[")
		if equals then
			local first = position + #equals + 2
			local finish = source:find("]" .. equals .. "]", first, true)
			if finish then
				return source:sub(first, finish-1):gsub("^\r?\n", ""), finish+#equals+2
			end
		end
	end
end

local function ReadStringList(source, position)
	if source:sub(position, position) ~= "{" then return end
	local hosts = {}
	position = position + 1
	while position <= #source do
		local space = source:sub(position):match("^[%s,]+")
		if space then
			position = position + #space
		elseif source:sub(position, position) == "}" then
			return hosts, position+1
		elseif source:sub(position, position+1) == "--" then
			local comment, finish = ReadString(source, position+2)
			position = comment and finish or (source:find("\n", position, true) or #source)+1
		else
			local host, finish = ReadString(source, position)
			if not host then return end
			hosts[#hosts+1] = host
			position = finish
		end
	end
end

local function ReadRequirements(source, position)
	if source:sub(position, position) ~= "{" then return { Invalid=true } end
	local requirements = {}
	position = position + 1
	while position <= #source do
		local rest = source:sub(position)
		local space = rest:match("^[%s,]+")
		if space then
			position = position + #space
		elseif rest:sub(1, 1) == "}" then
			return requirements, position+1
		elseif rest:sub(1, 2) == "--" then
			local comment, finish = ReadString(source, position+2)
			position = comment and finish or (source:find("\n", position, true) or #source)+1
		else
			local field, offset = rest:match("^([%a_][%w_]*)%s*=%s*()")
			if not field then break end
			local value, finish
			if field == "Modules" then
				value, finish = ReadStringList(source, position+offset-1)
			elseif field == "Game" or field == "MinGameVersion" or field == "MaxGameVersion" then
				value, finish = ReadString(source, position+offset-1)
			end
			if not value then break end
			requirements[field] = value
			position = finish
		end
	end
	return { Invalid=true }
end

local function ReadModuleInfo(source)
	local info = {}
	local fields = { Name=true, Description=true, Author=true, Version=true, Updated=true, RequiredHosts=true, Requirements=true, Incompatible=true }
	local _, position = source:find("%f[%w_]ModuleInfo%s*=%s*{")
	if position then
		position = position + 1
		while position <= #source do
			local rest = source:sub(position)
			local space = rest:match("^[%s,]+")
			if space then
				position = position + #space
			elseif rest:sub(1, 2) == "--" then
				local comment, finish = ReadString(source, position+2)
				position = comment and finish or (source:find("\n", position, true) or #source)+1
			else
				local field, offset = rest:match("^([%a_][%w_]*)%s*=%s*()")
				if not field then break end
				local value, finish = ReadString(source, position+offset-1)
				if not value and field == "RequiredHosts" then
					value, finish = ReadStringList(source, position+offset-1)
				end
				if field == "Requirements" or field == "Incompatible" then
					value, finish = ReadRequirements(source, position+offset-1)
					if not finish then info[field] = value; break end
				end
				if not value then break end
				if fields[field] then info[field] = value end
				position = finish
			end
		end
	end
	-- Also accept assignments such as t.ModuleInfo.Name = "My Module".
	for field in pairs(fields) do
		if not info[field] then
			local _, finish = source:find("ModuleInfo%." .. field .. "%s*=%s*")
			if finish then
				info[field] = ReadString(source, finish+1)
				if not info[field] and field == "RequiredHosts" then
					info[field] = ReadStringList(source, finish+1)
				end
				if field == "Requirements" or field == "Incompatible" then
					info[field] = ReadRequirements(source, finish+1)
				end
			end
		end
	end
	return info
end

-- This is a source summary, not a permission check or a complete Lua analysis.
local function ReadUsage(source, usage)
	usage = usage or {}
	local managers = {}
	for _, name in ipairs(usage.Managers or {}) do managers[name] = true end
	local position = 1
	while position <= #source do
		local character = source:sub(position, position)
		if source:sub(position, position+1) == "--" then
			local comment, finish = ReadString(source, position+2)
			position = comment and finish or (source:find("\n", position, true) or #source)+1
		elseif character == '"' or character == "'" or character == "[" then
			local value, finish = ReadString(source, position)
			position = value and finish or position+1
		else
			local first, finish, name = source:find("([%a_][%w_]*)", position)
			if first == position then
				if name:match("^[A-Z_]+$") and type(_G[name]) == "userdata" then managers[name] = true end
				position = finish + 1
			else
				position = position + 1
			end
		end
	end
	local names = {}
	for name in pairs(managers) do names[#names+1] = name end
	table.sort(names)
	usage.Managers = names
	usage.UsesNetwork = managers.NETWORK == true
	return usage
end

return { ReadModuleInfo=ReadModuleInfo, ReadUsage=ReadUsage }
