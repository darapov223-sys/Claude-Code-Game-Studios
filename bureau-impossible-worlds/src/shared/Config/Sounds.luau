--[[
	Sounds — все звуки и музыка.

	ВАЖНО: Id звуков нужно вставить из Roblox Creator Store (раздел Audio,
	фильтр "by Roblox" — это лицензированная музыка, её можно использовать
	бесплатно). Пустая строка = звук пока не настроен, игра просто молчит,
	ошибок не будет.

	Как вставить: найдите звук в Creator Store → "Copy Asset ID" →
	впишите сюда "rbxassetid://ЧИСЛО".

	Встроенные звуки Roblox (rbxasset://sounds/...) идут вместе со Studio,
	поэтому работают сразу.
]]

local Sounds = {}

Sounds.Music = {
	LobbyMusic = { Id = "", Volume = 0.35 },
	ValleyMusic = { Id = "", Volume = 0.35 },
	CaveMusic = { Id = "", Volume = 0.35 },
	ForestMusic = { Id = "", Volume = 0.35 },
	LakeMusic = { Id = "", Volume = 0.35 },
	DragonMusic = { Id = "", Volume = 0.35 },
}

Sounds.Ambience = {
	Wind = { Id = "", Volume = 0.25 },
	Drips = { Id = "", Volume = 0.25 },
	Chimes = { Id = "", Volume = 0.2 },
	IceCreak = { Id = "", Volume = 0.2 },
	Breath = { Id = "", Volume = 0.25 },
}

Sounds.Effects = {
	Click = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.5 },
	Reward = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.6 },
	LevelUp = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.8, Pitch = 0.8 },
	Portal = { Id = "", Volume = 0.7 },
	Crystal = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.4, Pitch = 1.5 },
	Scan = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.4, Pitch = 0.6 },
	PuzzleSolved = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.8, Pitch = 1.2 },
	PetHappy = { Id = "", Volume = 0.5 },
	PetSurprised = { Id = "", Volume = 0.5 },
	Collect = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.35, Pitch = 1.8 },
	Error = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.4, Pitch = 0.5 },
}

return Sounds
