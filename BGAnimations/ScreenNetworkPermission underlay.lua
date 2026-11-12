local paneWidth = math.min(640, _screen.w-40)
local paneHeight = 400
local borderWidth = 2
local screen = "ScreenNetworkPermission"
local spacingX = THEME:GetMetric(screen, "KeySpacingX")
local spacingY = THEME:GetMetric(screen, "KeySpacingY")

local af = Def.ActorFrame{
	-- Match the darkened background and bordered panels used by song search.
	Def.Quad{
		InitCommand=function(self) self:FullScreen():diffuse(Color.Black):diffusealpha(0.8) end
	},
	Def.Quad{
		InitCommand=function(self)
			self:Center():zoomto(paneWidth+borderWidth, paneHeight+borderWidth):diffuse(Color.White)
		end,
		PinEntryCommand=function(self) self:y(_screen.cy-25):zoomto(452, 352) end,
		ManageCommand=function(self) self:y(_screen.cy):zoomto(paneWidth+borderWidth, paneHeight+borderWidth) end
	},
	Def.Quad{
		InitCommand=function(self) self:Center():zoomto(paneWidth, paneHeight):diffuse(Color.Black) end,
		PinEntryCommand=function(self) self:y(_screen.cy-25):zoomto(450, 350) end,
		ManageCommand=function(self) self:y(_screen.cy):zoomto(paneWidth, paneHeight) end
	},
	Def.Quad{
		InitCommand=function(self)
			self:xy(_screen.cx, _screen.cy-154):zoomto(paneWidth-28, borderWidth):diffuse(GetCurrentColor())
		end,
		PinEntryCommand=function(self) self:zoomto(422, borderWidth) end,
		ManageCommand=function(self) self:zoomto(paneWidth-28, borderWidth) end
	}
}

-- Only presentation changes here; the engine keeps the PIN and handles input.
local keypad = Def.ActorFrame{
	PinEntryCommand=function(self) self:visible(true) end,
	ManageCommand=function(self) self:visible(false) end,
	Def.Quad{
		InitCommand=function(self) self:xy(_screen.cx, _screen.cy-75):zoomto(232, 42):diffuse(Color.White) end
	},
	Def.Quad{
		InitCommand=function(self) self:xy(_screen.cx, _screen.cy-75):zoomto(230, 40):diffuse(Color.Black) end
	}
}

for i=0,11 do
	local x = THEME:GetMetric(screen, "KeypadX") + (i%3-1)*spacingX
	local y = THEME:GetMetric(screen, "KeypadY") + math.floor(i/3)*spacingY
	keypad[#keypad+1] = Def.Quad{
		InitCommand=function(self) self:xy(x, y):zoomto(90, 36):diffuse(Color.White) end
	}
	keypad[#keypad+1] = Def.Quad{
		InitCommand=function(self) self:xy(x, y):zoomto(88, 34):diffuse(Color.Black) end
	}
end

af[#af+1] = keypad
return af
