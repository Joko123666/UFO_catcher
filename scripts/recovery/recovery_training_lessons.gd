extends RefCounted

# The training course has its own identity; never insert it into saved campaign
# indices, unlock claims, prices or reward tables.
const LESSONS := [
	{"id":"first_load","title":"첫 상자 회수","keys":"F → Space 유지","effect":"상자를 파란 회수구로 올리세요.","goal":"빗나가면 F로 다시 조준\n회수구에 닿으면 Space 놓기","phase":1,"picture":"recovery","practice_beam":1},
	{"id":"entry_steer","title":"진입 조종","keys":"W / A / S / D","effect":"키를 누르는 동안 기체가 움직입니다.","goal":"이제 상자 2개를 회수하고 귀환합니다. 먼저 기체를 움직여 보세요.","phase":0,"picture":"entry"},
	{"id":"entry_dodge","title":"진입 장애물 피하기","keys":"W / A / S / D","effect":"주황 장애물이 아래에서 다가옵니다.","goal":"장애물을 피해 회수 위치에 도착하세요.","phase":0,"picture":"entry"},
	{"id":"aim","title":"광선 조준","keys":"A / D","effect":"회수 중에는 광선의 각도를 바꿉니다.","goal":"조준선을 옆으로 움직여 보세요.","phase":1,"picture":"recovery"},
	{"id":"target","title":"정보 대상 선택","keys":"Tab","effect":"번호 표시가 다음 물건으로 옮겨갑니다.","goal":"정보 대상을 바꾸세요. 조준은 그대로입니다.","phase":1,"picture":"recovery"},
	{"id":"snap","title":"대상으로 재조준","keys":"F","effect":"선택한 물건의 현재 위치로 조준합니다.","goal":"조준선을 정보 대상에 맞추세요.","phase":1,"picture":"recovery"},
	{"id":"observe","title":"무게와 중심 확인","keys":"V 유지","effect":"색은 무게 · ◇ 표시는 무게중심입니다.","goal":"파랑 가벼움 · 노랑 보통\n주황 무거움 · 연료 무료","phase":1,"picture":"recovery"},
	{"id":"select_cw","title":"장비 선택","keys":"3 · 또는 Q / E","effect":"시계 방향 회전광선을 선택합니다.","goal":"선택된 장비 이름을 확인하세요.","phase":1,"picture":"recovery"},
	{"id":"turn_cw","title":"시계 방향 회전","keys":"F → Space 짧게","effect":"명중한 물건이 시계 방향으로 돕니다.","goal":"조금 회전하면 Space를 놓으세요.","phase":1,"picture":"recovery","practice_beam":3},
	{"id":"select_ccw","title":"반대 방향 선택","keys":"2 · 또는 Q / E","effect":"반시계 방향 회전광선을 선택합니다.","goal":"선택된 장비 이름을 확인하세요.","phase":1,"picture":"recovery"},
	{"id":"turn_ccw","title":"반시계 방향 회전","keys":"F → Space 짧게","effect":"명중한 물건이 반시계 방향으로 돕니다.","goal":"조금 회전하면 Space를 놓으세요.","phase":1,"picture":"recovery","practice_beam":2},
	{"id":"power","title":"광선 출력","keys":"W / S","effect":"출력과 연료 소모가 함께 바뀝니다.","goal":"출력 단계를 한 번 바꿔 보세요.","phase":1,"picture":"recovery"},
	{"id":"precision","title":"정밀 조준","keys":"Shift + A / D","effect":"조준선이 더 천천히 움직입니다.","goal":"Shift를 유지하며 조준해 보세요.","phase":1,"picture":"recovery"},
	{"id":"lift","title":"위로 운반","keys":"1 → F → Space 유지","effect":"물건에 표시된 위쪽으로 들어 올립니다.","goal":"기울면 2 / 3으로 자세를 고친 뒤 운반하세요.","phase":1,"picture":"recovery"},
	{"id":"capture","title":"안정 회수","keys":"1 + Space 유지 · F 재조준","effect":"회수구 안: Space 놓고 대기","goal":"2개 적재 · 다음 물건은 Tab → F","phase":1,"picture":"recovery"},
	{"id":"escape_steer","title":"이탈 조종","keys":"W / A / S / D","effect":"키를 놓으면 그 자리에서 멈춥니다.","goal":"좌우 또는 상하로 움직여 보세요.","phase":2,"picture":"escape"},
	{"id":"exit","title":"화물과 함께 귀환","keys":"W / A / S / D","effect":"주황 장애물이 위에서 다가옵니다.","goal":"장애물을 피해 화물과 함께 귀환하세요.","phase":2,"picture":"escape"},
]

static func make_stage(checkpoint: int) -> Dictionary:
	if checkpoint == 0:
		return {"id":"flight_training","title":"첫 상자 회수","summary":"F → Space","mission":"상자 1개 회수","training":true,
			"recovery_anchor":Vector2(725,-60),"target_types":[28],"target_masses":[1.2],
			"target_spawns":[Vector2(425,950)],"target_angles":[0.0],
			"rocks":[],"spikes":[],"obstacles":[],"winds":[],"fuel":180.0}
	var escaping := int(LESSONS[clampi(checkpoint,0,LESSONS.size()-1)].phase)==2
	return {"id":"flight_training","title":"비행 훈련 · 전용 회수장","summary":"키 → 반응 → 목표","mission":"상자 2개 회수 후 이탈","training":true,
		"recovery_anchor":Vector2(725,-60),"target_types":[] if escaping else [28,28],"target_masses":[] if escaping else [1.2,1.2],
		"target_spawns":[] if escaping else [Vector2(295,950),Vector2(395,950)],"target_angles":[] if escaping else [0.0,0.0],
		"rocks":[],"spikes":[],"obstacles":[],"winds":[],"fuel":180.0}
