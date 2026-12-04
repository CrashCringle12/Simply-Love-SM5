local wallZoom = 2
local tintAmount = 0.7

-- seconds
local paintTime = 5
local holdTime = 3
local moveTime = 5

-- graffiti is scaled to fit in this box
local maxArtWidth = SCREEN_WIDTH * 0.445
local maxArtHeight = SCREEN_HEIGHT * 0.583
-- stop small images getting blurry (a 320px tall image can fill the screen)
local maxArtZoom = SCREEN_HEIGHT / 320
local maxPieces = 8

local cloudsPerSecond = 24
local cloudTime = 1.6
local cloudAlpha = 0.5
local cloudColors = { color("#c4149b"), color("#6b2fb5"), color("#12a89a"), color("#9daa12") }


local fadeInTime = 0.8
local paintDelay = 0.4
local cloudFadeIn = 0.15
local margin = SCREEN_HEIGHT * 0.02
-- also controls how big the clouds are
local maxPassHeight = SCREEN_HEIGHT * 0.104
local gridSize = 16
local numSteps = 120

local function RandomBetween(low, high)
	return low + (high - low) * math.random()
end

local artDir = VisualStyles.definitions.Lefts2.root .. "grafiti/"
local artFiles = {}
for _, file in ipairs(FILEMAN:GetDirListing(artDir, false, false)) do
	if ActorUtil.GetFileType(artDir .. file) == "FileType_Bitmap" then
		artFiles[#artFiles+1] = artDir .. file
	end
end

local unusedArt = {}
local function NextArt()
	if #unusedArt == 0 then
		for i, path in ipairs(artFiles) do unusedArt[i] = path end
	end
	return table.remove(unusedArt, math.random(#unusedArt))
end

local minX, minY = 0, 0

local pieces = {}
local pieceIndex = 1

local function Room(x, y, w, h)
	local room = math.huge
	for _, p in ipairs(pieces) do
		if p.x then
			room = math.min(room, math.max(math.abs(p.x - x) - (p.w + w)/2, math.abs(p.y - y) - (p.h + h)/2))
		end
	end
	return room
end

-- Try a bunch of random spots and keep whichever has the most room. Each new
-- piece fills the biggest gap it can find, so they end up spread over the wall.
local function MostRoom(RandomSpot, RoomAt)
	local bestX, bestY, bestRoom
	for _=1,20 do
		local x, y = RandomSpot()
		local room = RoomAt(x, y)
		if not bestRoom or room > bestRoom then bestX, bestY, bestRoom = x, y, room end
	end
	return bestX, bestY
end

-- Find the emptiest part of the whole wall and pan over to it. The view stops
-- at the wall's edges, so spots near them end up off to the side of the screen.
local function ChooseView()
	local edgeX, edgeY = maxArtWidth/2 + margin, maxArtHeight/2 + margin
	local x, y = MostRoom(
		function() return RandomBetween(edgeX, SCREEN_WIDTH - minX - edgeX), RandomBetween(edgeY, SCREEN_HEIGHT - minY - edgeY) end,
		function(x, y) return Room(x, y, 0, 0) end
	)
	return clamp(SCREEN_CENTER_X - x, minX, 0), clamp(SCREEN_CENTER_Y - y, minY, 0)
end


local clouds = {}
local cloudIndex = 0
-- the piece currently being painted
local spray

-- Zigzags down the piece as progress goes 0 to 1. Relative to the piece's center.
local function NozzlePosition(progress)
	return -spray.width/2 * math.cos(math.pi * spray.passes * progress),
	       spray.height * (progress - 0.5)
end

-- calls Paint(i, amount) for every grid point the spray reaches on this step
local function ForEachPainted(step, Paint)
	local nozzleX, nozzleY = NozzlePosition(step / numSteps)
	for i, point in ipairs(spray.points) do
		local dx, dy = point[1][1] - nozzleX, point[1][2] - nozzleY
		local falloff = 1 - (dx*dx + dy*dy) / spray.radius^2
		if falloff > 0 then Paint(i, falloff * falloff) end
	end
end

local function StartSpray(wallX, wallY)
	local piece = pieces[pieceIndex]
	local actor = piece.actor:stoptweening()
	actor:LoadTexture(NextArt())
	local texture = actor:GetTexture()
	local w, h = texture:GetSourceWidth(), texture:GetSourceHeight()
	local zoom = math.min(maxArtWidth / w, maxArtHeight / h, maxArtZoom)
	w, h = w * zoom, h * zoom

	-- somewhere on screen, as far from the other pieces as possible
	piece.w, piece.h = w, h
	piece.x, piece.y = MostRoom(
		function()
			return RandomBetween(SCREEN_LEFT + w/2 + margin, SCREEN_RIGHT - w/2 - margin) - wallX,
			       RandomBetween(SCREEN_TOP + h/2 + margin, SCREEN_BOTTOM - h/2 - margin) - wallY
		end,
		function(x, y) return Room(x, y, w, h) end
	)
	local right = texture:GetImageWidth() / texture:GetTextureWidth()
	local bottom = texture:GetImageHeight() / texture:GetTextureHeight()

	-- two different colors
	local color1 = math.random(#cloudColors)
	local color2 = (color1 + math.random(#cloudColors - 1) - 1) % #cloudColors + 1
	local passes = math.max(3, math.ceil(h / maxPassHeight))

	spray = {
		actor = actor,
		x = piece.x,
		y = piece.y,
		width = w,
		height = h,
		passes = passes,
		-- a bit wider than a pass so they overlap
		radius = h / passes * 1.5,
		colors = { cloudColors[color1], cloudColors[color2] },
		time = 0,
		step = 0,
		nextCloud = 0,
		points = {},
		vertices = {},
		totals = {},
	}

	-- The piece is a grid of quads that share their corner points, so fading a
	-- point in fades in the corners of every quad around it.
	local points, vertices = spray.points, spray.vertices
	for row=0,gridSize do
		for col=0,gridSize do
			local u, v = col / gridSize, row / gridSize
			points[#points+1] = { {(u-0.5) * w, (v-0.5) * h, 0}, {1, 1, 1, 0}, {u * right, v * bottom} }
		end
	end
	for row=0,gridSize-1 do
		for col=1,gridSize do
			local i = row * (gridSize+1) + col
			for _, j in ipairs{ i, i+1, i+gridSize+2, i+gridSize+1 } do
				vertices[#vertices+1] = points[j]
			end
		end
	end

	-- Work out how much paint each point gets in total, so each step can fade it in by its share and everything ends up fully visible.
	local totals = spray.totals
	for step=1,numSteps do
		ForEachPainted(step, function(i, amount) totals[i] = (totals[i] or 0) + amount end)
	end

	actor:SetNumVertices(#vertices)
	actor:SetVertices(vertices)
	actor:xy(piece.x, piece.y):diffusealpha(1)
end

local function RevealPoint(i, amount)
	local point = spray.points[i]
	point[2][4] = math.min(1, point[2][4] + amount / spray.totals[i])
end

local function AddCloud(progress)
	cloudIndex = cloudIndex % #clouds + 1
	local cloud = clouds[cloudIndex]

	local nozzleX, nozzleY = NozzlePosition(progress)
	local jitter, drift = spray.radius * 0.35, spray.radius * 0.4
	local x = spray.x + nozzleX + RandomBetween(-jitter, jitter)
	local y = spray.y + nozzleY + RandomBetween(-jitter, jitter)
	local zoom = spray.radius * 2.4 / cloud:GetWidth() * RandomBetween(0.8, 1.2)
	local rotation = RandomBetween(0, 360)
	-- random brightness so overlapping clouds don't merge into one flat blob
	local c = lerp_color(progress, spray.colors[1], spray.colors[2])
	local brightness = RandomBetween(0.55, 1.15)

	cloud:stoptweening()
		:xy(x, y):zoom(zoom * 0.5):rotationz(rotation)
		:diffuse(c[1] * brightness, c[2] * brightness, c[3] * brightness, 0)
		:linear(cloudFadeIn):zoom(zoom):diffusealpha(cloudAlpha)
		:linear(cloudTime):zoom(zoom * 1.5):diffusealpha(0)
		:rotationz(rotation + RandomBetween(-40, 40))
		:xy(x + RandomBetween(-drift, drift), y + RandomBetween(-drift, drift))
end

local function UpdateSpray(wall, delta)
	if not spray then return end

	-- cap this so a stutter (like loading the next image) doesn't skip ahead
	spray.time = spray.time + math.min(delta, 0.1)

	while spray.nextCloud <= math.min(spray.time, paintTime) do
		AddCloud(spray.nextCloud / paintTime)
		spray.nextCloud = spray.nextCloud + 1 / cloudsPerSecond
	end

	local progress = clamp((spray.time - paintDelay) / paintTime, 0, 1)
	local targetStep = math.floor(progress * numSteps)
	if spray.step < targetStep then
		while spray.step < targetStep do
			spray.step = spray.step + 1
			ForEachPainted(spray.step, RevealPoint)
		end
		if progress >= 1 then
			for _, point in ipairs(spray.points) do point[2][4] = 1 end
		end
		spray.actor:SetVertices(spray.vertices)
	end

	if progress >= 1 then
		spray = nil
		wall:queuecommand("Hold")
	end
end

-- Everything in here is stuck to the wall, so moving this frame pans the view.
-- (0,0) is the wall's top left corner.
local wall = Def.ActorFrame{
	InitCommand=function(self) self:SetUpdateFunction(UpdateSpray) end,
	OnCommand=function(self)
		self:xy(ChooseView()):sleep(fadeInTime):queuecommand("Paint")
	end,
	PaintCommand=function(self)
		if #artFiles == 0 then return self:queuecommand("Hold") end
		StartSpray(self:GetX(), self:GetY())
	end,
	HoldCommand=function(self)
		self:sleep(holdTime):queuecommand("MoveView")
	end,
	MoveViewCommand=function(self)
		-- start fading out the oldest piece while we pan over to the next spot
		pieceIndex = pieceIndex % maxPieces + 1
		local piece = pieces[pieceIndex]
		piece.x, piece.y = nil, nil
		piece.actor:stoptweening():linear(1):diffusealpha(0)

		self:smooth(moveTime):xy(ChooseView()):queuecommand("Paint")
	end,

	Def.Sprite{
		Texture="./1858127.jpg",
		InitCommand=function(self)
			local w, h = self:GetWidth(), self:GetHeight()
			local zoom = math.max(SCREEN_WIDTH / w, SCREEN_HEIGHT / h) * wallZoom
			minX, minY = SCREEN_WIDTH - w * zoom, SCREEN_HEIGHT - h * zoom
			self:align(0, 0):zoom(zoom):diffuse(1 - tintAmount, 1 - tintAmount, 1 - tintAmount, 1)
		end,
	},
}

for i=1,maxPieces do
	wall[#wall+1] = Def.ActorMultiVertex{
		InitCommand=function(self)
			pieces[i] = { actor=self }
			self:SetDrawState{Mode="DrawMode_Quads"}
			self:diffusealpha(0)
		end,
	}
end

for i=1,math.ceil(cloudsPerSecond * (cloudFadeIn + cloudTime)) + 2 do
	wall[#wall+1] = Def.Sprite{
		Texture="./cloud.png",
		InitCommand=function(self)
			clouds[i] = self
			self:diffusealpha(0)
		end,
	}
end

return Def.ActorFrame{
	InitCommand=function(self) self:diffusealpha(0) end,
	OnCommand=function(self) self:accelerate(fadeInTime):diffusealpha(1) end,
	wall,
}
