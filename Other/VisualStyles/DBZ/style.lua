return {
	id = "DBZ",
	name = "DBZ",
	choice = "🐉",
	-- the Hyperbolic Time Chamber is bright white, so use dark text
	textColorOverBackground = {
		default = Color.Black,
	},
	background = { type = "actor", file = "timechamber.lua" },
	title = { textY = -200, textZoom = 0.75, textRotation = -1, logoY = -20, logoZoom = 0.23, logoRotation = 0.25, infoY = -170 },
	assets = {
		TitleLogo = "TitleLogo.png",
	},
	sounds = {
		menuMusic = "DragonBall.ogg",
	},
}
