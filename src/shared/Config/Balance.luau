--!strict
-- All tunable numbers except tools and layers.

return {
	Plot = {
		VOXEL_SIZE = 4, -- fixed by the engine
		SURFACE_OFFSET = 2, -- the engine draws terrain this many studs outside the filled volume (measured)
		SIZE_X = 128,
		SIZE_Y = 64,
		SIZE_Z = 128,
		MAX_PLOTS = 6,
		SPACING = 1024, -- studs between plot origins, multiple of the voxel size
		PLATFORM_DEPTH = 128,
		PLATFORM_THICKNESS = 8,
		WALL_THICKNESS = 8,
		WALL_HEIGHT = 400, -- above the surface
		LOAD_BUDGET_SECONDS = 0.006, -- terrain work per frame while loading
		SCRATCH_SIZES = 64, -- different box sizes whose terrain tables are kept for reuse
	},
	Dig = {
		PENETRATION = 0.6, -- how far the bite centre moves into the cake, relative to half the bite depth
		REACH_TOLERANCE = 1.1,
		COOLDOWN_TOLERANCE = 0.08, -- seconds a request may arrive early, the average rate stays limited
	},
	Growth = {
		MIN_SCALE = 0.6, -- start size, fits into a shaft dug straight down with the teaspoon
		MAX_SCALE = 16,
		SCALE_PER_DECADE = 4.7, -- k: size gained each time the calories grow tenfold
		SCALE_CALORIES = 8000, -- c0: calories at which the growth becomes logarithmic
		BITE_SPEED_BONUS = 0.25, -- the largest character bites this much faster
		MAX_STEP_FACTOR = 1.15,
		STEP_SECONDS = 0.5,
		WALK_SPEED = 16,
		WALK_SPEED_EXPONENT = 0.6,
		JUMP_HEIGHT = 7.2,
		-- Displayed size in metres, grows without limit
		DISPLAY_START = 0.05,
		DISPLAY_CALORIES = 100,
		DISPLAY_EXPONENT = 0.9,
		REACH_BASE = 10,
		REACH_PER_SCALE = 8,
		CAMERA_MIN = 6,
		CAMERA_MAX = 24,
	},
	Stomach = {
		TICK_SECONDS = 0.25,
		MIN_FREE_SHARE = 0.02, -- below this free share the stomach counts as full
		BITE_PAUSE_SECONDS = 1.5, -- the station waits this long after a bite, so eating and digesting take turns
		STATION_RADIUS = 20,
		STATION_RADIUS_PER_SCALE = 2,
		STATION_DISTANCE = 24, -- studs between the station and the edge of the cake
	},
	Planet = {
		DONE_SHARE = 0.8, -- eaten share that completes a planet, together with the opened core
	},
	Rescue = {
		SECONDS = 90, -- crumb rain lasts this long at most until the next tool is affordable
	},
	Remote = {
		CONTROL_COOLDOWN = 0.2, -- buying and "to the top"
		TEST_COOLDOWN = 1,
	},
	Spike = {
		SIX_PLAYER_SECONDS = 20,
		SETTLE_SECONDS = 3, -- pause after filling plots, so building them is not measured
		BOT_BITE_SECONDS = 0.25,
		TIMED_BITES = 60,
		SCRATCH_SIZE = 32, -- voxels per axis of the test area
		STATUS_SECONDS = 0.5,
		FPS_WINDOW_SECONDS = 10,
	},
	Data = {
		STORE_NAME = "Player_1", -- phase 0 used "Spike_1"
		VERSION = 2,
	},
}
