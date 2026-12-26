extends RefCounted

enum State { PATROL, PURSUE, CHARGE, DISRUPTED, IDLE, SUSPICIOUS, INVESTIGATE, ALERT, SEARCH, RECOVER, RETURN, DEFEATED, REPOSITION }

var state:=State.PATROL
var suspicion:=0.
var time_in_state:=0.
var memory:=Vector3.ZERO
var visible:=false
var alarm:=false
var profile:Resource
var reacquire_left:=0.
var alert_delay:=.26

func transition(next:State) -> void:
	if next==state: return
	state=next
	time_in_state=0.

func listen(at:Vector3, intensity:float) -> void:
	if state in [State.DISRUPTED,State.RECOVER,State.DEFEATED,State.CHARGE] or visible: return
	memory=at
	suspicion=maxf(suspicion,intensity)
	if state in [State.PATROL,State.IDLE,State.SUSPICIOUS,State.RETURN]:
		transition(State.INVESTIGATE if intensity>=.36 else State.SUSPICIOUS)

func receive_alert(at:Vector3) -> void:
	if state in [State.DISRUPTED,State.RECOVER,State.DEFEATED,State.ALERT,State.PURSUE,State.CHARGE,State.REPOSITION] or visible: return
	memory=at
	suspicion=maxf(suspicion,.62)
	transition(State.INVESTIGATE)

func observe(dt:float, target:Vector3, in_view:bool, strength:float) -> void:
	visible=in_view
	if in_view:
		reacquire_left=.30
		memory=target
		suspicion=minf(1.,suspicion+dt*strength)
		if suspicion>=.99 and state not in [State.CHARGE,State.ALERT,State.PURSUE,State.REPOSITION]:
			transition(State.ALERT)
			alarm=true
		elif state in [State.IDLE,State.PATROL,State.RETURN]:
			transition(State.SUSPICIOUS)
	else:
		suspicion=maxf(0.,suspicion-dt*(.19 if state==State.SEARCH else .34))
		reacquire_left=maxf(0.,reacquire_left-dt)
		if reacquire_left<=0. and state in [State.PURSUE,State.ALERT,State.REPOSITION]: transition(State.SEARCH)

func tick(dt:float, arrived:bool) -> void:
	time_in_state+=dt
	match state:
		State.ALERT:
			if time_in_state>=alert_delay: transition(State.PURSUE)
		State.SUSPICIOUS:
			if not visible and time_in_state>.44: transition(State.INVESTIGATE)
		State.INVESTIGATE:
			if arrived or time_in_state>4.0: transition(State.SEARCH)
		State.SEARCH:
			if time_in_state>=profile.search_seconds: transition(State.RETURN)
		State.RETURN:
			if arrived: transition(State.IDLE)
		State.IDLE:
			if time_in_state>.55: transition(State.PATROL)
		State.RECOVER:
			if time_in_state>.52: transition(State.RETURN)
