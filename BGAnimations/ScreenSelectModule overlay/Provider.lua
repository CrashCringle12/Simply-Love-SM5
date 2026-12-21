local provider = {}

function provider.List(callback, force)
	local localProvider = LoadActor(THEME:GetPathB("ScreenSelectModule", "overlay/Local.lua"))
	local defaultProvider = LoadActor(THEME:GetPathB("ScreenSelectModule", "overlay/GitHub.lua"))
	local providers = { defaultProvider }
	MESSAGEMAN:Broadcast("ModuleProviders", { Providers=providers })
	table.insert(providers, 1, localProvider)
	local operation = { cancelled=false }
	function operation:Cancel()
		self.cancelled = true
		if self.request then self.request:Cancel() end
	end
	local records, ids = {}, {}
	local index = 1
	local failure, failureDetail
	local refreshAt = GetTimeSinceStart()+3600
	local function Publish(loading)
		local modules = {}
		for _, record in ipairs(records) do
			local module = record.Local or record.Online
			module.Provider = record.Provider or localProvider
			module.ProviderName = record.ProviderName or localProvider.Name
			module.ThirdParty = record.Online ~= nil and not record.Default
			module.Catalogs = record.Catalogs
			module.ProviderConflict = not record.Default and #record.Catalogs > 1
			modules[#modules+1] = module
		end
		callback(#modules > 0 and modules or (not failure and {} or nil),
			failure, failureDetail, refreshAt, loading)
	end
	local function ReadNext()
		if operation.cancelled then return end
		local source = providers[index]
		if not source then Publish(false); return end
		local current = index
		local request = source.List(function(list, error, detail, expires)
			if operation.cancelled then return end
			if expires then refreshAt = math.min(refreshAt, expires) end
			if error then failure, failureDetail = error, detail end
			for _, module in ipairs(list or {}) do
				if type(module) == "table" and type(module.Id) == "string" then
					local id = module.Id:lower()
					local record = ids[id]
					if not record then
						record = { Catalogs={}, Providers={} }
						ids[id] = record
						records[#records+1] = record
					end
					if source == localProvider then
						record.Local = module
					elseif not record.Providers[source] then
						record.Providers[source] = true
						local name = type(source.Name) == "string" and source.Name ~= "" and source.Name or
							THEME:GetString("ScreenSelectModule", "AdditionalProvider") .. " " .. current
						record.Catalogs[#record.Catalogs+1] = name
						if not record.Online or source == defaultProvider then
							record.Online = module
							record.Provider = source
							record.ProviderName = name
							record.Default = source == defaultProvider
						end
					end
				end
			end
			if source == localProvider then Publish(true) end
			if operation.cancelled then return end
			index = index + 1
			ReadNext()
		end, force)
		if index == current then operation.request = request end
	end
	ReadNext()
	return operation
end

function provider.Download(module, onFile, callback)
	if module.ProviderConflict or not module.Provider or not module.Provider.Download then
		callback(false, module.ProviderConflict and "ProviderConflict" or "InvalidCatalog")
		return { Cancel=function() end }
	end
	return module.Provider.Download(module, onFile, callback)
end

return provider
