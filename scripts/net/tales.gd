class_name Tales
extends RefCounted
## The story of every floor: who called, what is at stake, and what they say at the end.
##
## Each line is [who, text]. "who" is a key of PEOPLE.
##   start  before the work order
##   broke  what the client says when something breaks after the repair
##   end    when everything works, before the results

const PEOPLE := {
	"dot": {"name": "DOT", "job": "Dispatcher, Packet Works"},
	"finch": {"name": "MR. FINCH", "job": "Marrow & Finch, Accounting"},
	"bell": {"name": "MS. BELL", "job": "Teacher, Night School"},
	"nico": {"name": "NICO", "job": "Barista, Lantern Cafe"},
	"ines": {"name": "INES", "job": "Printer, Halden Print"},
	"client": {"name": "CLIENT", "job": ""},
}

const STORY := {
	0: {
		"start": [
			["dot", "Hello? Good, the phone works. I am Dot. I pulled the cables in this tower for thirty years."],
			["dot", "My knees are retired. My mouth is not. So you do the walking and I do the talking."],
			["dot", "You do not need to know anything about networks yet. Try things. Getting it wrong is how it sticks."],
		],
		"end": [
			["dot", "Look at that. Cables, addresses, a router, and three repairs. That is the whole job, only bigger."],
			["dot", "On the real floors I will ask you things first. Guessing is allowed. I explain it either way."],
		],
	},
	1: {
		"start": [
			["finch", "Thank goodness, a technician! It is payday, and the salary list is on our server."],
			["finch", "Three computers, and not one of them can open it. Forty people get no money tonight."],
			["dot", "The last technician walked out in the middle of this job. No goodbye. Signed everything with an R."],
			["dot", "One cable at a time. I am on the line, and I will ask you things as we go."],
		],
		"broke": ["finch", "It worked for a minute! Then the lights flickered and the payments stopped halfway."],
		"end": [
			["finch", "The list is open! Forty people say thank you."],
			["dot", "There is a note on that panel, signed R. \"It won't stay fixed.\" Now why would you write that?"],
		],
	},
	2: {
		"start": [
			["bell", "Six students, one final exam, and it starts in an hour. Yesterday every computer worked."],
			["bell", "This morning, nothing. And nobody touched anything. They all swear."],
			["dot", "Somebody always touched something. This time you build nothing. You find out what is wrong."],
			["dot", "Do not guess. Send a test, see where the message stops, and look right there."],
		],
		"broke": ["bell", "Oh no. Half the class just lost the exam page!"],
		"end": [
			["bell", "They are typing! It is the loveliest sound in the world."],
			["dot", "Those router cables were swapped on purpose, and labelled in R.'s handwriting. Who sabotages their own work?"],
		],
	},
	3: {
		"start": [
			["nico", "Tonight is poetry night, and we stream it. My grandma watches from her hospital bed."],
			["nico", "But the old Wi-Fi box died. No laptop gets on, and people are already ordering cocoa."],
			["dot", "Something new for you: Wi-Fi. No cables for the laptops. Well, almost none."],
			["nico", "Oh, and there is a black box in the rack that hums. Is it yours?"],
			["dot", "No. That one is not ours."],
		],
		"broke": ["nico", "It is gone again! And the first poem starts in five minutes!"],
		"end": [
			["nico", "Grandma is on! She is waving at the wrong side of the screen."],
			["dot", "That box had a sticker: UNIT 4 OF 5. So there are five of them. And R. knew."],
		],
	},
	4: {
		"start": [
			["ines", "Ten thousand festival posters go to print at midnight. If the file ever gets here."],
			["ines", "Design has the poster. Sales has the customer's changes. The two offices cannot reach each other."],
			["dot", "This one is a step up: two networks and two routers. Each router only knows its own side."],
			["dot", "I will talk less from here on. If you get lost, press the hint key. The first clue is always free."],
		],
		"broke": ["ines", "The file stopped at forty percent! The press is warm and the paper is loaded!"],
		"end": [
			["ines", "It is printing! You can smell the ink from the street."],
			["dot", "Somebody changed that route at 03:12 at night. User name: rook. So that is our R."],
		],
	},
	5: {
		"start": [
			["dot", "This time it is us. Our own website is down, and nobody in the tower can call for help."],
			["dot", "Finch, the school, the cafe, the print shop. They all start at that page."],
			["dot", "I will only ask you about what is new. The rest you know by now. I have watched you learn it."],
			["dot", "And there is a humming in the last bay. Whatever Rook was hiding from, I think it is in there."],
		],
		"broke": ["dot", "It dropped again. Two things at once this time. Somebody does not want us online."],
		"end": [
			["dot", "Listen. No humming. Thirty years in this tower, and I only hear it now that it stopped."],
			["dot", "I have nothing left to teach you. Pick up the phone, technician."],
		],
	},
}

## One reason to hurry for each kind of client on the endless floors.
const ENDLESS := {
	"home": ["The kids have homework online, and every screen says OFFLINE.",
		"It is our movie night. Three generations on one sofa, and nothing loads.",
		"I promised my sister a video call from the new flat. She is getting married!"],
	"shop": ["The till is offline and the queue is out of the door.",
		"Our biggest sale of the year started ten minutes ago. Without us.",
		"The delivery driver is waiting, and I cannot open a single order."],
	"clinic": ["The waiting room is full and I cannot open one patient file.",
		"There is a very nervous cat on the table and the x-ray will not load.",
		"Doctor Aydin starts in twenty minutes, and the schedule is gone."],
	"office": ["We move in today, and nothing is connected yet.",
		"The big presentation is at noon. The slides are on the server.",
		"The last company left us their cables. I think they left in a hurry."],
}
const ENDLESS_END := ["It works! You can send the bill, I will even pay it.", "You are quick. The last one took a week.",
	"Everything loads! Do you want a biscuit?", "I will tell the whole building about you."]


static func of(f: Dictionary) -> Dictionary:
	if not f.has("endless"):
		return STORY[int(f.id)]
	var n := absi(hash([f.id, f.client]))
	return {
		"start": [["client", ENDLESS[f.theme][n % 3]]],
		"end": [["client", ENDLESS_END[n % 4]]],
	}


## Name and job of a speaker. Clients on the endless floors carry the name of their company.
static func who(key: String, f: Dictionary) -> Dictionary:
	if key == "client":
		return {"name": String(f.client).to_upper(), "job": ""}
	return PEOPLE[key]
