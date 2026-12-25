class_name Narrator
extends Node
## Decides what Dot says at the bottom of the screen, and when she asks something. The words are in
## says.gd, jobs.gd and lessons.gd, subtitle.gd draws them.
##
## Lines:     when a step is done and something else comes next, when something breaks, and as a
##            reminder when nothing has happened for a while. Fewer on the higher floors.
## Questions: before a new idea, after a failed test, and once or twice after a success. Never more
##            than five on a floor. What was not right at once, or needed help, is asked again later.
##
## Game.progress.ideas keeps how well each idea sits: "shaky", "known" (right at once) or "solid"
## (right again later, when Dot asked why it works).

const MOST := 5
const REMIND := [28.0, 45.0, 75.0]      # seconds without progress, for easy, medium and hard floors

var level
var mentor

var _job := {}
var _asked := {}
var _count := 0
var _after := 0                        # questions asked after a success
var _want_after := false
var _about := ""                       # the step the open question belongs to
var _done := {}                        # ideas that came up on this floor
var _again_said := {}
var _opened := false
var _phase := "build"
var _idle := 0.0
var _turn := 0
var _helped := 0
var praise := ""                       # said once when a taught step is done


func _ready() -> void:
	_job = Jobs.of(level.f)


func sub() -> Subtitle:
	return level.subtitle


static func state(idea: String) -> String:
	return Game.progress.ideas.get(idea, "")


## 0 talks most, 2 least. Somebody who struggles hears more again.
func quiet() -> int:
	var n: int = mentor.support()
	return maxi(n - 1, 0) if _helped >= 2 or level.mistakes >= 3 else n


# ------------------------------------------------------------------ lines

## A new step began. `finished`: the one before was carried out, `by_dot`: not by the player.
func stepped(was: Dictionary, now: Dictionary, finished: bool, by_dot: bool) -> void:
	_idle = 0.0
	if _about != "":                     # the question was about the step that is over now
		sub().cancel()
		_about = ""
	var sim: NetSim = level.sim
	if finished:
		_done[Lessons.idea(sim, was)] = true
	if now.is_empty():
		return
	if not _opened:
		_opened = true
		sub().say(_job.open)
		return
	if level.phase != _phase:
		_phase = level.phase
		sub().say(Says.BROKE if _phase == "fix" else Says.missing(sim, now))
		return
	if praise != "":
		sub().say(praise)
		praise = ""
		return
	if not mentor._lesson.is_empty():      # Dot is teaching, that is enough talk
		return
	var kind := Says.kind(sim, now)
	var same := not was.is_empty() and Says.kind(sim, was) == kind
	var turn := was.is_empty() or Says.check(sim, was) != Says.check(sim, now)
	if quiet() == Mentor.HARD and not turn:
		return
	var said := []
	if finished and not by_dot and not same:
		var passed: bool = _phase == "build" and was.do in ["cable", "set"] and Says.check(sim, now) > Says.check(sim, was)
		said.append(Says.PASSED[Says.check(sim, was)] if passed else Says.done(sim, was))
	if same:
		if finished and not _again_said.has(kind) and now.do != "test":
			_again_said[kind] = true
			said.append(Says.AGAIN)
	elif not wants(Lessons.idea(sim, now), now.get("seen", false)):   # a question says it already
		said.append(Says.missing(sim, now))
	sub().say(" ".join(said.filter(func(t: String) -> bool: return t != "")))


## Called while the player works. Reminds of what is going on when nothing has happened for a while.
func idle(d: float, step: Dictionary) -> void:
	_idle += d
	if _idle < REMIND[quiet()] or sub().speaking() or not mentor._lesson.is_empty():
		return
	_idle = 0.0
	var lines := [Says.where(level.sim, step), Says.missing(level.sim, step), Says.STUCK]
	sub().say(lines[_turn % 3])
	_turn += 1


# ------------------------------------------------------------------ questions

func wants(idea: String, seen: bool) -> bool:
	if Game.testing or int(Game.settings.help) == 0 or not Lessons.IDEAS.has(idea) or _asked.has(idea):
		return false
	if _count >= (MOST if seen else MOST - 1):      # one place is kept for when something breaks
		return false
	var now := state(idea)
	return now == "shaky" or (now == "" and (seen or idea in _job.ask or level.f.has("endless")))


## Before a step, or right after the test that failed because of it.
func ask(idea: String, s: Dictionary, res := {}) -> bool:
	_asked[idea] = true
	var q := Lessons.question(level.sim, level.f, s, idea, res)
	if q.is_empty():
		return false
	_about = "%s" % idea
	_open(q, false)
	return true


## A request works, and there is more to do. A good moment to ask why.
func worked() -> void:
	_want_after = true


## Returns true when a question was opened.
func ask_after() -> bool:
	if not _want_after or Game.testing or int(Game.settings.help) == 0:
		return false
	_want_after = false
	if _after >= 2 or _count >= MOST:
		return false
	for idea in _job.after + _done.keys():
		if Lessons.AFTER.has(idea) and state(idea) != "solid" and not _asked.has("after " + idea):
			_asked["after " + idea] = true
			_after += 1
			_open(Lessons.after(idea), true)
			return true
	return false


func _open(q: Dictionary, after: bool) -> void:
	_count += 1
	_idle = 0.0
	sub().ask(q, func(first_try: bool, picks: Array) -> void:
		_about = ""
		Game.progress.ideas[q.key] = ("solid" if after else "known") if first_try else "shaky"
		Game.save_game()
		var right: String = picks[-1]
		mentor.remember({"kind": "question", "title": "A QUESTION", "text": q.ask, "button": "ASK ME AGAIN",
			"why": ("You said: %s. " % right if first_try else "First you said: %s. Then: %s. " % [picks[0], right]) + q.because,
			"redo": func() -> void: level.open_menu(Cards.question.bind(level, q, func(_f: bool, _p: Array) -> void: pass))}))


## Dot taught or did a step, so its idea needs practice and comes back as a question.
func helped(idea: String) -> void:
	_helped += 1
	if Lessons.IDEAS.has(idea) and not Game.testing:
		Game.progress.ideas[idea] = "shaky"
		Game.save_game()
