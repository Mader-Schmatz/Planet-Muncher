--!strict
-- Types shared by server and client.

export type Upgrades = { stomach: number, digestion: number, auto: number }

export type PlayerData = {
	version: number,
	holes: string, -- Base64 of ChunkMask.encode, "" for an untouched cake
	planet: string,
	calories: number, -- to spend
	lifetimeCalories: number, -- everything digested on this planet, decides the size
	tool: number, -- tier on the current planet
	upgrades: Upgrades,
	stomach: { number }, -- eaten volume per layer in 1/256 voxels
}

-- What the client gets to draw the HUD.
export type State = {
	planet: string,
	calories: number,
	lifetimeCalories: number,
	tool: number,
	upgrades: Upgrades,
	stomachVoxels: number,
	stomachCapacity: number,
	stomachFull: boolean,
	atStation: boolean,
	eatenShare: number,
	done: boolean,
	rain: boolean,
}

return nil
