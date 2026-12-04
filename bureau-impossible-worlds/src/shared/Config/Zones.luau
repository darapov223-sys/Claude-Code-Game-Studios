--[[
	Zones — зоны первого мира "Inside the Fridge" и их атмосфера.
	Offset — центр зоны относительно начала мира. Radius — где зона "открывается".
	Lighting — что клиент плавно включает, когда игрок входит в зону.
]]

local Zones = {}

Zones.WorldId = "Fridge"
Zones.WorldName = "Inside the Fridge"

Zones.List = {
	FrozenValley = {
		Name = "Frozen Valley",
		LocalName = "Ледяная долина",
		Offset = Vector3.new(0, 0, 0),
		Radius = 140,
		Music = "ValleyMusic",
		Ambience = "Wind",
		Lighting = {
			-- Золотисто-розовый свет низкого солнца на снегу
			Ambient = Color3.fromRGB(135, 140, 205),
			FogColor = Color3.fromRGB(215, 205, 255),
			Density = 0.22,
			Tint = Color3.fromRGB(255, 242, 252),
			Brightness = 2.6,
			ClockTime = 16.6,
		},
		MapColor = Color3.fromRGB(210, 235, 255),
	},
	CrystalCave = {
		Name = "Crystal Cave",
		LocalName = "Кристальная пещера",
		Offset = Vector3.new(-230, 0, -60),
		Radius = 90,
		Music = "CaveMusic",
		Ambience = "Drips",
		Lighting = {
			Ambient = Color3.fromRGB(40, 60, 110),
			FogColor = Color3.fromRGB(40, 70, 130),
			Density = 0.45,
			Tint = Color3.fromRGB(200, 220, 255),
			Brightness = 0.6,
			ClockTime = 20,
		},
		MapColor = Color3.fromRGB(110, 170, 255),
	},
	IceForest = {
		Name = "Ice Forest",
		LocalName = "Ледяной лес",
		Offset = Vector3.new(220, 0, -80),
		Radius = 110,
		Music = "ForestMusic",
		Ambience = "Chimes",
		Lighting = {
			Ambient = Color3.fromRGB(90, 80, 140),
			FogColor = Color3.fromRGB(150, 140, 210),
			Density = 0.36,
			Tint = Color3.fromRGB(235, 225, 255),
			Brightness = 1.4,
			ClockTime = 17.5,
		},
		MapColor = Color3.fromRGB(190, 160, 255),
	},
	FrozenLake = {
		Name = "Frozen Lake",
		LocalName = "Замёрзшее озеро",
		Offset = Vector3.new(30, 0, -260),
		Radius = 120,
		Music = "LakeMusic",
		Ambience = "IceCreak",
		Lighting = {
			Ambient = Color3.fromRGB(100, 140, 160),
			FogColor = Color3.fromRGB(180, 230, 240),
			Density = 0.3,
			Tint = Color3.fromRGB(225, 250, 255),
			Brightness = 2,
			ClockTime = 9,
		},
		MapColor = Color3.fromRGB(150, 230, 240),
	},
	DragonCave = {
		Name = "Secret Dragon Cave",
		LocalName = "Секретная пещера дракона",
		Offset = Vector3.new(-200, 0, -330),
		Radius = 40, -- только внутри пещеры, за дверью рун
		Music = "DragonMusic",
		Ambience = "Breath",
		Lighting = {
			Ambient = Color3.fromRGB(30, 50, 90),
			FogColor = Color3.fromRGB(20, 50, 90),
			Density = 0.5,
			Tint = Color3.fromRGB(180, 230, 255),
			Brightness = 0.4,
			ClockTime = 0,
		},
		MapColor = Color3.fromRGB(70, 140, 220),
		Secret = true,
	},
}

Zones.Order = { "FrozenValley", "CrystalCave", "IceForest", "FrozenLake", "DragonCave" }

Zones.Lobby = {
	-- Волшебный закат над летающим островом: тёплое солнце, сиреневые тени
	Ambient = Color3.fromRGB(150, 135, 190),
	FogColor = Color3.fromRGB(255, 185, 215),
	Density = 0.26,
	Tint = Color3.fromRGB(255, 240, 248),
	Brightness = 2.6,
	ClockTime = 17.4,
}

return Zones
