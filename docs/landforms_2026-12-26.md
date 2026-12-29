# 스테이지별 지형과 충돌 검사

[실제 게임 화면 모음](../build/validation/landforms_20261226_ea6c/render_field_regions_81fde/regions.png)에서 위부터 줄마다 왼쪽에서 오른쪽으로 1~15번과 전용 훈련장을 확인할 수 있다.

테스트룸의 자유 구성에서 임무 배치를 선택하면 지형과 기존 장치가 함께 적용된다. 지형을 끄면 배경을 유지한 채 평평한 바닥과 화면 밖 경계만 남는다. 자유 구성의 기본 섬도 기존 바닥을 유지한다.

## 배치와 전체 임무 완료 시간

초 단위 시간은 Godot 4.8, 60Hz, 시드 1209, 권장 운반 강화, 기존 반응·판단 모델 v3의 두 조건을 임무당 한 번씩 실행해 얻었다. 진입, 회수, 이탈을 포함한다. 반복 횟수가 적고 실제 사용자를 대상으로 한 측정은 아니다.

| 번호 | 위치 | 지형 | 첫 학습 | 긴 판단 |
|---|---|---|---:|---:|
| 1 | 솔빛 계곡 | 중앙 완충대를 향해 내려오는 풀 언덕과 우측 완만한 봉우리 | 54.98 | 71.23 |
| 2 | 설산 목장 | 회전대 양쪽의 눈 덮인 골짜기와 우측 능선 | 37.28 | 46.72 |
| 3 | 산호만 리조트 | 양측 이송대 끝으로 연결되는 해안 모래 둔덕 | 39.75 | 47.45 |
| 4 | 야간 부두 | 화물대 왼쪽 계단식 철골벽과 안전 콘이 놓인 낮은 단 | 62.05 | 73.63 |
| 5 | 자동 분류 창고 | 분류대 양쪽의 적재 벽과 창고 진입 경사 | 61.92 | 68.62 |
| 6 | 풍차 농장 | 유리병 둔덕, 건초 언덕, 타이어가 놓인 골 | 59.77 | 70.82 |
| 7 | 고층 공사장 | 왼쪽 가설 벽과 가스통 받침, 반동 구간 옆 경사 | 62.57 | 75.18 |
| 8 | 제강 작업장 | 금고와 벤치 사이를 평지로 확보한 양측 경사벽 | 62.28 | 76.47 |
| 9 | 은하 관측소 | 양쪽 암벽과 기둥 밑 바위 선반, 차단대용 평지 | 59.63 | 73.58 |
| 10 | 빙하 풍동 | 횡풍 출구 완충 난간 아래 빙벽과 좌측 빙하 비탈 | 60.92 | 73.58 |
| 11 | 사막 중계소 | 수평 암반과 계단식 사암 절벽, 난간 아래 기단 | 63.33 | 75.5 |
| 12 | 중력 연구소 | 중앙 우유통을 받치는 양면 경사대와 연구소 내벽 | 61.6 | 76.35 |
| 13 | 달 채석장 | 왼쪽 하역장 아래 채석면, 상자용 평탄부와 우측 절개지 | 66.38 | 82.32 |
| 14 | 궤도 농장 | 경작지 둑, 타이어가 놓인 골, 트랙터 받침 아래 단구 | 71.95 | 86.23 |
| 15 | 황혼 전초기지 | 양끝 철골 벽과 회송 벨트, 가운데 낮은 경사턱 | 74.17 | 90.47 |
| 훈련 | 궤도 훈련장 | 중앙 연습 공간을 비운 양측 격납고 경사로 | — | — |

## 판정과 검증

