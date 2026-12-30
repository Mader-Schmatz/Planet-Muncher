--!strict
-- Size-dependent character values. No Roblox APIs.

local Growth = {}

export type Settings = {
	MIN_SCALE: number,
	MAX_SCALE: number,
	MAX_STEP_FACTOR: number,
	WALK_SPEED: number,
	WALK_SPEED_EXPONENT: number,
	JUMP_HEIGHT: number,
	REACH_BASE: number,
	REACH_PER_SCALE: number,
	CAMERA_MIN: number,
	CAMERA_MAX: number,
}

export type Stats = { walkSpeed: number, jumpHeight: number, reach: number, cameraMin: number, cameraMax: number }

-- Moves the scale towards the target by at most one factor step, so no single step is large enough to fling.
function Growth.step(current: number, target: number, settings: Settings): number
	local goal = math.clamp(target, settings.MIN_SCALE, settings.MAX_SCALE)
	if goal > current then
		return math.min(goal, current * settings.MAX_STEP_FACTOR)
	end
	return math.max(goal, current / settings.MAX_STEP_FACTOR)
end

function Growth.stats(scale: number, settings: Settings): Stats
	return {
		walkSpeed = settings.WALK_SPEED * scale ^ settings.WALK_SPEED_EXPONENT,
		jumpHeight = settings.JUMP_HEIGHT * scale,
		reach = settings.REACH_BASE + settings.REACH_PER_SCALE * scale,
		cameraMin = settings.CAMERA_MIN * scale,
		cameraMax = settings.CAMERA_MAX * scale,
	}
end

return Growth
