--!strict
-- LiveOpsConfig (V2.1): Scheduled Weekend Surge & LiveOps modifier hook (Zero Paid RNG).
-- FishingService reads GetActiveModifiers() on fish rolls without touching core service code.

export type ActiveModifiers = {
	LuckMult: number,
	MutationBonus: number,
	ActiveEventId: string?,
}

export type ScheduledEventDef = {
	Id: string,
	StartUtc: number,
	EndUtc: number,
	LuckMult: number,
	MutationBonus: number,
}

local LiveOpsConfig = {}

LiveOpsConfig.ScheduledEvents = {} :: { ScheduledEventDef }

function LiveOpsConfig.GetActiveModifiers(nowUtc: number?): ActiveModifiers
	local t = if type(nowUtc) == "number" then nowUtc else os.time()
	for _, ev in ipairs(LiveOpsConfig.ScheduledEvents) do
		if t >= ev.StartUtc and t <= ev.EndUtc then
			return {
				LuckMult = ev.LuckMult,
				MutationBonus = ev.MutationBonus,
				ActiveEventId = ev.Id,
			}
		end
	end
	return {
		LuckMult = 1.0,
		MutationBonus = 0,
		ActiveEventId = nil,
	}
end

return table.freeze(LiveOpsConfig)