- [지형 좌표](../scripts/recovery/recovery_landforms.gd)는 화면 기준 왼쪽부터 x, y 순서다. 같은 x를 두 번 쓰면 수직 벽이 된다. [바닥 구현](../scripts/recovery/recovery_ground.gd)은 이 좌표에서 지형 표면과 충돌 다각형을 만든다. 광선은 지형 표면에서 멈추며 전용 차단판에만 우회 경고가 뜬다.
- 자유 구성에서는 회전한 화물의 전체 폭에서 가장 높은 바닥을 기준으로 출발 높이를 정한다. 소품은 양변에 여유가 있는 평지를 찾는다. 6·7·12·13번의 초기 화물 위치를 조정했고 8번의 중앙 턱은 금고 운반을 방해해 없앴다. 9번은 차단대가 설 수 있도록 평지를 넓혔다.
- [실제 물리 검사](../scripts/verify_landforms.gd)에서 총 699개 표면 지점의 물리 충돌점과 광선 종점의 오차가 각각 0.1px 미만이었다. 언덕에서 타이어가 굴러가는지, 평지 전환 시 충돌이 초기화되는지 등 총 1,748개 검사를 통과했다.
- 자유 구성 29,935개, 지형 장치 146개, 소품 및 초기 착지 181개, 배포판 69개 검사를 통과했다. 초기 90프레임 동안 27개 화물 모두 내구도를 유지했다.
- 두 조건에서 총 30회 완료했고 입력 기록 60개에서 규칙 위반이 없었다. 6번 긴 판단에서 선체가 97로 끝났다. 15번 자동차 내구도는 두 조건 모두 약 134.21/135였다.
- 빠른 임무 전환 시 이전 부두의 충돌이 남는 문제를 수정했다. 4번 운반대와 14번 풍동 입구의 좌표가 겹치는 경우를 배포판에서 확인했다. 수정 후 10~15번을 두 조건에서 각 한 번 더 실행해 12회 모두 완료했다.

## 지형 재질

내장 이미지 생성 도구로 만든 [원본 재질 시트](../assets/backgrounds/terrain_materials.png)를 3열 2행으로 읽는다. 각 면은 월드 좌표로 재질을 배치하고 윗선과 벽 모서리를 별도로 그린다.

```text
Use case: stylized-concept. ONE landscape 3:2 PNG texture atlas for a polished Japanese arcade sci-fi side-view game. A precision THREE column by TWO row grid, six equal size SQUARE tiles, hard cuts at exact thirds horizontally and at half height. Full bleed edge-to-edge materials, no margins, borders, gutters or text. Each square is a seamless wall material seen head-on, the entire square completely filled with a single texture. No sky, no horizon, no upper or lower ledge or silhouette, no perspective, no ground plane, no central object, no characters, no lettering, no numbers. Uniform lighting from upper left. Premium hand-painted cel shaded cartoon game artwork, smooth crisp edges, chunky richly detailed shapes, dark navy ink crevices with very thin cool highlights, moderate contrast, subdued mid to dark value so brightly colored sprites read clearly against it. Avoid repeating triangles; give every tile designer-crafted natural variation.
TOP LEFT: rocky earth cutaway, dark cool brown umber and indigo boulders locked together in soil, small pebbles and fine branching roots, tiny moss flecks.
TOP CENTER: glacial ice wall, layers of fractured deep blue to turquoise ice with long vertical fissures, icy facets, small thin frost veins and trapped bubbles.
TOP RIGHT: desert cliff wall, layered weathered russet sandstone strata with horizontal amber seams, chipped edges and dark burgundy cracks.
BOTTOM LEFT: rough dark moon cliff, blue-grey slate and charcoal rock outcrop, large irregular angular basalt faces with lavender lit edges and fine stone cracks.
BOTTOM CENTER: side of a shipyard cargo gantry, dark gunmetal steel recessed wall panels with inset chunky cross braces, bolts, horizontal pipes, vents, tiny orange marker lights, yellow warning stripes, industrial, front elevation.
BOTTOM RIGHT: sci-fi gravity lab machinery wall. Dark blue steel alloy plates with beveled corners, inset vents, restrained glowing cyan strips, tiny bolts, cables and piping recessed deep inside shadow, orthographic.
The layout is exactly three square tiles across and two down, no gaps.
```
