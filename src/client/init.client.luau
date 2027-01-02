--!strict
-- Client start.

local Camera = require(script.Controllers.Camera)
local Hud = require(script.Controllers.Hud)
local Input = require(script.Controllers.Input)
local Rig = require(script.Controllers.Rig)

Hud.start()
Input.start()
Rig.start()
Camera.start()
