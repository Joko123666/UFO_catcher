# UFO Catcher 프로젝트 구조 갱신

2026-10-18 UI 제작 구조: `scenes/ui`의 네이티브 씬 7개가 콕핏 패널·프레임·화면·대화창·도움말·임무 카드를 정의하고 `recovery_ui_scenes`가 참조를 제공한다. `assets/ui/themes`의 Theme·StyleBox는 로컬 복제로 화면 간 편집을 격리한다. 컨트롤러는 기존 내용·신호·키보드 정책을 유지한다. 전체38개·UI72개·패키지849개 검사와 화면36개 픽셀 대조 통과. [제작 방법과 검증](ui_scene_refactor_2026-10-18.md).

2026-10-18 구조 개선: `recovery_screen_flow`가 화면 수명·정지 토큰·모달 입력·포커스를 소유한다. 메인의 모드와 화면 속성은 관리자를 조회하고, 이벤트는 게임 루트의 내부 상태에 직접 접근하지 않는다. `recovery_campaign`의 스테이지별 `growth`에서 해금·상한·추천을 파생한다. 전체37개·전용164개·패키지777개 검사 통과. [현재 구조와 작성 방법](structure_improvement_2026-10-18.md).

2026-10-17 이벤트씬: `recovery_event_catalog`는 작성 데이터 검증, `recovery_event_flow`는 연결·정지·복원·기록, `recovery_event_player`는 표시·입력을 담당한다. 전용 `recovery_event_content`를 상속한 Control 씬도 단계에 삽입한다. 메인 게임·진행 추적기·테스트 메뉴에 연결을 추가했다. [작성 가이드](event_scenes.md) · [구현과 검사](event_scenes_implementation_2026-10-17.md).

2026-10-14 리뷰 개선: 이전 객체의 충돌 슬롯 재사용과 회수 후 전환 여유의 해제 참조를 수정했다. 설치 안내가 안정 회수 패널을 피하도록 배치하고 필드 배치 상태를 분리했다. 기본 수치·키보드 정책은 유지했으며 생성 자료를 자원 스캔에서 제외했다. 전체44항목·전용/패키지23검사 통과, 조건당1회 축소 자동 시험24/24 완료·규칙 위반0. 5 긴 판단의1프레임/최대 연료0.77/보상3달러 차이는 기록했다. Windows EXE를 갱신했다. [변경·구조·최종 회귀 결과](review_fixes_2026-10-14.md).

아래 세부 분리 이력의 기준일: 2026-10-09

최신 동작 변경과 검증은 [개선 적용 내역](improvement_implementation.md)을 참조한다. 아래 세부 분리 기록과 줄 수는 기존 구조 개선 시점의 이력이다.

이 문서는 현재 Godot 프로젝트의 실제 파일 구조와 책임 분리 상태를 기준으로 정리한 구조 문서다. 현재 프로젝트는 `recovery_prototype.tscn`을 메인 씬으로 사용하는 회수 단계 중심 프로토타입이며, 타이틀, 스테이지 선택, 플레이, 결과 화면까지 한 흐름으로 연결되어 있다.

## 현재 실행 구조

- `project.godot`에서 `config/features=PackedStringArray("4.8", "Forward Plus")`를 사용한다.
- 실행·검증·내보내기 스크립트는 `scripts/godot_environment.ps1`에서 프로젝트의 버전을 읽고 [Godot 4.8 stable](godot_4_8_2026-12-16.md)을 확인한다.
- 메인 씬: `res://scenes/recovery_prototype.tscn`
- 씬 루트: `RecoveryPrototype` `Node2D`
- 메인 스크립트: `res://scripts/recovery_prototype.gd`
- 화면 기준: `1920x1080`
- 플레이 영역: 좌측 `1440x1080`
- 정보/HUD 영역: 우측 `480x1080`

## 현재 파일 구조

