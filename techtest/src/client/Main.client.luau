-- 세계수 기술 시험 클라이언트 진입점
local ClimbController = require(script.Parent.ClimbController)
local TestHUD = require(script.Parent.TestHUD)
local GuardianIndicator = require(script.Parent.GuardianIndicator)
local Ambience = require(script.Parent.Ambience)

ClimbController.init()
TestHUD.init()
GuardianIndicator.init()
Ambience.init()
