-- Юнит-тесты чистой логики: команды, прогрессия, задания, сохранения, антиспам.
-- Имя теста = сценарий -> ожидаемый результат.

local TeamLogic = require(Shared.Logic.TeamLogic)
local Progression = require(Shared.Logic.Progression)
local QuestLogic = require(Shared.Logic.QuestLogic)
local DataSchema = require(Shared.Logic.DataSchema)
local RateLimiter = require(Shared.Logic.RateLimiter)
local Levels = require(Shared.Config.Levels)
local Pets = require(Shared.Config.Pets)

local MAX = 4
local NOW = 1000

-- Команды ------------------------------------------------------------------
test("open team, 3 joins -> 4/4 and fifth rejected", function()
	-- Arrange
	local team = TeamLogic.New("t", 1, true)
	-- Act
	for id = 2, 4 do
		assert(TeamLogic.Join(team, id, MAX, NOW))
	end
	local ok, reason = TeamLogic.Join(team, 5, MAX, NOW)
	-- Assert
	expectEq(TeamLogic.Count(team), 4)
	expectEq(ok, false)
	expectEq(reason, "Команда заполнена")
end)

test("closed team without invite -> join rejected", function()
	local team = TeamLogic.New("t", 1, false)
	local ok = TeamLogic.Join(team, 2, MAX, NOW)
	expectEq(ok, false)
end)

test("closed team with live invite -> join allowed, invite consumed", function()
	local team = TeamLogic.New("t", 1, false)
	TeamLogic.Invite(team, 1, 2, 60, NOW)
	local ok = TeamLogic.Join(team, 2, MAX, NOW + 10)
	expectEq(ok, true)
	expectEq(team.Invites[2], nil)
end)

test("closed team with expired invite -> join rejected", function()
	local team = TeamLogic.New("t", 1, false)
	TeamLogic.Invite(team, 1, 2, 60, NOW)
	local ok = TeamLogic.Join(team, 2, MAX, NOW + 61)
	expectEq(ok, false)
end)

test("same player joins twice -> second rejected", function()
	local team = TeamLogic.New("t", 1, true)
	TeamLogic.Join(team, 2, MAX, NOW)
	local ok = TeamLogic.Join(team, 2, MAX, NOW)
	expectEq(ok, false)
	expectEq(TeamLogic.Count(team), 2)
end)

test("leader leaves -> next member becomes leader and is ready", function()
	local team = TeamLogic.New("t", 1, true)
	TeamLogic.Join(team, 2, MAX, NOW)
	local result = TeamLogic.Leave(team, 1)
	expectEq(result, "left")
	expectEq(team.Leader, 2)
	expectEq(team.Ready[2], true)
end)

test("last member leaves -> team disbanded", function()
	local team = TeamLogic.New("t", 1, true)
	expectEq(TeamLogic.Leave(team, 1), "disbanded")
end)

test("member not ready -> leader cannot start", function()
	local team = TeamLogic.New("t", 1, true)
	TeamLogic.Join(team, 2, MAX, NOW)
	local ok = TeamLogic.CanStart(team, 1)
	expectEq(ok, false)
end)

test("all ready -> only leader can start", function()
	local team = TeamLogic.New("t", 1, true)
	TeamLogic.Join(team, 2, MAX, NOW)
	TeamLogic.SetReady(team, 2, true)
	expectEq((TeamLogic.CanStart(team, 2)), false)
	expectEq((TeamLogic.CanStart(team, 1)), true)
end)

test("member leaves during launch -> team back to forming", function()
	local team = TeamLogic.New("t", 1, true)
	TeamLogic.Join(team, 2, MAX, NOW)
	team.State = "Launching"
	TeamLogic.Leave(team, 2)
	expectEq(team.State, "Forming")
end)

test("launching team -> new joins rejected", function()
	local team = TeamLogic.New("t", 1, true)
	team.State = "Launching"
	expectEq((TeamLogic.Join(team, 2, MAX, NOW)), false)
end)

test("non-leader kick -> rejected; leader kick -> removed", function()
	local team = TeamLogic.New("t", 1, true)
	TeamLogic.Join(team, 2, MAX, NOW)
	TeamLogic.Join(team, 3, MAX, NOW)
	expectEq((TeamLogic.Kick(team, 2, 3)), false)
	expectEq((TeamLogic.Kick(team, 1, 3)), true)
	expectEq(TeamLogic.IsMember(team, 3), false)
end)

-- Прогрессия ----------------------------------------------------------------
test("xp curve -> strictly increasing for levels 1..49", function()
	for level = 1, 48 do
		expect(Levels.XpToNext(level + 1) > Levels.XpToNext(level), "уровень " .. level)
	end
end)

test("first levels -> reachable with one expedition worth of xp (~800)", function()
	local level = Progression.AddXp(Levels, 1, 0, 800)
	expect(level >= 4, "уровень " .. level)
end)

test("xp exactly to next -> level up with zero remainder", function()
	local need = Levels.XpToNext(1)
	local level, xp, gained = Progression.AddXp(Levels, 1, 0, need)
	expectEq(level, 2)
	expectEq(xp, 0)
	expectEq(gained, 1)
end)