```text
ufo-catcher/
  project.godot
  export_presets.cfg
  icon.svg
  icon.svg.import

  assets/
    backgrounds/
      recovery_island_infographic.png
    sprites/
      beam_emitter.png
      beam_emitter_bay_compact.png
      beam_nozzle_compact.png
      heavy_safe.png
      light_sample.png
      recovery_box.png
      retrieval_claw.png
      rock.png
      spike.png
      standard_dummy.png
      tractor_beam.png
      ufo.png
      ufo_integrated.png
      wind_fan.png
    ui/
      alien_pilot_portrait.png

  scenes/
    recovery_prototype.tscn

  scripts/
    recovery_prototype.gd
    capture_screenshot.gd
    recovery_prototype.gd.uid
    run_project.ps1
    validate_project.ps1
    verify_recovery_flow.gd
    export_windows.ps1
    recovery/
      recovery_assets.gd
      recovery_beam_controller.gd
      recovery_beam_executor.gd
      recovery_beam_loadout.gd
      recovery_capture_controller.gd
      recovery_collision_controller.gd
      recovery_data.gd
      recovery_hud.gd
      recovery_input_router.gd
      recovery_menu.gd
      recovery_mission_state.gd
      recovery_progress_tracker.gd
      recovery_resource_state.gd
      recovery_rules.gd
      recovery_stage_flow.gd
      recovery_target_controller.gd
      recovery_target_state.gd
      recovery_tutorial_flow.gd
      recovery_view_state.gd
      recovery_visuals.gd
      recovery_world_overlay.gd
      recovery_world_builder.gd

  docs/
    current_design.md
    game_overall_structure.md
    gameplay_balance_direction.md
    improvement_direction.md
    stage_plan_12.md
    stage_progression_wireframe.md
    structure_review.md
    wireframes/
      recovery_layout_wireframe.png
      stage_progression_wireframe.svg

  build/
    windows/
      UFO_Catcher.exe
    verification/
      recovery_screenshot.png
      recovery_device_screenshot.png
      recovery_beam_screenshot.png

  tmp/
```

Godot import 산출물인 `.import` 파일과 `.uid` 파일은 위 구조에서 핵심 파일만 남기고 대부분 생략했다.

## 스크립트 책임

| 파일 | 현재 책임 |
| --- | --- |
| `scripts/recovery_prototype.gd` | 메인 게임 루프, 컴포넌트 조정, HUD 상태 전달과 메뉴 요청 처리 |
| `scripts/recovery/recovery_data.gd` | 광선 수치, 대상 데이터, 스테이지 구성, 텍스처 경로, UI 모드 상수 |
| `scripts/recovery/recovery_assets.gd` | `RecoveryData`에 정의된 리소스 경로를 `Texture2D`로 로드 |
| `scripts/recovery/recovery_beam_controller.gd` | 광선 목표 탐색, 속도 제한 힘·토크, 광선·충돌 효과 노드 생성과 렌더링 |
| `scripts/recovery/recovery_beam_executor.gd` | 발사 가능 판정, 연료 사용 요청, 충돌 대상 선택, 광선 효과 적용과 시각 피드백 호출 조정 |
| `scripts/recovery/recovery_beam_loadout.gd` | 스테이지별 광선 해금, 현재 광선·출력·각도 상태와 순환·직접 선택·제한 규칙 관리 |
| `scripts/recovery/recovery_capture_controller.gd` | 회수 구역 계산, 중심 흡입, 단일 회수·안정화 진행 상태와 회수 완료 요청 |
| `scripts/recovery/recovery_collision_controller.gd` | 대상·UFO·장애물 충돌 판정, 대상 손상, 반동 분리, 단일 충돌 피드백 상태와 파티클 생성·갱신·렌더링 |
| `scripts/recovery/recovery_hud.gd` | 우측 HUD 생성, 미터와 메시지 포맷, 대상 아이콘, 바람 정보, 광선 슬롯 표시 |
| `scripts/recovery/recovery_input_router.gd` | 전역·회수 단계 입력 액션을 리셋·대상·광선·출력 선택 요청과 연속 조작 값으로 변환 |
| `scripts/recovery/recovery_menu.gd` | 타이틀·스테이지 선택·일시정지·결과 패널 생성, 키보드 포커스, 버튼 요청 신호 |
| `scripts/recovery/recovery_mission_state.gd` | 회수 완료 수, 임무 종료 여부, 성공·실패 결과와 메시지의 최초 확정 관리 |
| `scripts/recovery/recovery_progress_tracker.gd` | 최근 플레이·도전 횟수·최고 점수·평가·퍼펙트 기록과 임무 결과 계산·반영 |
| `scripts/recovery/recovery_resource_state.gd` | 스테이지 연료와 UFO 선체 내구도 초기화·소모·손상, 최근 손상 메시지 관리 |
| `scripts/recovery/recovery_rules.gd` | 항로 위험도, 관측 변화, 실패 우선순위, 화물 상태, 점수·평가·퍼펙트 판정 |
| `scripts/recovery/recovery_stage_flow.gd` | 진입·회수·이탈 단계의 단일 상태, UFO 이동, 항로 위험, 관측·화물 상태와 단계 변경·종료 요청 |
| `scripts/recovery/recovery_target_controller.gd` | 단일 선택 대상 상태와 조회·순회, 상태 스냅샷, 중력 제한·자세 복원·바람·둔화 효과와 동결 처리 |
| `scripts/recovery/recovery_target_state.gd` | 대상 본체·종류·내구도·회수 여부와 손상·충돌·둔화 타이머를 하나의 상태 객체로 관리 |
| `scripts/recovery/recovery_tutorial_flow.gd` | 튜토리얼 진입·이탈 대기, 조작 학습 단계 전환과 현재 안내 문구 생성 |
| `scripts/recovery/recovery_view_state.gd` | HUD·메뉴·결과 화면이 공유하는 명시적 타입의 표시 상태 스냅샷 |
| `scripts/recovery/recovery_visuals.gd` | 정적 충돌 박스 생성, 스프라이트 배치, 스타일박스 생성, 광선 보조 점 계산, 바람 방향 표시 |
| `scripts/recovery/recovery_world_overlay.gd` | 회수 상자·흡입 범위·단계 항로·대상 내구도·둔화 상태를 월드 좌표에 렌더링 |
| `scripts/recovery/recovery_world_builder.gd` | 배경·경계·UFO·대상·장애물·바람 노드 생성과 스테이지 동적 노드 정리 |
| `scripts/capture_screenshot.gd` | 검증용 스크린샷 캡처 |
| `scripts/verify_recovery_flow.gd` | 회수 플로우 자동 검증 |
| `scripts/validate_project.ps1` | Godot import, headless 실행, 스크린샷, 플로우 검증을 묶은 검증 스크립트 |
| `scripts/run_project.ps1` | 로컬 실행 편의 스크립트 |
| `scripts/export_windows.ps1` | Windows 빌드 export 편의 스크립트 |

