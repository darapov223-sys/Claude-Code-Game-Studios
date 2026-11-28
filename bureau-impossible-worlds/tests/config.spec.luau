-- Проверка целостности конфигов: всё, на что ссылаются задания, магазин и
-- питомцы, действительно существует. Ловит опечатки при добавлении контента.

local Pets = require(Shared.Config.Pets)
local Items = require(Shared.Config.Items)
local Quests = require(Shared.Config.Quests)
local Achievements = require(Shared.Config.Achievements)
local Shop = require(Shared.Config.Shop)
local Tools = require(Shared.Config.Tools)
local Zones = require(Shared.Config.Zones)
local GameConfig = require(Shared.Config.GameConfig)

local function validEvent(event)
	if event == "Intro" or event == "ExpeditionStart" or event == "Scan" or event == "ExpeditionComplete" or event == "CoopChallenge" or event == "HelpPlayer" then
		return true
	end
	local kind, arg = string.match(event, "^(%w+):(%w+)$")
	if kind == "Collect" then
		return arg == "Any" or Items.List[arg] ~= nil
	elseif kind == "ZoneDiscovered" then
		return arg == "Any" or Zones.List[arg] ~= nil
	elseif kind == "PetObtained" then
		return arg == "Any" or arg == "RarePlus" or Pets.List[arg] ~= nil
	elseif kind == "PuzzleSolved" then
		return arg == "Any" or arg == "TotemSequence" or arg == "ResonanceCrystals" or arg == "EchoBells" or arg == "IceLanterns" or arg == "DragonDoor"
	end
	return false
end

test("all quest events -> refer to real items/zones/pets/puzzles", function()
	for _, list in { Quests.Story, Quests.DailyPool, Quests.WeeklyPool } do
		for _, q in list do
			expect(validEvent(q.Event), q.Id .. ": " .. q.Event)
			expect(q.Target >= 1, q.Id)
		end
	end
end)

test("all quest ids -> unique", function()
	local seen = {}
	for _, list in { Quests.Story, Quests.DailyPool, Quests.WeeklyPool } do
		for _, q in list do
			expect(not seen[q.Id], "повтор " .. q.Id)
			seen[q.Id] = true
		end
	end
end)

test("achievement stats -> valid events, pet rewards exist", function()
	for _, a in Achievements.List do
		expect(validEvent(a.Stat), a.Id)
		if a.Reward.Pet then
			expect(Pets.List[a.Reward.Pet] ~= nil, a.Id)
		end
	end
end)

test("pet order -> lists every pet exactly once", function()
	local count = 0
	for _ in Pets.List do
		count += 1
	end
	expectEq(#Pets.Order, count)
	for _, id in Pets.Order do
		expect(Pets.List[id] ~= nil, id)
	end
end)

test("pet forms -> start at level 1, ascending, within max level", function()
	for id, def in Pets.List do
		expectEq(def.Forms[1].Level, 1, id)
		for i = 2, #def.Forms do
			expect(def.Forms[i].Level > def.Forms[i - 1].Level, id)
			expect(def.Forms[i].Level <= Pets.MaxLevel, id)
		end
		expect(Pets.Rarities[def.Rarity] ~= nil, id)
	end
end)

test("shop items -> known kinds, skins reference real pets, order complete", function()
	local kinds = { Trail = true, PetSkin = true, Decor = true, Emote = true }
	local count = 0
	for id, item in Shop.Items do
		count += 1
		expect(kinds[item.Kind], id)
		if item.Kind == "PetSkin" then
			expect(Pets.List[item.Pet] ~= nil, id)
		end
		if item.GamePass then
			expect(GameConfig.Monetization.GamePasses[item.GamePass] ~= nil, id)
		end
	end
	expectEq(#Shop.Order, count)
end)

test("daily reward cosmetics -> exist in shop", function()
	for day, reward in GameConfig.DailyRewards do
		if reward.Cosmetic then
			expect(Shop.Items[reward.Cosmetic] ~= nil, "день " .. day)
		end
	end
end)

test("tool upgrades -> every level above 1 has a cost and level requirement", function()
	for id, def in Tools.List do
		for i = 2, #def.Levels do
			expect(def.Levels[i].Cost ~= nil, id .. " " .. i)
			expect(def.Levels[i].RequiredLevel ~= nil, id .. " " .. i)
		end
	end
end)

test("zones -> order lists all zones", function()
	local count = 0
	for _ in Zones.List do
		count += 1
	end
	expectEq(#Zones.Order, count)
end)

test("not pay-to-win -> every pet obtainable through gameplay", function()
	local sources = { Story = true, CrystalCave = true, IceForest = true, FrozenLake = true, FrozenValley = true, Achievement = true, DragonCave = true }
	for id, def in Pets.List do
		expect(sources[def.Source], id .. ": " .. tostring(def.Source))
	end
end)
