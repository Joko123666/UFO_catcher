# 이벤트씬 작성과 삽입

이벤트 표시 틀은 `scenes/ui/dialogue_window.tscn`, 도움말은 `help_window.tscn`에서 편집한다. 대사 데이터와 연결 API는 유지한다. [UI 씬 편집과 재사용](ui_scene_refactor_2026-10-18.md).

2026-10-18부터 정지·입력·포커스 복원은 공통 화면 관리자가 처리한다. 이벤트 작성 형식과 연결 API는 같다. [통합 구조](structure_improvement_2026-10-18.md).

이벤트는 JSON에 대사·그림·대기·커스텀 Godot 씬을 순서대로 적고, 임무 시작 전이나 결과 화면 뒤에 연결한다. 재생 중에는 물리·연료·임무 시간이 멈춘다. 종료하면 이전 정지 상태와 키보드 포커스를 복원한다. 기존 콕핏 화면과 같은 테마를 사용한다.

## 작성과 미리보기

1. `data/events/campaign_events.json`의 `events` 배열에 고유한 이벤트를 추가한다. 초안은 `enabled: false`로 둔다.
2. 게임의 임무 선택 → 테스트룸 → 이벤트에서 초안을 고르고 Tab·Enter로 미리보기한다. 비활성 이벤트도 표시하며, 미리보기는 열람 기록·돈·해금·도전 횟수를 바꾸지 않는다.
3. Godot에서 `scenes/event_preview.tscn`의 루트 `event_id`를 원하는 ID로 설정하고 F6으로 실행할 수도 있다. 이 씬은 실제 저장을 읽거나 쓰지 않는 테스트 모드로 시작한다.
4. 연결할 임무와 시점을 확인한 뒤 `enabled: true`로 바꾼다. 데이터는 게임 씬을 새로 실행할 때 읽는다.

현재 `first_contact`만 활성 상태다. 튜토리얼의 그림 안내 앞에서 최초 통신을 보여준다. 이미 튜토리얼을 완료한 저장에는 강제로 표시하지 않는다. `recovery_report_example`과 `transmission_scene_example`은 비활성 작성 예시다. 짧은 알림음은 프로젝트에서 합성한 `assets/audio/event_signal.wav`다.

```json
{
  "id": "new_transmission",
  "title": "관제 통신",
  "trigger": "before_stage",
  "stage_id": "ranch",
  "enabled": false,
  "once": true,
  "skip_if_stage_cleared": false,
  "steps": [
    {"type": "dialogue", "speaker": "관제", "text": "회수 신호를 확인했습니다."},
    {"type": "image", "image": "res://assets/ui/flight/recovery.svg", "text": "회수 위치"},
    {"type": "wait", "duration": 0.5}
  ]
}
```

최상위 문서는 `{"version": 1, "events": [...]}` 형태다. 예시는 기존 문서의 배열에 넣는다. 임무 ID는 표시 번호 대신 `recovery_data.gd`의 `STAGE_CONFIGS[].id`를 사용한다.

## 이벤트 연결

| trigger | 실행 시점 |
| --- | --- |
| `before_stage` | 정규 임무 시작 요청 후, 그림 안내·도전 횟수 증가 전 |
| `after_clear` | 성공 판정과 보상 정산을 마친 결과 화면 위 |
| `after_failure` | 실패 판정을 마친 결과 화면 위 |
| `manual` | 코드가 명시적으로 호출할 때 |

자동 연결은 `stage_id`가 일치하는 임무에만 적용한다. `"*"`는 모든 임무이며 같은 시점의 여러 이벤트는 JSON 작성 순서로 재생한다. 연습·자유 구성·장비 비교에서는 자동 연결하지 않는다.

`id`는 64자 이하의 영문 식별자 형태로 정하고, 발행 후에는 유지한다. `title`은 80자 이하다. `enabled`와 `once`의 생략 기본값은 true다. `skip_if_stage_cleared`의 기본값은 false이며, true이면 해당 임무의 완료 기록이 있는 저장에서 생략한다.

수동 삽입은 메인 게임의 `event_flow.play("event_id", false, callback)`을 호출한다. 반환값 true는 재생 시작을 뜻한다. 이미 열람했거나 비활성·미등록·다른 이벤트 재생 중이면 false이며 콜백도 실행하지 않는다. 필수 후속 동작이 있으면 호출자가 false일 때 직접 이어간다.

```gdscript
if not event_flow.play("new_transmission", false, continue_mission):
    continue_mission.call()
```

정규 임무의 시작 전·결과 후 연결에는 위 API를 따로 호출할 필요가 없다. `event_scenes_enabled`를 끄면 자동 연결을 일괄 중단한다.