## 구현된 플레이 흐름

```mermaid
flowchart LR
    Title["타이틀"] --> StageSelect["스테이지 선택"]
    StageSelect --> Playing["회수 플레이"]
    Playing --> Result["결과 화면"]
    Result --> StageSelect
    Result --> Retry["재시작"]
    Retry --> Playing
```

현재 구현은 `진입 → 회수 → 이탈`의 3단계 상태 전이를 실제 플레이로 제공한다. 메인 노드는 전용 상태·흐름 컴포넌트를 조정하고 항로 및 결과 계산은 `RecoveryRules`에 위임한다.

## 회수 프로토타입 상태

- 타이틀, 스테이지 선택, 플레이, 결과 UI 모드가 구현되어 있다.
- 스테이지는 튜토리얼, 작은 섬, 목장, 해변 리조트 4개가 `STAGE_CONFIGS`에 정의되어 있다.
- 회수 대상은 경량 샘플, 표준 더미, 중량 금고 3종이다.
- 광선은 상승, 위로, 반시계, 시계, 좌로, 우로, 둔화 7종이다.
- 각 스테이지는 사용 가능한 광선, 회수 대상, 생성 위치, 바위, 가시, 바람, 연료를 데이터로 정의한다.
- 회수 대상 내구도, UFO 선체 내구도, 연료, 회수 진행도, 바람 정보, 광선 선택 상태가 우측 HUD에 표시된다.
- 회수 성공 시 점수, 평가 단계, 퍼펙트 여부가 결과 화면에 표시된다.

## 현재 구조 평가

좋아진 점:

