--[[
	The suites "RunAll" runs, in order (TestRunner; `python tools/studio/push.py --test All`).
	Suite = the file in tests/; Globals are copied into _G first (the older Nen suites pick their
	mode there); Label names the run when one file is run in several modes.
	Not in the list: RenOutputSuite "Matrix" (needs a temporary Config change, see its header) and
	AuraLookSetup (a look-preview helper, not a test).
]]
return {
	{ Suite = "FrameDataSuite" },
	{ Suite = "StringSuite" },
	{ Suite = "CancelSuite" },
	{ Suite = "DefenceSuite" },
	{ Suite = "HitDetectionSuite" },
	{ Suite = "HardeningSuite" },
	{ Suite = "NenRegression" },
	{ Suite = "RenOutputSuite", Label = "RenOutput Main", Globals = { NenRenOutputMode = "Main" } },
	{ Suite = "RenOutputSuite", Label = "RenOutput Pressure", Globals = { NenRenOutputMode = "Pressure" } },
	{ Suite = "AuraPresenceSuite", Label = "AuraPresence Npc", Globals = { NenPresenceMode = "Npc" } },
	{ Suite = "AuraPresenceSuite", Label = "AuraPresence Player", Globals = { NenPresenceMode = "Player" } },
}
