# 회수 필드 15종과 궤도 훈련장

[게임 화면 모음](../build/validation/field_world_20261226_b83d/render_field_regions_9fd03/regions.png)에서 왼쪽 위부터 순서대로 1~15스테이지와 훈련장을 볼 수 있다.

테스트룸 → 자유 구성에서 임무 배치를 고르면 본편의 배경과 장치를 불러온다. 지형을 끄면 발판과 장치가 사라지고 바람을 끄면 풍동이 사라진다. 소품과 목표물은 각각 켜고 끌 수 있다. 자유 구성의 기본 배경은 기존 섬이다. 전용 훈련장에서는 새 기믹 없이 키 입력 순서를 익힌다.

## 스테이지별 구성과 최종 측정

시간 단위는 초이며 진입·회수·이탈을 포함한다. 시드 1209, 60Hz, 자동 입력 모델 v3, 권장 운반 강화(transport)로 각 조건을 한 번씩 실행했다. 이는 사람 대상의 성공률 측정으로 사용할 수 없다.

| 임무 | 장소 | 지형과 작동 조건 | 첫 학습 | 긴 판단 |
|---|---|---|---:|---:|
| 1 | 솔빛 계곡 | 넓은 완충대에서 낙하 충격 없는 회수 연습 | 54.98 | 71.23 |
| 2 | 설산 목장 | 회전대 아래 고마찰 받침으로 재착지 후 미끄럼 완화 | 37.28 | 46.72 |
| 3 | 산호만 리조트 | 중앙 양쪽의 벨트가 떨어진 화물을 안쪽으로 이송 | 39.75 | 47.45 |
| 4 | 야간 부두 | 기존 운반대와 난간에 우측 탄성 발판 추가 | 62.05 | 73.63 |
| 5 | 자동 분류 창고 | 첫 회수 후 오른쪽 발판을 왼쪽으로 약 9px 이송 | 61.92 | 68.62 |
| 6 | 풍차 농장 | 고마찰 발판과 5초 주기로 세기가 변하는 바람 | 64.67 | 72.23 |
| 7 | 고층 공사장 | 경사대 아래에서 떨어진 물체를 튕기는 탄성대 | 62.68 | 76.53 |
| 8 | 제강 작업장 | 첫 회수 후 차단판 아래 화물을 왼쪽으로 약 17px 이송 | 62.28 | 76.47 |
| 9 | 은하 관측소 | 높이가 다른 두 이송대가 추락한 화물을 중앙으로 유도 | 59.63 | 73.58 |
| 10 | 빙하 풍동 | 감속장으로 바람 아래쪽 표시를 덮으면 풍압 최대 36% 감소 | 60.92 | 73.58 |
| 11 | 사막 중계소 | 첫 회수 후 4초 주기로 강약이 바뀌는 돌풍 | 63.33 | 75.5 |
| 12 | 중력 연구소 | 반중력장이 경사대와 물체를 덮으면 위로 이동 중인 물체에 상승 보조 | 62.05 | 76.88 |
| 13 | 달 채석장 | 반중력장 범위에서 오른쪽으로 출발한 손수레의 운반 보조 | 66.82 | 83.22 |
| 14 | 궤도 농장 | 감속 풍동과 반중력 상승대를 젖소·트랙터 경로에 분리 배치 | 71.95 | 86.23 |
| 15 | 황혼 전초기지 | 양쪽 끝에서 안으로 향하는 이송대와 차단판 두 개, 첫 회수 후 좌우 풍향 반전 | 72.4 | 93.22 |

## 점검 기록

- 5·8스테이지 이송대는 잠든 물체를 깨워 1.1초 동안 가속하고 감속한다. 발판을 낮춰 기다리는 화물의 충격과 경로 이탈을 줄였다. 13스테이지에서 반중력장을 먼저 설치해도 손수레가 저절로 경사 아래로 끌려가지 않게 했다.
- 최종 본편 30회 모두 완료했다. 입력 기록 60개에서 판단 2,039건과 키 상태 변경 1,262건을 대조해 규칙 위반이 없었다. 두 프로필 모두 모든 임무에서 선체 내구도 100으로 종료했다.
- Godot 4.8 헤드리스·D3D12 필드 검사 각각 143개, 자유 구성 배치 검사 29,815개, 본편 검사 210개, 소품 검사 154개, Windows 패키지 검사 67개를 통과했다. 광선 효과를 장비 비교 화면에서 만들고 남겨 두던 문제도 수정했다.
- [임무 데이터](../scripts/recovery/recovery_campaign.gd)에서 배치와 표시 문구를, [지형 장치](../scripts/recovery/recovery_terrain_device.gd)와 [바람](../scripts/recovery/recovery_airflow.gd)에서 작동 조건을 관리한다. [회귀 검사](../scripts/verify_field_regions.gd)는 화면 모음도 생성한다.

