--!strict
-- Size-dependent character values. No Roblox APIs.

local Growth = {}

export type Settings = {
	MIN_SCALE: number,
	MAX_SCALE: number,
	SCALE_PER_DECADE: number,
	SCALE_CALORIES: number,
	BITE_SPEED_BONUS: number,
	DISPLAY_START: number,
	DISPLAY_CALORIES: number,
	DISPLAY_EXPONENT: number,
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

-- Size from all calories digested on this planet. Continuous and never falling.
function Growth.scale(lifetimeCalories: number, settings: Settings): number
	local grown = settings.SCALE_PER_DECADE * math.log10(1 + lifetimeCalories / settings.SCALE_CALORIES)
	return math.clamp(settings.MIN_SCALE + grown, settings.MIN_SCALE, settings.MAX_SCALE)
end

-- Size shown to the player in metres. Only a number, the character follows Growth.scale.
function Growth.displayMetres(lifetimeCalories: number, settings: Settings): number
	return settings.DISPLAY_START * (1 + lifetimeCalories / settings.DISPLAY_CALORIES) ^ settings.DISPLAY_EXPONENT
end

-- Time between two bites. Larger characters bite faster, the bite itself keeps its volume.
function Growth.biteSeconds(cooldown: number, scale: number, settings: Settings): number
	local share = (scale - settings.MIN_SCALE) / (settings.MAX_SCALE - settings.MIN_SCALE)
	return cooldown / (1 + settings.BITE_SPEED_BONUS * math.clamp(share, 0, 1))
end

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
