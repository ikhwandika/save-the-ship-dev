--!strict
-- IconRegistry (CR-05): Verified Roblox Asset IDs for Clean Floating-Icon Arcade HUD & Tool Rack.

local ContentProvider = game:GetService("ContentProvider")

local IconRegistry = {
	ico_tool_hammer = "rbxassetid://92969667314844",
	ico_tool_wrench = "rbxassetid://84348322772495",
	ico_tool_extinguisher = "rbxassetid://95807523298404",
	ico_tool_bucket = "rbxassetid://111487510556593",

	ico_hud_ship = "rbxassetid://106965434150539",
	ico_hud_water = "rbxassetid://78266704845371",
	ico_hud_salvage = "rbxassetid://82117798762072",
	ico_hud_fire = "rbxassetid://113726612534471",
	ico_hud_leak = "rbxassetid://77772754771673",
	ico_hud_power = "rbxassetid://99751238522147",
	ico_hud_helm = "rbxassetid://84812364887385",
	ico_hud_wheel = "rbxassetid://116189828221454",
	ico_hud_dev = "rbxassetid://113930110566394",
	ico_ui_close = "rbxassetid://124330474313606",
}

local _preloaded = false

function IconRegistry.GetToolIcon(toolName: string): string
	if toolName == "Hammer" then
		return IconRegistry.ico_tool_hammer
	elseif toolName == "Wrench" then
		return IconRegistry.ico_tool_wrench
	elseif toolName == "Extinguisher" then
		return IconRegistry.ico_tool_extinguisher
	elseif toolName == "Bucket" then
		return IconRegistry.ico_tool_bucket
	end
	return ""
end

function IconRegistry.PreloadAll()
	if _preloaded then
		return
	end
	_preloaded = true
	task.spawn(function()
		local assets = {}
		for k, v in pairs(IconRegistry) do
			if type(v) == "string" and string.sub(k, 1, 4) == "ico_" then
				table.insert(assets, v)
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(assets)
		end)
	end)
end

return IconRegistry
