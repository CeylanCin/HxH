--[[
	Runs server-authoritative meditation sessions. A session hosts one exercise module (see the
	Exercises folder) and knows nothing about awakening: the caller passes handlers.

	Flow: the server issues a challenge with a random nonce, delay and window; the client
	animates it and answers with the nonce. The server judges the answer with its own clock,
	accepts exactly one answer per challenge, and times out unanswered challenges as misses.
	Progress therefore requires real time and correct timing; replaying, spamming or fabricating
	responses only produces misses.

	Exercise module interface:
		Create(params, config) -> state
		BuildChallenge(state, rng) -> { Delay, Window, Payload }  (Payload is sent to the client)
		Judge(state, challenge, response, secondsSinceOpen) -> verdict ("Hit" or a miss reason)
		Apply(state, challenge, verdict) -> status ("Continue" | "Success" | "Failure"), events
		Describe(state) -> progress table for the client

	Handlers: OnEvent(player, event) -> boolean (false aborts the session),
	          OnEnd(player, reason) with reason "Success" | "Failure" | an interruption reason.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Nen.Config)
local Net = require(script.Parent.Net)
local EntityUtil = require(script.Parent.EntityUtil)

local MeditationService = {}

local exercises = {}
local sessions = {} -- [player] = session
local lastStart = {} -- [player] = os.clock()
local nextSessionId = 0
local rng = Random.new()

local function isPresent(session)
	local player = session.Player
	local root = EntityUtil.GetRoot(player)
	return player.Parent == Players
		and player.Character == session.Character
		and EntityUtil.IsAlive(player)
		and root ~= nil
		and (root.Position - session.Anchor).Magnitude <= Config.Meditation.MaxDriftStuds
end

local function finish(session, reason)
	if session.Ended then
		return
	end
	session.Ended = true
	session.Challenge = nil
	for _, connection in session.Connections do
		connection:Disconnect()
	end
	if sessions[session.Player] == session then
		sessions[session.Player] = nil
	end
	Net.Send(session.Player, "Session", { Active = false, Id = session.Id, Reason = reason })
	if session.Handlers.OnEnd then
		session.Handlers.OnEnd(session.Player, reason)
	end
end

local issueChallenge

local function judge(session, nonce, response)
	local challenge = session.Challenge
	if session.Ended or not challenge or challenge.Nonce ~= nonce then
		return
	end
	session.Challenge = nil -- exactly one judgement per challenge

	local verdict
	if response == nil then
		verdict = "Timeout"
	elseif not isPresent(session) then
		return finish(session, "Moved")
	else
		local sinceOpen = os.clock() - challenge.IssuedAt - challenge.Delay
		verdict = session.Exercise.Judge(session.State, challenge, response, sinceOpen)
	end

	local status, events = session.Exercise.Apply(session.State, challenge, verdict)
	Net.Send(session.Player, "Judged", {
		Id = session.Id,
		Nonce = nonce,
		Verdict = verdict,
		Progress = session.Exercise.Describe(session.State),
	})
	for _, event in events or {} do
		if session.Handlers.OnEvent and session.Handlers.OnEvent(session.Player, event) == false then
			return finish(session, "Aborted")
		end
	end
	if session.Ended then
		return
	end
	if status == "Success" or status == "Failure" then
		finish(session, status)
	else
		task.delay(Config.Meditation.ChallengeIntervalSeconds, issueChallenge, session)
	end
end

function issueChallenge(session)
	if session.Ended then
		return
	end
	if not isPresent(session) then
		return finish(session, "Moved")
	end
	local built = session.Exercise.BuildChallenge(session.State, rng)
	local nonce = rng:NextInteger(1, 2 ^ 30)
	session.Challenge = {
		Nonce = nonce,
		IssuedAt = os.clock(),
		Delay = built.Delay,
		Window = built.Window,
		Payload = built.Payload,
	}
	Net.Send(session.Player, "Challenge", {
		Id = session.Id,
		Nonce = nonce,
		Delay = built.Delay,
		Window = built.Window,
		Payload = built.Payload,
	})
	local timeout = built.Delay + built.Window + session.Config.LateToleranceSeconds + 0.05
	task.delay(timeout, judge, session, nonce, nil)
end

function MeditationService.IsActive(player)
	return sessions[player] ~= nil
end

function MeditationService.GetPurpose(player)
	local session = sessions[player]
	return session and session.Purpose
end

-- Returns ok, reason.
function MeditationService.Start(player, exerciseName, purpose, params, handlers)
	if sessions[player] then
		return false, "AlreadyMeditating"
	end
	if lastStart[player] and os.clock() - lastStart[player] < Config.Meditation.StartCooldownSeconds then
		return false, "Cooldown"
	end
	local exercise = exercises[exerciseName]
	local root = EntityUtil.GetRoot(player)
	if not exercise then
		return false, "UnknownExercise"
	end
	if not EntityUtil.IsAlive(player) or not root then
		return false, "NotAlive"
	end

	nextSessionId += 1
	lastStart[player] = os.clock()
	local config = Config.Exercises[exerciseName]
	local session = {
		Id = nextSessionId,
		Player = player,
		Character = player.Character,
		Purpose = purpose,
		ExerciseName = exerciseName,
		Exercise = exercise,
		Config = config,
		State = exercise.Create(params, config),
		Handlers = handlers or {},
		Anchor = root.Position,
		Connections = {},
		Ended = false,
	}
	sessions[player] = session
	local humanoid = EntityUtil.GetHumanoid(player)
	table.insert(session.Connections, humanoid.Died:Connect(function()
		finish(session, "Died")
	end))
	table.insert(session.Connections, player.CharacterRemoving:Connect(function()
		finish(session, "CharacterRemoved")
	end))

	Net.Send(player, "Session", {
		Active = true,
		Id = session.Id,
		Exercise = exerciseName,
		Purpose = purpose,
		Progress = exercise.Describe(session.State),
	})
	task.delay(Config.Meditation.FirstChallengeDelaySeconds, issueChallenge, session)
	return true
end

function MeditationService.Stop(player, reason)
	local session = sessions[player]
	if session then
		finish(session, reason or "Cancelled")
	end
end

function MeditationService.HandleResponse(player, response)
	local session = sessions[player]
	if not session or type(response) ~= "table" or type(response.Nonce) ~= "number" then
		return
	end
	judge(session, response.Nonce, response)
end

function MeditationService.Init(exerciseFolder)
	for _, module in exerciseFolder:GetChildren() do
		exercises[module.Name] = require(module)
	end
	Players.PlayerRemoving:Connect(function(player)
		MeditationService.Stop(player, "Left")
		lastStart[player] = nil
	end)
end

return MeditationService
