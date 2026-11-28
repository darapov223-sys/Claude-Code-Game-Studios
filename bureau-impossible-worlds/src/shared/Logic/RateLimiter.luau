--[[
	RateLimiter — "ведро жетонов" для защиты RemoteEvent от спама.
	Время передаётся снаружи (clock), чтобы логику можно было тестировать.
]]

local RateLimiter = {}
RateLimiter.__index = RateLimiter

function RateLimiter.new(ratePerSecond: number, burst: number, clock: () -> number)
	local self = setmetatable({}, RateLimiter)
	self.Rate = ratePerSecond
	self.Burst = burst
	self.Clock = clock
	self.Buckets = {}
	return self
end

-- true, если запрос можно выполнить
function RateLimiter:Allow(key: any): boolean
	local now = self.Clock()
	local bucket = self.Buckets[key]
	if not bucket then
		bucket = { Tokens = self.Burst, Last = now }
		self.Buckets[key] = bucket
	end
	local elapsed = math.max(0, now - bucket.Last)
	bucket.Tokens = math.min(self.Burst, bucket.Tokens + elapsed * self.Rate)
	bucket.Last = now
	if bucket.Tokens >= 1 then
		bucket.Tokens -= 1
		return true
	end
	return false
end

function RateLimiter:Forget(key: any)
	self.Buckets[key] = nil
end

return RateLimiter
