local leftsWidth, leftsHeight = 1667, 457
local twoHeight = 608

local leftsZoom = math.min(SCREEN_HEIGHT * 0.314 / leftsHeight, SCREEN_WIDTH * 0.9 / leftsWidth)

return {
	id = "Lefts2",
	name = "Lefts 2",
	choice = "🎨",
	textColorOverBackground = { default = Color.White },
	background = { type = "actor", file = "Background.lua" },
	assets = {
		["TitleMenu (doubleres).png"] = "LEFTS.png",
		TitleLogo = "2.png",
	},
	title = {
		textY = SCREEN_HEIGHT * -0.344,
		textZoom = leftsZoom,
		logoY = SCREEN_HEIGHT * 0.073,
		logoZoom = SCREEN_HEIGHT * 0.317 / twoHeight,
		infoY = SCREEN_HEIGHT * -0.427,
	},
	sounds = {
		menuMusic = "Return Of The Mack 8bit.ogg",
		evaluationMusic = "Return of the Mack 64.ogg",
	}
}
