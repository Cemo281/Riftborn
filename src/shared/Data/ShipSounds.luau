--!strict
--[[
	ShipSounds

	Sons du vaisseau de transport (provenance : docs/SONS.md). Joués par Controllers/ShipAudio.
	`range` : son placé sur le vaisseau, avec sa distance de plein volume puis de silence ; sans
	`range`, le joueur l'entend partout pareil.
]]

export type Clip = {
	id: string,
	volume: number,
	speed: number?,
	looped: boolean?,
	range: NumberRange?,
}

local ShipSounds: { [string]: Clip } = {
	-- Sur le vaisseau : entendus par tous ceux qui sont autour
	engine = { id = "rbxassetid://106231150484150", volume = 0.6, looped = true, range = NumberRange.new(45, 500) },
	takeoff = { id = "rbxassetid://117203018073247", volume = 1.2, range = NumberRange.new(60, 700) },
	boost = { id = "rbxassetid://135912283549028", volume = 1.2, range = NumberRange.new(70, 1500) },
	rampClose = { id = "rbxassetid://2322899325", volume = 0.6, speed = 1.6, range = NumberRange.new(40, 200) },
	rampLand = { id = "rbxassetid://2322899325", volume = 0.4, speed = 1.6, range = NumberRange.new(25, 150) },

	-- Un autre membre du groupe atterrit
	landOther = { id = "rbxassetid://9113524237", volume = 0.7, speed = 0.85, range = NumberRange.new(12, 150) },

	-- Scène du passager
	cabin = { id = "rbxassetid://106231150484150", volume = 0.16, speed = 0.6, looped = true },
	arrive = { id = "rbxassetid://99181880134494", volume = 0.55 },
	rampOpen = { id = "rbxassetid://2322899325", volume = 0.5, speed = 1.4 },
	jump = { id = "rbxassetid://9126229255", volume = 0.7, speed = 0.8 },
	wind = { id = "rbxassetid://119669684568685", volume = 1, looped = true },
	leave = { id = "rbxassetid://136271495262812", volume = 0.5 },
	land = { id = "rbxassetid://9113524237", volume = 0.8, speed = 0.85 },
	landRubble = { id = "rbxassetid://132884577181863", volume = 0.6 },
}

return ShipSounds
