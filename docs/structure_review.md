# UFO Catcher 프로젝트 구조 갱신

최종 갱신일: 2026-09-04

이 문서는 현재 Godot 프로젝트의 실제 파일 구조와 책임 분리 상태를 기준으로 정리한 구조 문서다. 현재 프로젝트는 `recovery_prototype.tscn`을 메인 씬으로 사용하는 회수 단계 중심 프로토타입이며, 타이틀, 스테이지 선택, 플레이, 결과 화면까지 한 흐름으로 연결되어 있다.

## 현재 실행 구조

- Godot 프로젝트 기능 기준: `project.godot`의 `config/features=PackedStringArray("4.7", "Forward Plus")`
- 현재 자동 검증 실행 버전: Godot `4.6.3`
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
      recovery_collision_controller.gd
      recovery_data.gd
      recovery_hud.gd
      recovery_menu.gd
      recovery_rules.gd
      recovery_target_state.gd
      recovery_visuals.gd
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
| `scripts/recovery_prototype.gd` | 메인 게임 루프, 스테이지·회수 흐름 조정, 광선 입력·연료 조정, HUD 상태 전달, 메뉴 요청 처리, 컴포넌트 결과 적용 |
| `scripts/recovery/recovery_data.gd` | 광선 수치, 대상 데이터, 스테이지 구성, 텍스처 경로, UI 모드 상수 |
| `scripts/recovery/recovery_assets.gd` | `RecoveryData`에 정의된 리소스 경로를 `Texture2D`로 로드 |
| `scripts/recovery/recovery_beam_controller.gd` | 광선 목표 탐색, 속도 제한 힘·토크, 광선·충돌 효과 노드 생성과 렌더링 |
| `scripts/recovery/recovery_collision_controller.gd` | 대상·UFO·장애물 충돌 판정, 대상 손상, 반동 분리, 손상 파티클 생성·갱신·렌더링 |
| `scripts/recovery/recovery_hud.gd` | 우측 HUD 생성, 미터와 메시지 포맷, 대상 아이콘, 바람 정보, 광선 슬롯 표시 |
| `scripts/recovery/recovery_menu.gd` | 타이틀·스테이지 선택·일시정지·결과 패널 생성, 키보드 포커스, 버튼 요청 신호 |
| `scripts/recovery/recovery_rules.gd` | 항로 위험도, 관측 변화, 실패 우선순위, 화물 상태, 점수·평가·퍼펙트 판정 |
| `scripts/recovery/recovery_target_state.gd` | 대상 본체·종류·내구도·회수 여부와 손상·충돌·둔화 타이머를 하나의 상태 객체로 관리 |
| `scripts/recovery/recovery_visuals.gd` | 정적 충돌 박스 생성, 스프라이트 배치, 스타일박스 생성, 광선 보조 점 계산, 바람 방향 표시 |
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

현재 구현은 `진입 → 회수 → 이탈`의 3단계 상태 전이를 실제 플레이로 제공한다. 메인 노드는 상태를 보유하지만 항로 및 결과 계산은 `RecoveryRules`에 위임한다.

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
- 1200x640 문서 기준에서 1920x1080 실제 화면 기준으로 구현이 확장되었다.

남은 문제:

- `recovery_prototype.gd`가 아직 게임 루프와 회수 구역 흡입·안정화·완료 판정을 함께 가지고 있다.
- 진입·회수·이탈 단계 전이와 성공·실패 종료가 메인 물리 루프에 남아 있다.
- 문서 일부가 이전 인코딩 문제로 깨져 있어, 이후 문서 갱신 시 UTF-8 기준으로 다시 저장해야 한다.

## 권장 분리 순서

1. `RecoveryCaptureController`
   - 회수 구역 진입, 중심 흡입, 속도·회전 안정화와 회수 완료 판정을 담당한다.
   - 완료 시 대상 상태를 직접 제거하지 않고 메인 흐름에 완료 요청을 전달한다.

2. `RecoveryStageFlow`
   - 진입·회수·이탈 단계 전이와 성공·실패 종료 처리를 메인 입력 루프에서 분리한다.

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

## 문서/와이어프레임 기준

- 현재 레이아웃 기준 와이어프레임: `docs/wireframes/recovery_layout_wireframe.png`
- 전체 진행도 와이어프레임: `docs/wireframes/stage_progression_wireframe.svg`
- 현재 화면 문서에서 더 이상 `1200x640`, `820x640`, `380x640` 기준을 사용하지 않는다.
- 새 기준은 `1920x1080`, `1440x1080`, `480x1080`이다.

## 다음 작업 후보

1. 깨진 기획 문서들을 UTF-8 한국어로 순차 복구한다.
2. 회수 흡입·안정화·완료 판정을 `RecoveryCaptureController`로 분리한다.
3. 진입·회수·이탈 단계 전이를 `RecoveryStageFlow`로 분리한다.
4. 메뉴와 HUD의 상태 스냅샷 키를 명시적인 데이터 객체로 바꾸는 작업을 검토한다.
5. 각 분리 단계마다 `validate_project.ps1`로 렌더링과 전체 흐름을 검증한다.
