local ADDON_NAME, ns = ...

ns.UI = ns.UI or {}
local TutorialPanel = ns.UI.TutorialPanel or {}
TutorialPanel.__index = TutorialPanel
ns.UI.TutorialPanel = TutorialPanel

local internal = TutorialPanel.internal or {}
TutorialPanel.internal = internal

local COLORS = ns.Theme:Current()
local COACH_HEIGHT = 142
local COACH_TOP = 77
local HUB_WIDTH = 560
local HUB_HEIGHT = 392
local TOC_VISIBLE = 3

internal.COLORS = COLORS
internal.COACH_HEIGHT = COACH_HEIGHT
internal.COACH_TOP = COACH_TOP
internal.HUB_WIDTH = HUB_WIDTH
internal.HUB_HEIGHT = HUB_HEIGHT
internal.TOC_VISIBLE = TOC_VISIBLE
internal.setColor = ns.SetTextColor
