--!strict
-- Client start.

local Camera = require(script.Controllers.Camera)
local Developer = require(script.Controllers.Developer)
local Effects = require(script.Controllers.Effects)
local Hud = require(script.Controllers.Hud)
local Input = require(script.Controllers.Input)
local Rig = require(script.Controllers.Rig)
local State = require(script.Controllers.State)

State.start()
Developer.start(Hud.start())
Input.start()
Effects.start()
Rig.start()
Camera.start()
