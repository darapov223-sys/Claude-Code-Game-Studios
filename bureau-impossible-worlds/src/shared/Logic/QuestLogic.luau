--[[
	QuestLogic — выбор ежедневных/недельных заданий и подсчёт прогресса.
	Чистая логика, покрыта тестами.
]]

local QuestLogic = {}

local DAY = 86400
local WEEK = DAY * 7

function QuestLogic.DayNumber(unixTime: number): number
	return math.floor(unixTime / DAY)
end

function QuestLogic.WeekNumber(unixTime: number): number
	-- 1 января 1970 — четверг; сдвигаем, чтобы неделя начиналась с понедельника
	return math.floor((unixTime + 3 * DAY) / WEEK)
end

-- Детерминированный выбор count заданий из пула для игрока и периода.
-- Одинаковый результат на любом сервере, без хранения пула.
function QuestLogic.Pick(pool, count: number, userId: number, period: number)
	local rng = Random.new(userId * 7919 + period * 104729)
	local indices = {}
	for i = 1, #pool do
		indices[i] = i
	end
	for i = #indices, 2, -1 do
		local j = rng:NextInteger(1, i)
		indices[i], indices[j] = indices[j], indices[i]
	end
	local picked = {}
	for i = 1, math.min(count, #pool) do
		table.insert(picked, pool[indices[i]])
	end
	return picked
end

-- Подходит ли событие под требование задания.
function QuestLogic.Matches(questEvent: string, event: string): boolean
	return questEvent == event
end

-- Применяет событие к записи задания. Возвращает true, если задание только что выполнено.
function QuestLogic.Apply(entry, def, event: string, amount: number): boolean
	if entry.Done then
		return false
	end
	if not QuestLogic.Matches(def.Event, event) then
		return false
	end
	entry.Progress = math.min(def.Target, (entry.Progress or 0) + amount)
	if entry.Progress >= def.Target then
		entry.Done = true
		return true
	end
	return false
end

-- Строит свежий список заданий периода
function QuestLogic.Fresh(defs)
	local list = {}
	for _, def in defs do
		table.insert(list, { Id = def.Id, Progress = 0, Done = false })
	end
	return list
end

-- Список событий, которые порождает одно игровое действие.
-- Например, сбор SnowShard двигает "Collect:SnowShard" и "Collect:Any".
function QuestLogic.Expand(event: string, extra: { string }?): { string }
	local events = { event }
	local prefix = string.match(event, "^([^:]+):")
	if prefix and not string.find(event, ":Any$") then
		table.insert(events, prefix .. ":Any")
	end
	if extra then
		for _, e in extra do
			table.insert(events, e)
		end
	end
	return events
end

return QuestLogic
