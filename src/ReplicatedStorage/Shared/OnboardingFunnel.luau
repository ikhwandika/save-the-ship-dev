--!strict
-- OnboardingFunnel (Soft Launch v1.0): 5-Step Cross-Place Analytics Funnel.
-- Guarded with pcall + once-per-player-per-session deduplication.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local OnboardingFunnel = {}

local _sent: { [number]: { [number]: boolean } } = {}

if RunService:IsServer() then
	Players.PlayerRemoving:Connect(function(p: Player)
		_sent[p.UserId] = nil
	end)
end

function OnboardingFunnel.LogStep(player: Player?, step: number, stepName: string)
	if not RunService:IsServer() or not player or not player.Parent then
		return
	end
	local uid = player.UserId
	local map = _sent[uid]
	if not map then
		map = {}
		_sent[uid] = map
	end
	if map[step] then
		return
	end
	map[step] = true

	task.spawn(function()
		pcall(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, step, stepName)
		end)
	end)
end

return OnboardingFunnel
