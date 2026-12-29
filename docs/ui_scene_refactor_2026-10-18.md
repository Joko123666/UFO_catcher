# 재사용 UI 씬과 제작 방법

2026-10-18 적용. 공통 콕핏 패널·대화창·임무 카드를 Godot 씬으로 분리하고 기존 화면에서 인스턴스화하도록 연결했다. 배치·텍스트·키보드 동작·밸런스·저장은 유지했다. 1280×720, 1366×768, 1920×1080의 주요 화면 36개가 변경 전과 픽셀 단위로 동일하다.

## 재사용 부품

| 씬 | 역할과 적용 위치 |
| --- | --- |
| `scenes/ui/cockpit_panel.tscn` | 공통 PanelContainer. 메뉴·정비·그림 안내·테스트룸·HUD에 적용 |
| `scenes/ui/cockpit_frame.tscn` | 장식 프레임. 메뉴·각 보조 화면·HUD에 적용. `compact`로 HUD 형태 선택 |
| `scenes/ui/cockpit_screen.tscn` | 1920×1080 Control, 공통 테마와 프레임을 담은 화면 바탕 |
| `scenes/ui/dialogue_window.tscn` | 이벤트 제목·페이지·초상·대사·그림·커스텀 콘텐츠 영역 |
| `scenes/ui/help_window.tscn` | 스크롤 본문과 닫기 버튼을 갖춘 도움말 창 |
| `scenes/ui/mission_card.tscn` | 임무 선택 목록의 토글 버튼. 15개 임무 카드가 공유 |
| `scenes/ui/mission_step_card.tscn` | 제목·그림·행동·설명으로 구성된 출발 안내 카드. 진입·회수·이탈이 공유 |

`scripts/recovery/recovery_ui_scenes.gd`에 부품 참조를 모았다. 표시 구조는 씬이 맡고 기존 컨트롤러는 내용 바인딩·신호 연결·키보드 처리·재생 시간을 맡는다. 화면의 수명과 정지·포커스는 [공통 화면 관리자](structure_improvement_2026-10-18.md)가 계속 담당한다. 타이틀 전용 배경은 기존 구성을 유지했다.

## 편집기에서 수정하기

1. Godot에서 해당 `.tscn`을 열고 Control·Container·Label·TextureRect의 크기·간격·스타일을 편집한다. 패널·대화창·임무 카드의 레이아웃을 바꾸기 위해 생성 코드를 수정할 필요가 없다.
2. 공통 변경은 원본 씬에 적용한다. 특정 화면만 바꾸려면 상속 씬을 만들고 해당 컨트롤러의 부품 참조에 연결한다.
3. 임무 카드는 부모의 폰트와 버튼 테마를 상속한다. `cockpit_screen.tscn` 아래에 배치하면 게임과 같은 테마로 미리 볼 수 있다. 콕핏 프레임은 `@tool`로 편집기에서도 표시된다.
4. 플레이 중 제목·대사·기록·임무별 그림은 기존 컨트롤러가 채운다. 씬의 기본 문자열은 편집용 예시이며 이벤트 대사 작성은 [이벤트 가이드](event_scenes.md)를 따른다.

대화창에서 `%Title`, `%Counter`, `%Preview`, `%Art`, `%SceneSlot`, `%Portrait`, `%Speaker`, `%Scroll`, `%Text`, `%Hint`는 바인딩 지점이다. 도움말은 `%Scroll`, `%Text`, `%Close`, 그림 안내 카드는 `%Title`, `%Picture`, `%Action`, `%Detail`을 사용한다. 노드의 Unique Name을 유지하면 컨테이너 구조를 조정해도 컨트롤러 연결을 유지할 수 있다.

대화창은 이벤트 플레이어의 표시 틀이다. 이벤트의 커스텀 `scene` 단계는 기존처럼 `recovery_event_content.gd`를 상속하는 Control 씬으로 작성한다.

## 새 화면에서 사용하기

```gdscript
const Widgets := preload("res://scripts/recovery/recovery_ui_scenes.gd")

func build_screen() -> void:
    var screen := Widgets.SCREEN.instantiate() as Control
    add_child(screen)
    var panel := Widgets.PANEL.instantiate() as PanelContainer
    panel.position = Vector2(220, 70)
    panel.size = Vector2(1480, 940)
    screen.add_child(panel)
    var content := VBoxContainer.new()
    panel.add_child(content)
    var card := Widgets.MISSION_CARD.instantiate() as Button
    card.text = "임무 제목\n대상 · 기록"
    content.add_child(card)
```

PanelContainer 안에는 보통 하나의 VBox/HBox 등 콘텐츠 컨테이너를 둔다. 임무 카드의 `pressed`와 `focus_entered` 연결, Tab 이동, Enter 실행 등의 정책은 사용하는 컨트롤러에서 결정한다. 기존 임무 카드는 Enter가 선택만 바꾸고 임무를 시작하지 않는 동작을 유지했다.

