return Def.Quad{
	InitCommand=function(self)
		self:setsize(145,40):diffuse( GetCurrentColor(true) )
	end,
	FitChoicesCommand=function(self)
		local width, height = 145, 40
		for i=1,3 do
			local choice = self:GetParent():GetChild("Answer"..i.."Of3")
			width = math.max(width, choice:GetZoomedWidth()+24)
			height = math.max(height, choice:GetZoomedHeight()+12)
		end
		self:setsize(width, height)
	end
}
