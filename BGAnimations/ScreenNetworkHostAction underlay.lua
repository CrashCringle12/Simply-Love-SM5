local width = math.min(580, _screen.w-40)
return Def.ActorFrame{
	Def.Quad{
		InitCommand=function(self) self:FullScreen():diffuse(Color.Black):diffusealpha(0.75) end
	},
	Def.Quad{
		InitCommand=function(self) self:Center():zoomto(width+2, 262):diffuse(Color.White) end
	},
	Def.Quad{
		InitCommand=function(self) self:Center():zoomto(width, 260):diffuse(Color.Black) end
	}
}