## 단계 형식과 키보드

| type | 필수 값 | 진행 방식 |
| --- | --- | --- |
| `dialogue` | 빈 문자열이 아닌 `text` | Enter 또는 Space |
| `image` | Texture2D인 `image` 경로 | Enter 또는 Space |
| `wait` | 없음, `duration` 기본 0.5초 | 지정 시간이 지나면 자동 |
| `scene` | 전용 Control 씬인 `scene` 경로 | 씬에서 `complete()` 호출 |

공통으로 `speaker` 48자 이하, `text` 320자 이하, `portrait`·`image`·`sound`를 지정할 수 있다. 텍스트는 서식 없는 일반 문자열이다. 긴 본문은 ↑↓ 또는 PageUp/PageDown으로 스크롤한다. 그림과 초상은 종횡비를 유지한다. 자원 경로는 존재하는 `res://`만 허용하며 `sound`는 AudioStream이어야 한다.

대사·그림의 `min_seconds`는 기본 0.2초, 허용 범위는 0~3초다. Enter·Space를 놓은 뒤 다시 눌러야 다음 단계로 진행하고 키 반복은 무시한다. 대기의 `duration`은 0~30초이며 Enter로 넘기지 않는다. 모든 단계에서 Esc는 현재 이벤트 전체를 건너뛴다. 대기·커스텀 씬도 Esc로 빠져나올 수 있다. 이벤트당 1~128단계, 문서당 최대 128이벤트를 허용한다.

## 커스텀 Godot 씬

`scenes/events/transmission_example.tscn`을 복사하고 루트 스크립트가 아래 기반 클래스를 상속하게 한다. 루트는 Control이며 플레이어의 그림 영역에 맞춰 채워진다. AnimationPlayer·그림·로컬 효과를 자유롭게 넣을 수 있다.

```gdscript
extends "res://scripts/recovery/recovery_event_content.gd"

func _ready() -> void:
    $AnimationPlayer.play("transmission")

func _on_animation_finished(_name: StringName) -> void:
    complete()
```

AnimationPlayer의 `animation_finished`를 위 함수에 연결하거나 메서드 호출 트랙으로 `complete()`를 호출한다. 이 메서드는 한 번만 완료 신호를 보낸다. 호스트는 그 신호를 받은 뒤 다음 단계로 진행한다. 씬은 게임 정지 중에도 처리되며 `preview_mode`가 미리보기 여부를 알려준다. 게임 전역 상태나 보상·저장을 직접 수정하지 말고 표현용 자식만 관리한다. 종료·건너뛰기 때 자식도 함께 정리된다.

씬 검증은 루트 스크립트의 상속 관계를 SceneState로 확인한다. 검증 때문에 임의 씬 생성자나 `_ready()`를 실행하지 않는다. 잘못된 단계·임무·중복 ID·누락 자원은 오류 목록과 시작 경고로 표시하고 해당 이벤트를 제외한다. JSON 자체를 읽을 수 없으면 이벤트 없이 기존 게임 흐름을 계속한다.

## 저장과 삽입 범위

정규 재생의 마지막 단계 완료와 Esc 건너뛰기는 모두 해당 ID를 열람 완료로 저장한다. 화면 이동이나 씬 제거로 중단된 이벤트는 완료로 기록하지 않는다. 여러 이벤트 중 하나를 건너뛰면 다음 이벤트를 이어서 보여준다. 미리보기에서는 완료 기록을 저장하지 않는다.

열람 기록은 기존 `user://mission_records.cfg`의 선택적 `[events]` 섹션이다. 기록 v6·지갑 v4와 기존 원자적 저장 경로를 유지하며, 저장 실패 시 새 플래그를 되돌린다. 기존 돈·성능·해금과 임무 정산 규칙은 그대로다. 이벤트에 보상 변경·분기 선택·퀘스트 명령은 제공하지 않는다.

## 검증 실행

`scripts/verify_event_scenes.gd`는 데이터 오류, 키 반복, 정지·복원, 연속 이벤트, 성공·실패 연결, 저장 실패, 미리보기와 커스텀 씬 수명을 검사한다. `validate_project.ps1`에도 포함되어 있다. 기존 `test_mode` 물리·플레이테스트는 자동 이벤트를 생략한다. 이벤트 전용 검사는 `event_hooks_in_tests = true`로 실제 자동 연결을 별도 확인한다.

```powershell
.\scripts\validate_project.ps1
```

[구현과 검증 결과](event_scenes_implementation_2026-10-17.md)