- 스테이지/광선/대상/리소스 경로가 `RecoveryData`로 분리되어 밸런스 조정 위치가 명확해졌다.
- 텍스처 로딩이 `RecoveryAssets`로 분리되어 리소스 참조가 한 곳에 모였다.
- 반복되는 시각 유틸리티가 `RecoveryVisuals`로 이동해 메인 스크립트의 일부 중복이 줄었다.
- 상태와 무관한 게임 규칙이 `RecoveryRules`로 이동해 씬을 생성하지 않고도 점수와 실패 조건을 검증할 수 있다.
- 우측 정보 패널 생성과 표시 포맷이 `RecoveryHud`로 이동했으며, 메인 노드는 원시 상태 스냅샷만 전달한다.
- 메뉴 패널 생성과 선택 상태가 `RecoveryMenu`로 이동했으며, 버튼은 상태를 직접 변경하지 않고 요청 신호를 보낸다.
- 월드 노드 생성이 `RecoveryWorldBuilder`로 이동했으며, 메인 노드는 생성 결과의 대상과 바람 참조를 런타임 상태에 적용한다.
- 광선 목표 탐색, 힘·토크 계산, 광선 및 충돌 시각 노드가 `RecoveryBeamController`로 이동했으며, 메인 노드는 입력·연료·현재 대상만 조정한다.
- 대상별 런타임 데이터가 `RecoveryTargetState`로 통합되어 병렬 배열의 인덱스 동기화 위험이 제거되었다.
- `RecoveryWorldBuilder`가 대상 본체를 생성하면서 상태 객체까지 조립하고, 광선·HUD·규칙 계층에는 상태 또는 읽기 전용 스냅샷을 전달한다.
- 대상 손상, UFO 선체 충돌, 장애물 충돌과 손상 시각 피드백이 `RecoveryCollisionController`로 이동했다.
- 충돌 컨트롤러는 대상 상태를 직접 갱신하고, 선택 대상 표시와 UFO 내구도 변경은 신호로 메인 흐름에 알린다.
- 회수 구역, 흡입력, 안정화 진행도와 완료 판정이 `RecoveryCaptureController`로 이동했다.
- 회수 컨트롤러는 대상 완료를 신호로 요청하며, 실제 적재·대상 전환·단계 전이는 메인 흐름이 결정한다.
- 진입·회수·이탈 상태와 UFO 진입/이탈 이동, 관측 위험, 화물 손상, 단계 전환·종료 요청이 `RecoveryStageFlow`로 이동했다.
- 단계 이동·연료·관측 수치는 `RecoveryData`를 단일 원본으로 사용하고, 메인 노드는 흐름 신호를 씬 상태에 반영한다.
- 대상 선택, 사용 가능 여부와 상태 스냅샷, 중력·자세 복원·바람·둔화 물리가 `RecoveryTargetController`로 이동했다.
- 대상 컨트롤러가 선택 인덱스를 단독 소유하고 현재 본체·내구도는 공유 대상 상태에서 직접 조회한다.
- HUD·메뉴·결과 화면의 문자열 키 상태가 `RecoveryViewState`의 명시적 필드로 교체되어 키 오타와 누락을 파싱 단계에서 검출할 수 있다.
- 메인 노드는 하나의 뷰 스냅샷을 갱신하고 화면 계층은 읽기만 하므로 표시 데이터의 전달 경계가 일관되다.
- 회수 상자와 흡입 범위, 진입·이탈 항로, 대상 내구도·둔화 표시가 `RecoveryWorldOverlay`로 이동했다.
- 월드 오버레이는 `RecoveryViewState`와 공유 대상 상태를 읽으며, 메인 노드에는 직접 그리기 코드가 남지 않는다.
- 최근 플레이, 스테이지 도전 횟수, 최고 점수·평가·퍼펙트 기록이 `RecoveryProgressTracker`의 단일 상태로 이동했다.
- 결과 계산과 최고 기록 갱신이 함께 캡슐화되어 낮은 재도전 점수가 기존 기록을 덮어쓰지 않는다.
- 리셋, 대상 전환, 광선 순환·직접 선택·출력 변경과 연속 조작 조회가 `RecoveryInputRouter`로 이동했다.
- 메인 물리 루프는 입력 액션 이름을 알지 않고 라우터 요청을 실제 게임 상태 변경으로 연결한다.
- 스테이지별 광선 해금과 현재 광선·출력·각도 상태가 `RecoveryBeamLoadout`으로 이동했다.
- 입력 라우터는 장비 변경을 요청하고, 장비 컴포넌트가 잠금 판정·순환 순서·출력 및 각도 제한을 일관되게 적용한다.
- 발사 가능 여부와 연료 사용 요청, 광선 충돌 대상 선택, 물리 효과 및 시각 피드백 호출이 `RecoveryBeamExecutor`로 이동했다.
- 실행기는 로드아웃·대상·광선 컨트롤러 사이의 발사 흐름을 조정하고, 메인 노드는 현재 입력과 연료만 전달한다.
- 튜토리얼 대기 여부, 5단계 조작 학습 진행과 단계별 안내 문구 생성이 `RecoveryTutorialFlow`로 이동했다.
- 일반 스테이지는 튜토리얼 상태를 즉시 우회하며, 메인 노드는 현재 입력·광선 상태를 흐름 컴포넌트에 전달한다.
- 스테이지 연료와 UFO 선체 내구도, 최근 손상 메시지가 `RecoveryResourceState`의 단일 상태로 이동했다.
- 광선 실행기·단계 흐름·충돌 컨트롤러는 연료와 선체 변경을 자원 상태에 직접 요청하며, 메인 노드는 호환 접근만 제공한다.
- 회수 완료 수와 임무 종료·성공 여부, 결과 메시지가 `RecoveryMissionState`의 단일 상태로 이동했다.
- 마지막 대상 회수 여부와 결과 최초 확정 규칙이 상태 객체에 캡슐화되어 중복 종료 요청이 기존 결과를 덮어쓰지 않는다.
- 단계·경과 시간·진입 관측치·이탈 위험·화물 보존율의 실제 저장소가 `RecoveryStageFlow` 하나로 통합되었다.
- 메인 호환 프로퍼티가 흐름 상태를 직접 참조하므로 수동 양방향 동기화와 상태 불일치 가능성이 제거되었다.
- 회수 진행도와 안정화 진행도의 실제 저장소가 `RecoveryCaptureController` 하나로 통합되었다.
- 매 프레임 수행하던 진행도 복사가 제거되었고, 항상 비활성으로 남아 있던 `recovery_active` 분기도 함께 정리되었다.
- 선택 대상 인덱스의 실제 저장소가 `RecoveryTargetController` 하나로 통합되었다.
- 메인의 현재 본체·내구도 접근은 선택된 `RecoveryTargetState`를 직접 읽으므로 손상·환경 갱신 후 별도 동기화가 필요 없다.
- 충돌 파편·충격파·화면 플래시 상태가 `RecoveryCollisionController` 하나로 통합되었다.
- 메인의 호환 프로퍼티가 충돌 피드백 상태를 직접 참조하므로 월드 생성·손상·감쇠 이후 수동 복사가 제거되었다.
- 정의 외 참조가 없던 단순 위임 래퍼 23개를 제거해 메인 스크립트가 1,184줄에서 1,083줄로 줄었다.
- 플레이 조정 함수와 검증·스크린샷 도구가 실제 사용하는 호환 함수는 유지해 기존 실행 계약을 보존했다.
- 1200x640 문서 기준에서 1920x1080 실제 화면 기준으로 구현이 확장되었다.

