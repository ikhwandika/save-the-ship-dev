--!strict
-- Device (V2.2): Tracks active input device ("Touch", "Pad", "Mouse").

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Device = {}

local current = "Mouse"

function Device.padKey(code: Enum.KeyCode): boolean
	local n = code.Name
	return string.sub(n, 1, 6) == "Button" or string.sub(n, 1, 4) == "DPad" or string.sub(n, 1, 10) == "Thumbstick"
end

local function of(input: InputObject): string?
	local t = input.UserInputType
	if t == Enum.UserInputType.Touch then
		return "Touch"
	elseif string.sub(t.Name, 1, 7) == "Gamepad" then
		return "Pad"
	elseif t == Enum.UserInputType.Keyboard then
		if Device.padKey(input.KeyCode) then
			return "Pad"
		end
		return if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then nil else "Mouse"
	elseif t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2 then
		return if UserInputService:GetLastInputType() == Enum.UserInputType.Touch then "Touch" else "Mouse"
	end
	return nil
end

function Device.now(): string
	return current
end

local heard: { (string) -> () } = {}

function Device.changed(fn: (string) -> ())
	table.insert(heard, fn)
end

local function set(to: string?)
	if to and to ~= current then
		current = to
		for _, fn in heard do
			task.spawn(fn, to)
		end
	end
end

function Device.read(input: InputObject): string
	set(of(input))
	return current
end

do
	local first = UserInputService:GetLastInputType()
	if first == Enum.UserInputType.Touch or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) then
		current = "Touch"
	elseif
		string.sub(first.Name, 1, 7) == "Gamepad"
		or GuiService.ViewportDisplaySize == Enum.DisplaySize.Large
		or (UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled)
	then
		current = "Pad"
	end
	UserInputService.InputBegan:Connect(function(input)
		set(of(input))
	end)
	UserInputService.InputChanged:Connect(function(input)
		if string.sub(input.UserInputType.Name, 1, 7) == "Gamepad" and input.Position.Magnitude > 0.3 then
			set("Pad")
		end
	end)
end

return Device
