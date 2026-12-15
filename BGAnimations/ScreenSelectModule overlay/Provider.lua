local provider = {}

function provider.List(callback)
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
	local function ReadNext()
		if operation.cancelled then return end
		local source = providers[index]
		if not source then
			callback(#modules > 0 and modules or (not failure and {} or nil), failure, failureDetail)
			return
		end
		local current = index
		local request = source.List(function(list, error, detail)
			if operation.cancelled then return end
			if not list then
				failure, failureDetail = error, detail
			else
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
		end)
		if index == current then operation.request = request end
	end
	ReadNext()
	return operation
end

function provider.Download(module, onFile, callback)
	return module.Provider.Download(module, onFile, callback)
end

return provider
