local rowHeight = 28
local width = 284

return Def.ActorFrame{
	Def.Quad{
		InitCommand=function(self) self:zoomto(_screen.w*2, _screen.h*2):diffuse(Color.Black):diffusealpha(0.75) end
	},
	Def.Quad{
		InitCommand=function(self) self:zoomto(width, rowHeight*3+8):diffuse(Color.White) end
	},
	Def.Quad{
		InitCommand=function(self) self:zoomto(width-2, rowHeight*3+6):diffuse(Color.Black) end
	}
}