## 배경 원본과 생성 프롬프트

내장 이미지 생성 도구로 2×2 시트 네 장을 생성했다. 각 시트의 공통 문단 뒤에 해당 장면 문단을 연결했다. 게임에서는 [배경 스크립트](../scripts/recovery/recovery_region.gd)가 가장자리 3px을 제외하고 각 장면을 분리한다.

```text
Use case: stylized-concept. Create ONE full-bleed 4:3 LANDSCAPE game background atlas. Divide into a precision 2 by 2 grid, four equally sized wide 4:3 rectangular full-bleed scenic panels, hard cuts EXACTLY at the horizontal and vertical midpoint of the entire image. Absolutely NO borders, gutters, labels, margin, frames or typography. Each quadrant is a different beautiful, original, finished side-scrolling arcade video game background. They share a premium Japanese cel shaded sci-fi adventure game aesthetic, intricate layered silhouettes and atmospheric depth, clear graphic shapes, luminous vivid horizon rim lights against cool midnight shadows, painterly clean gradients, smooth cartoon clouds, NOT pixel art, NOT realistic. Strict side view. These are uncluttered distant backdrops for a physics game. In EACH panel, fill the upper 70 percent with open rich dark or midtone sky and wispy clouds, quiet in the middle for gameplay; the interesting silhouettes and details are concentrated low at the horizon and at the FAR LEFT and RIGHT edges. No visible foreground platform, floor edge, floating objects, UFO, beams, characters, tools, vehicles, logos, HUD or lettering anywhere. The game's separate interactive terrain will cover the bottom strip. Precisely these four scenes:
```

### [시트 1](../assets/backgrounds/field_regions_1.png)

```text
Top left: a tiny sleepy valley in the blue hour, layers of teal pine-covered rolling hills with farm house lights in the valley, shooting stars.
Top right: an alpine dairy ranch with a red barn and white silo on the left, pink lavender dawn over snow peaks.
Bottom left: a tropical island resort with palm silhouettes at the edges, teal bay and coral sunset, distant island hotels.
Bottom right: a night sea container port, orange gantry cranes at both sides and distant cargo lights reflected on deep blue water.
```

### [시트 2](../assets/backgrounds/field_regions_2.png)

```text
Top left: a colossal automated warehouse, distant stacks of gold and dark turquoise shipping containers, cavernous navy shadowed interior overhead, faint roof skylights.
Top right: a golden wheat farm with distant white wind turbines in green hills, fluffy clouds against cobalt sky, golden hour.
Bottom left: a half-built futuristic city seen from a construction site, distant angled steel framework, cranes and leaning towers at the edges, dusty amber haze and dark slate sky.
Bottom right: an industrial metal works at night with smokestacks and cyan lit furnace structures at far edges, molten orange and sparks low in frame, dark blue smoke.
```

### [시트 3](../assets/backgrounds/field_regions_3.png)

```text
Top left: a mountaintop astronomical observatory with white telescope domes on the left under a spectacular purple milky way, distant jagged mountains.
Top right: an arctic wind tunnel test station, low teal steel hangar and turbine intakes in snowy ice canyons, mint aurora.
Bottom left: a desert communications outpost with large radio dishes at right and red beacon masts, violet sky over red sandstone mesas at dusk.
Bottom right: a futuristic gravity laboratory in a deep vast cavern, glowing rippling turquoise energy coils at far sides, tiny luminous windows, blue haze in center.
```

### [시트 4](../assets/backgrounds/field_regions_4.png)

```text
Top left: a lunar mining quarry with layered crags, ore conveyor gantries and small amber lights far away, large pale planet low at upper right in deep space.
Top right: an experimental farm on an alien world, terraced emerald crops and geodesic glass greenhouse domes, immense ringed planet and peach clouds low against midnight sky.
Bottom left: a dramatic last outpost on a ruined alien megacity, intense red glowing distant horizon and cracked alien megastructures, black violet storm clouds.
Bottom right: a peaceful orbital academy training hangar with broad vaulted panoramic window looking at a blue planet's curved horizon and star field, blue silver supports along the two edges.
```
