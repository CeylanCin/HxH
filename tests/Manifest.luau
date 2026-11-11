--[[
	The suites "RunAll" runs inside the game, in order (TestRunner;
	`python tools/studio/push.py --test All`). Suite = the file in tests/; Globals are copied into
	_G first (the older Nen suites pick their mode there); Label names the run when one file is run
	in several modes.

	Not in this list, because they must run as plain scripts in the MCP Server VM (they rely on
	its isolated module copies, or swap and reload the player) and need an awakened player:
	NenRegression, RenOutputSuite "Pressure", AuraPresenceSuite "Player". Procedure in
	vault/Tests/TestSuites.md. Also not here: RenOutputSuite "Matrix" (needs a temporary Config
	change, see its header) and AuraLookSetup (a look-preview helper, not a test).
]]
return {
	{ Suite = "FrameDataSuite" },
	{ Suite = "StringSuite" },
	{ Suite = "CancelSuite" },
	{ Suite = "DefenceSuite" },
	{ Suite = "HitDetectionSuite" },
	{ Suite = "HardeningSuite" },
	{ Suite = "NenCombatSuite" },
	{ Suite = "HatsuSuite" },
	{ Suite = "RenOutputSuite", Label = "RenOutput Main", Globals = { NenRenOutputMode = "Main" } },
	{ Suite = "AuraPresenceSuite", Label = "AuraPresence Npc", Globals = { NenPresenceMode = "Npc" } },
}
