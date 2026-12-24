--!strict
-- RodPose (V2.2): Cast / wind-up / reel rod pose state, strictly gated by VS06_ActiveSlot == "Rod".

local RodPose = {}

export type State = {
	castAt: number,
	tugAt: number,
	tugDeg: number,
}

function RodPose.new(): State
	return {
		castAt = -100,
		tugAt = -100,
		tugDeg = 0,
	}
end

function RodPose.cast(p: State)
	p.castAt = os.clock()
end

function RodPose.tug(p: State, deg: number)
	p.tugAt = os.clock()
	p.tugDeg = deg
end

function RodPose.getCastAngleRad(p: State): number
	local age = os.clock() - p.castAt
	if age >= 0 and age < 0.38 then
		local u = age / 0.38
		return math.rad(-42 * math.sin(u * math.pi))
	end
	local tugAge = os.clock() - p.tugAt
	if tugAge >= 0 and tugAge < 0.22 then
		local u = tugAge / 0.22
		return math.rad(p.tugDeg * (1 - u) * 0.25)
	end
	return 0
end

return RodPose