test("huge xp -> capped at max level 50", function()
	local level, xp = Progression.AddXp(Levels, 1, 0, 10 ^ 9)
	expectEq(level, 50)
	expectEq(xp, 0)
end)

test("negative xp -> ignored", function()
	local level, xp = Progression.AddXp(Levels, 3, 10, -500)
	expectEq(level, 3)
	expectEq(xp, 10)
end)

test("pet stat at level 1 -> base value; level 10 -> boosted", function()
	expectEq(Progression.PetStat(Pets, "Kreemi", 1, "Luck"), 10)
	expect(Progression.PetStat(Pets, "Kreemi", 10, "Luck") > 10)
	expectEq(Progression.PetStat(Pets, "Nope", 1, "Luck"), 0)
end)

-- Задания -------------------------------------------------------------------
local pool = {
	{ Id = "a" }, { Id = "b" }, { Id = "c" }, { Id = "d" }, { Id = "e" },
}

test("daily pick same user and day -> same quests (any server)", function()
	local a = QuestLogic.Pick(pool, 3, 42, 100)
	local b = QuestLogic.Pick(pool, 3, 42, 100)
	for i = 1, 3 do
		expectEq(a[i].Id, b[i].Id)
	end
end)

test("daily pick -> no duplicates", function()
	local seen = {}
	for _, q in QuestLogic.Pick(pool, 5, 7, 3) do
		expect(not seen[q.Id], "дубликат " .. q.Id)
		seen[q.Id] = true
	end
end)

test("quest reaches target -> done once, further events ignored", function()
	local def = { Event = "Scan", Target = 2 }
	local entry = { Progress = 0, Done = false }
	expectEq(QuestLogic.Apply(entry, def, "Scan", 1), false)
	expectEq(QuestLogic.Apply(entry, def, "Scan", 1), true)
	expectEq(QuestLogic.Apply(entry, def, "Scan", 1), false)
	expectEq(entry.Progress, 2)
end)

test("wrong event -> no progress", function()
	local entry = { Progress = 0, Done = false }
	QuestLogic.Apply(entry, { Event = "Scan", Target = 1 }, "Collect:Any", 1)
	expectEq(entry.Progress, 0)
end)

test("expand Collect:SnowShard -> also Collect:Any", function()
	local events = QuestLogic.Expand("Collect:SnowShard")
	expectEq(#events, 2)
	expectEq(events[2], "Collect:Any")
	expectEq(#QuestLogic.Expand("Scan"), 1)
	expectEq(#QuestLogic.Expand("ZoneDiscovered:Any"), 1)
end)

test("week number -> changes on Monday 00:00 UTC", function()
	local monday = 1704672000 -- 2024-01-08 00:00 UTC, понедельник
	expectEq(QuestLogic.WeekNumber(monday - 1) + 1, QuestLogic.WeekNumber(monday))
	expectEq(QuestLogic.WeekNumber(monday), QuestLogic.WeekNumber(monday + 6 * 86400 + 86399))
end)

-- Сохранения ----------------------------------------------------------------
test("old save without new fields -> fields added, values kept", function()
	local old = { Level = 7, Coins = 500, Tools = { Scanner = 2 } }
	local data = DataSchema.Reconcile(old)
	expectEq(data.Level, 7)
	expectEq(data.Coins, 500)
	expectEq(data.Tools.Scanner, 2)
	expectEq(data.Tools.Lantern, 1)
	expect(type(data.Pets) == "table")
	expectEq(data.Settings.Music, 0.6)
end)

test("corrupted field types -> replaced with defaults", function()
	local data = DataSchema.Reconcile({ Coins = "много", Inventory = 5, Level = 999 })
	expectEq(data.Coins, 0)
	expect(type(data.Inventory) == "table")
	expectEq(data.Level, 50)
end)

test("nil save -> fresh default profile", function()
	local data = DataSchema.Reconcile(nil)
	expectEq(data.Level, 1)
end)

test("new profiles -> independent tables (no shared state)", function()
	local a = DataSchema.New(1)
	local b = DataSchema.New(2)
	a.Inventory.SnowShard = 5
	expectEq(b.Inventory.SnowShard, nil)
end)

-- Антиспам ------------------------------------------------------------------
test("burst over limit -> blocked, then refills over time", function()
	local t = 0
	local limiter = RateLimiter.new(2, 3, function()
		return t
	end)
	expect(limiter:Allow("p"))
	expect(limiter:Allow("p"))
	expect(limiter:Allow("p"))
	expectEq(limiter:Allow("p"), false)
	t = 1
	expect(limiter:Allow("p"))
	expect(limiter:Allow("p"))
	expectEq(limiter:Allow("p"), false)
end)

test("different players -> separate buckets", function()
	local limiter = RateLimiter.new(1, 1, function()
		return 0
	end)
	expect(limiter:Allow("a"))
	expect(limiter:Allow("b"))
	expectEq(limiter:Allow("a"), false)
end)
