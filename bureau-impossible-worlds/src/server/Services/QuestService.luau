--[[
	QuestService — сюжет, ежедневные и недельные задания, достижения.
	Все системы сообщают о событиях через QuestService:Record(player, событие, количество).
	Награда за задание выдаётся ровно один раз: флаг Done/индекс сюжета сохраняются
	в профиле вместе с наградой в одной и той же записи.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Quests = require(Shared.Config.Quests)
local Achievements = require(Shared.Config.Achievements)
local QuestLogic = require(Shared.Logic.QuestLogic)

local QuestService = {}
local services

local dailyById, weeklyById = {}, {}
for _, def in Quests.DailyPool do
	dailyById[def.Id] = def
end
for _, def in Quests.WeeklyPool do
	weeklyById[def.Id] = def
end
QuestService.DailyById = dailyById
QuestService.WeeklyById = weeklyById

function QuestService:Init(registry)
	services = registry
end

function QuestService:Start()
	services.PlayerDataService:OnLoaded(function(player, data)
		self:RefreshPeriods(player, data)
		-- Достижения могли стать выполненными (например, после обновления игры)
		self:CheckAchievements(player, data)
	end)
end

-- Обновляет ежедневные/недельные задания, если наступил новый день/неделя
function QuestService:RefreshPeriods(player: Player, data)
	local now = os.time()
	local day = QuestLogic.DayNumber(now)
	local week = QuestLogic.WeekNumber(now)
	if data.Daily.Day ~= day then
		data.Daily.Day = day
		data.Daily.Quests = QuestLogic.Fresh(QuestLogic.Pick(Quests.DailyPool, Quests.DailyCount, player.UserId, day))
		services.PlayerDataService:Changed(player, "Daily")
	end
	if data.Weekly.Week ~= week then
		data.Weekly.Week = week
		data.Weekly.Quests = QuestLogic.Fresh(QuestLogic.Pick(Quests.WeeklyPool, Quests.WeeklyCount, player.UserId, week))
		services.PlayerDataService:Changed(player, "Weekly")
	end
end

local function questDone(player, def, label)
	services.SecurityService:Notify(player, label .. " выполнено: " .. def.Title, "Quest", "✅")
	services.SecurityService:Fire(player, "Effect", "QuestDone", { Title = def.Title })
	services.EconomyService:Grant(player, def.Reward, def.Title, true)
	local r = def.Reward
	local parts = {}
	if r.Coins then
		table.insert(parts, "+" .. r.Coins .. " 🪙")
	end
	if r.Crystals then
		table.insert(parts, "+" .. r.Crystals .. " 💎")
	end
	if r.Xp then
		table.insert(parts, "+" .. r.Xp .. " XP")
	end
	if #parts > 0 then
		services.SecurityService:Notify(player, table.concat(parts, "  "), "Reward", "🎁")
	end
end

function QuestService:CurrentStory(data)
	return Quests.Story[data.Story.Index]
end

-- Главная точка входа: игровое событие
function QuestService:Record(player: Player, event: string, amount: number?, extra: { string }?)
	local data = services.PlayerDataService:Get(player)
	if not data then
		return
	end
	amount = math.max(1, math.floor(amount or 1))
	self:RefreshPeriods(player, data)
	local events = QuestLogic.Expand(event, extra)

	for _, e in events do
		data.Stats[e] = (data.Stats[e] or 0) + amount
	end
	services.PlayerDataService:Changed(player, "Stats")

	-- Сюжет (по одному заданию за раз)
	local storyDef = self:CurrentStory(data)
	if storyDef then
		local entry = { Progress = data.Story.Progress, Done = false }
		for _, e in events do
			if QuestLogic.Apply(entry, storyDef, e, amount) then
				break
			end
		end
		data.Story.Progress = entry.Progress
		if entry.Done then
			-- Сначала двигаем индекс, потом награда — так награда не выдастся дважды
			data.Story.Index += 1
			data.Story.Progress = 0
			questDone(player, storyDef, "Сюжетное задание")
			local nextDef = self:CurrentStory(data)
			if nextDef then
				services.SecurityService:Notify(player, "Новое задание: " .. nextDef.Title, "Quest", "📜")
			end
		end
		services.PlayerDataService:Changed(player, "Story")
	end

	-- Ежедневные и недельные
	local function applyList(list, byId, label, key)
		local changed = false
		for _, entry in list do
			local def = byId[entry.Id]
			if def and not entry.Done then
				for _, e in events do
					if def.Event == e then
						changed = true
						if QuestLogic.Apply(entry, def, e, amount) then
							questDone(player, def, label)
						end
						break
					end
				end
			end
		end
		if changed then
			services.PlayerDataService:Changed(player, key)
		end
	end
	applyList(data.Daily.Quests, dailyById, "Ежедневное задание", "Daily")
	applyList(data.Weekly.Quests, weeklyById, "Недельное испытание", "Weekly")

	self:CheckAchievements(player, data)
end

function QuestService:CheckAchievements(player: Player, data)
	for _, def in Achievements.List do
		if not data.Achievements[def.Id] and (data.Stats[def.Stat] or 0) >= def.Target then
			data.Achievements[def.Id] = true
			services.PlayerDataService:Changed(player, "Achievements")
			services.SecurityService:Notify(player, "Достижение: " .. def.Title, "Achievement", def.Icon)
			services.SecurityService:Fire(player, "Effect", "Achievement", { Title = def.Title, Icon = def.Icon })
			services.EconomyService:Grant(player, def.Reward, def.Title)
		end
	end
end

return QuestService
