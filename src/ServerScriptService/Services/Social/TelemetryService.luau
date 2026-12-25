--!strict
-- TelemetryService (VS-08): Lightweight AnalyticsService custom-event funnel & outcome logger.
-- Guarded via pcall so Studio offline/local playtests never error when AnalyticsService is disabled.

local AnalyticsService = game:GetService("AnalyticsService")

local TelemetryService = {}

function TelemetryService.LogEvent(player: Player?, eventName: string, customFields: { [string]: any }?)
	pcall(function()
		if player and player.Parent then
			(AnalyticsService :: any):LogCustomEvent(player, eventName, 1, customFields or {})
		end
	end)
end

function TelemetryService.LogCrewEvent(players: { Player }, eventName: string, customFields: { [string]: any }?)
	for _, p in ipairs(players) do
		TelemetryService.LogEvent(p, eventName, customFields)
	end
end

return TelemetryService
