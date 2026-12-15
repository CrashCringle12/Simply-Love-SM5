local provider = {}

function provider.List(callback, force)
	local providers = {
		LoadActor(THEME:GetPathB("ScreenSelectModule", "overlay/GitHub.lua")),
	}
	MESSAGEMAN:Broadcast("ModuleProviders", { Providers=providers })
	local operation = { cancelled=false }
	function operation:Cancel()
		self.cancelled = true
		if self.request then self.request:Cancel() end
	end
	local modules, ids = {}, {}
	local index = 1
	local failure, failureDetail
	local refreshAt = GetTimeSinceStart()+3600
	local function ReadNext()
		if operation.cancelled then return end
		local source = providers[index]
		if not source then
			callback(#modules > 0 and modules or (not failure and {} or nil), failure, failureDetail, refreshAt)
			return
		end
		local current = index
		local request = source.List(function(list, error, detail, expires)
			if operation.cancelled then return end
			if expires then refreshAt = math.min(refreshAt, expires) end
			if error then
				failure, failureDetail = error, detail
			end
			if list then
				for _, module in ipairs(list) do
					if not ids[module.Id] then
						ids[module.Id] = true
						module.Provider = source
						modules[#modules+1] = module
					end
				end
			end
			index = index + 1
			ReadNext()
		end, force)
		if index == current then operation.request = request end
	end
	ReadNext()
	return operation
end

function provider.Download(module, onFile, callback)
	return module.Provider.Download(module, onFile, callback)
end

return provider