남은 문제:

- 검증·스크린샷 도구가 분리 이전 메인 위임 래퍼 일부를 호출하고 있어 컴포넌트 경계를 직접 검증하지 못한다.
- 문서 일부가 이전 인코딩 문제로 깨져 있어, 이후 문서 갱신 시 UTF-8 기준으로 다시 저장해야 한다.

## 권장 분리 순서

1. 검증·캡처 도구의 컴포넌트 직접 호출 전환
   - 전용 컴포넌트 API로 호출부를 옮긴 뒤 테스트 전용 메인 위임 래퍼를 추가로 제거한다.

완료된 분리:

- `RecoveryRules`: 항로 수치, 실패 조건, 화물 상태, 결과 점수와 퍼펙트 판정이 분리되었다.
- 메인 스크립트의 기존 래퍼 함수는 UI와 테스트 호환성을 유지하면서 `RecoveryRules`에 계산을 위임한다.
- `RecoveryHud`: HUD 노드 생성, 스타일 캐시, 텍스트 포맷과 정적 표시 갱신이 분리되었다.
- 메인 스크립트는 `RecoveryHud.update_view()`에 게임 상태 스냅샷을 전달한다.
- `RecoveryMenu`: 네 종류의 메뉴 패널, 포커스 이동, 기록 표시와 결과 포맷이 분리되었다.
- 메뉴 버튼은 시작·모드·일시정지 요청 신호를 보내고 메인 스크립트가 실제 상태를 변경한다.
- `RecoveryWorldBuilder`: 기본 월드와 스테이지별 동적 노드 생성, 이전 스테이지 정리가 분리되었다.
- 빌더는 대상·종류·최대 내구도·바람 영역을 생성 결과로 반환하며 메인 스크립트는 상태 배열을 초기화한다.
- `RecoveryBeamController`: 목표 탐색, 질량 보정 힘, 속도 제한 힘·토크, 광선과 충돌 시각 효과가 분리되었다.
- 메인 스크립트의 광선 래퍼는 캡처 스크립트와 회귀 테스트 호환성을 유지하면서 컨트롤러에 처리를 위임한다.
- `RecoveryTargetState`: 본체, 종류, 현재·최대 내구도, 회수 상태, 손상·선체 충돌·둔화 타이머가 단일 객체로 통합되었다.
- 기존 병렬 배열은 제거했고, HUD와 순수 규칙 함수에 필요한 값만 명시적인 스냅샷 함수로 생성한다.
- `RecoveryCollisionController`: 대상 손상과 UFO·장애물 충돌, 반동, 손상 파티클 수명과 렌더링이 분리되었다.
- 메인 스크립트는 충돌 컨트롤러의 신호를 받아 HUD용 메시지와 UFO 내구도만 반영하며 기존 테스트용 래퍼는 유지한다.
- `RecoveryCaptureController`: 회수 구역·흡입·안정화·완료 판정이 분리되었다.
- 컨트롤러의 완료 신호를 메인 스크립트가 받아 대상 상태 변경과 다음 대상 또는 이탈 단계 전환을 수행한다.
- `RecoveryStageFlow`: 단계별 시간, 진입 관측, 이탈 화물 보존율, UFO 이동과 단계 변경·종료 요청이 분리되었다.
- 연료·UFO 손상·메시지·단계 변경·종료는 신호로 전달되며 메인 스크립트가 최종 씬 상태를 반영한다.
- `RecoveryTargetController`: 대상 선택과 순회, 데이터 조회·스냅샷, 중력 제한·자세 복원·바람·둔화 효과와 동결 처리가 분리되었다.
- 선택 변경은 신호로 메인 스크립트에 반영하며, 기존 호출 함수는 테스트와 다른 컴포넌트의 호환성을 위해 위임 래퍼로 유지한다.
- `RecoveryViewState`: HUD·메뉴·결과 화면에 전달하던 문자열 키 기반 `Dictionary`가 명시적 필드의 스냅샷 객체로 교체되었다.
- 세 화면 계층은 동일한 타입을 입력으로 받고, 메인 스크립트는 재사용 가능한 단일 인스턴스에 현재 상태를 동기화한다.
- `RecoveryWorldOverlay`: 회수 장치, 단계 항로, 대상 내구도와 둔화 효과의 월드 좌표 렌더링이 분리되었다.
- 오버레이는 타입화된 뷰 상태와 대상 상태를 입력받아 자체적으로 다시 그리며, 메인 노드의 `_draw()` 구현은 제거되었다.
- `RecoveryProgressTracker`: 최근 스테이지, 도전 횟수, 최고 점수·평가·퍼펙트 기록과 현재 결과 계산이 분리되었다.
- 메인 스크립트의 기존 결과·기록 프로퍼티는 호환 접근을 제공하지만 실제 데이터는 진행 추적기가 단독으로 소유한다.
- `RecoveryInputRouter`: 입력 액션 폴링과 액션 이름 해석이 리셋·대상·광선 선택 요청 신호 및 연속 조작 조회로 분리되었다.
- 메뉴 키 이벤트는 `RecoveryMenu`가 계속 담당하고, 게임 플레이 입력만 전용 라우터가 처리한다.
- `RecoveryBeamLoadout`: 스테이지별 해금 목록, 현재 광선·출력·각도와 선택·순환·제한 규칙이 분리되었다.
- 메인 스크립트의 기존 광선 상태 프로퍼티와 조회 함수는 호환 접근을 제공하지만 실제 장비 상태는 로드아웃이 단독으로 소유한다.
- `RecoveryBeamExecutor`: 발사 상태 확인, 연료 소모 요청, 충돌 대상 선택, 물리 효과와 시각 피드백 호출이 하나의 실행 경계로 분리되었다.
- 기존 광선 탐색·효과·표시 함수는 캡처 도구와 회귀 테스트 호환을 위해 유지하지만 실제 플레이의 발사 흐름은 실행기에 위임한다.
- `RecoveryTutorialFlow`: 튜토리얼 단계·대기 상태와 진입·회수·이탈 안내 문구 생성이 분리되었다.
- 메인의 기존 튜토리얼 상태 프로퍼티와 함수는 호환 접근을 유지하면서 실제 진행 판정과 안내 조회를 흐름 컴포넌트에 위임한다.
- `RecoveryResourceState`: 스테이지 연료, UFO 선체 내구도와 최근 손상 메시지의 초기화·변경 규칙이 분리되었다.
- 메인의 기존 자원 프로퍼티와 변경 함수는 호환 접근을 유지하며, 실제 플레이 신호는 자원 상태 객체에 직접 연결된다.
- `RecoveryMissionState`: 회수 완료 수, 현재 메시지와 임무 성공·실패 결과의 단일 상태 및 최초 확정 규칙이 분리되었다.
- 메인의 기존 임무 상태 프로퍼티는 호환 접근을 유지하고, 대상 제거·단계 전환·결과 화면 표시 같은 씬 조정만 메인에 남는다.
- `RecoveryStageFlow` 상태 단일화: 단계, 시간, 관측과 이탈 상태의 메인 중복 필드 및 두 방향 동기화 함수가 제거되었다.
- 기존 단계 프로퍼티는 흐름 상태를 직접 읽고 써 외부 테스트 호환성을 유지하며, 단계 갱신은 전용 흐름에서만 실행된다.
- `RecoveryCaptureController` 상태 단일화: 회수·안정화 진행도의 메인 중복 필드와 매 프레임 양방향 복사가 제거되었다.
- 기존 회수 진행 프로퍼티는 컨트롤러 상태를 직접 읽고 쓰며, 사용되지 않던 회수 활성 플래그와 관련 분기가 제거되었다.
- `RecoveryTargetController` 선택 상태 단일화: 메인의 선택 인덱스·본체·내구도 복사본과 손상·환경 갱신 동기화가 제거되었다.
- 기존 선택 대상 프로퍼티는 컨트롤러와 공유 대상 상태를 직접 읽고, 선택 해제·다음 대상 전환도 컨트롤러 API에서 일관되게 처리한다.
- `RecoveryCollisionController` 피드백 상태 단일화: 메인의 파편·충격파 배열 초기 연결과 화면 플래시 수동 복사가 제거되었다.
- 기존 충돌 피드백 프로퍼티는 컨트롤러 상태를 직접 읽고 쓰며, 초기화·손상·감쇠·UFO 충돌 경로가 동일한 상태를 사용한다.
- 미사용 호환 래퍼 정리: 전체 GDScript·씬 참조를 기준으로 정의 외 사용이 없는 단순 전달 함수 23개를 제거했다.
- 엔진 콜백, 신호 수신기, 플레이 조정 함수와 외부 검증 도구가 호출하는 호환 함수는 유지했다.

## 문서/와이어프레임 기준

- 현재 레이아웃 기준 와이어프레임: `docs/wireframes/recovery_layout_wireframe.png`
- 전체 진행도 와이어프레임: `docs/wireframes/stage_progression_wireframe.svg`
- 현재 화면 문서에서 더 이상 `1200x640`, `820x640`, `380x640` 기준을 사용하지 않는다.
- 새 기준은 `1920x1080`, `1440x1080`, `480x1080`이다.

## 다음 작업 후보

1. 깨진 기획 문서들을 UTF-8 한국어로 순차 복구한다.
2. 테스트·캡처 호출부를 전용 컴포넌트 API로 옮기고 남은 테스트 전용 메인 래퍼를 정리한다.
3. 각 분리 단계마다 `validate_project.ps1`로 렌더링과 전체 흐름을 검증한다.