## 테마와 인스턴스 상태

`assets/ui/themes/cockpit_theme.tres`는 기존 공통 Theme를, `cockpit_panel.tres`는 패널 스타일을, `primary_button.tres`는 주요 버튼 스타일을 담는다. 편집기에서 열어 확인하고 수정할 수 있다. 기존 수치를 그대로 옮겼으며 기본 패딩 20, 메뉴 패딩 28, 강조 카드 패딩 16 같은 변형도 유지했다.

테마와 스타일에는 `resource_local_to_scene`을 적용했다. 코드로 만드는 테마도 별도 복제하고 외부 패널 스타일까지 복제하여 한 화면의 로컬 편집이 다른 화면이나 원본 자원을 바꾸지 않게 했다. 특정 패널의 변형은 `UI.panel_style(패딩)`으로 사본을 얻어 `add_theme_stylebox_override`로 적용한다.

## 검증 결과

| 범위 | 결과 | 자료 |
| --- | --- | --- |
| 전체 Godot 회귀 | 38개 실행 통과 | `build/validation/20261018_204918` |
| 검증 도구 | 추적 15조건, 시간 초과·정상 종료 검사 통과 | 위 전체 로그 |
| UI 전용 검사 | 72/72 | `rendered_verified`, 전체 검증의 `checks` |
| 화면 비교 | 36/36 픽셀 동일 | `baseline`, `rendered_verified`, `pixel_comparison.json` |
| 동일 반응·판단 규칙의 도입 구간 | 5/5 완료, 규칙 위반 0 | `human_comparison.json` |
| EXE UI·구조·이벤트·저장·밸런스·캠페인 | 72+164+51+306+69+187 = 849/849 | `package_*` |
| EXE 씬·테마 포함과 비교 자료 제외 | 12/12 | `package_scope` |
| Godot 편집기에서 대화창 열기 | 오류·경고 없음 | `editor_verified` |
| EXE 독립 시작 | 종료 코드 0, 오류 없음 | `exe_startup` |

별도 경로가 없으면 자료는 `build/ui_scene_refactor_20261018` 아래다. UI 전용 검사는 타이틀·첫/마지막 임무·테스트룸·자유 구성·정비·도움말·출발 그림·대사·이미지·커스텀 이벤트·일시정지를 세 해상도에서 대조한다. 화면 좌표·문구·조작 속성, 임무 카드 선택, 도움말 포커스 복원, 이벤트 건너뛰기, 부품의 게임 없이 생성, 대사·테마 상태 분리와 실제 게임의 씬 적용을 확인한다.

반응·판단 비교는 규칙 v1.0·첫 학습·강화 1개·시드 1209로 1·4·7·10·12를 각 1회 실행한 자동 검사다. 직전 구조 개선의 같은 조건과 비교해 결과 JSON은 실제 처리 시간인 `wall_seconds`를 제외한 모든 필드가 같고, 그림 안내·게임 입력 추적 10개도 동일하다. 실제 사람의 이해도·성공률 측정과 구분한다.

메인 게임·화면 관리자·이벤트 흐름·진행 추적기·저장 형식·캠페인·성장·가격·광선·필드·충돌·회수·진입/이탈 물리 모듈은 수정하지 않았다. 저장은 기록 v6·지갑 v4 그대로다. 배포 검사는 소스 없는 별도 폴더에서 내장 자원을 읽었고, 비교용 JSON은 외부 입력으로 전달했다. 두 비교용 JSON은 배포에서 제외됐다.

최종 검사에 스크립트·자원 누수 오류는 없다. 저장 실패 재현의 경고와 손상 저장 검사에서 지정한 파싱 오류는 예상 결과다. 초기 숫자 직렬화 비교 실패, 타이틀 배경 참조와 외부 스타일 공유 문제의 진단 자료는 별도 폴더에 보존했다.

## 재현과 보존 자료

```powershell
.\scripts\validate_project.ps1
.\scripts\validate_project.ps1 -CaptureScreenshots
.\scripts\export_windows.ps1
```

`verify_ui_scene_components.gd`를 기본 검증에 포함했고 `-CaptureScreenshots`에서도 세 해상도 화면을 저장한다. `scripts/test_data/ui_scene_contract_v1.json`은 씬 분리 전의 배치·문구·조작 속성 기준이다. 의도적인 디자인 변경 시 근거를 확인하고 새 기준으로 갱신한다.

변경 전 원본과 EXE는 `before`, 변경 차이는 `diffs`, 최종 소스는 `final_source`, 해시는 `final_source_manifest.json`, 보존 여부와 비교 결과는 `summary.json`에 보관한다.

Windows 실행 파일은 `build/windows/UFO_Catcher.exe`, 113,155,408 bytes다. 기존 UFO 아이콘을 유지했다.

SHA-256: `66a354b1185f523fe2f5855f5cf7af7df9713dcac56056e31f7c3742e09716bf`
