# 회수 구역의 소품

테스트룸 → 자유 구성에서 **대상 끄기, 소품 켜기**를 선택하면 네 종류를 동시에 시험할 수 있다. Tab으로 항목을 이동하고 Space로 전환한다. 자유 구성의 소품은 기본으로 꺼져 있다. 임무 프리셋은 해당 임무의 배치를 사용한다.

A/D로 조준하고 Shift로 미세 조정한다. V를 누르면 질량과 파손 가능 여부가 보인다. Space로 광선을 쏜다. 유리병을 올렸다가 놓거나 타이어를 옆으로 밀어 화물에 부딪혀 본다. R로 재시작하면 소품이 복구된다.

| 종류 | 질량 | 충격 기준 (px/s) | 특징 |
|---|---:|---:|---|
| 안전 콘 | 0.65 | 파손 없음 | 가볍고 넘어짐 |
| 타이어 | 1.65 | 파손 없음 | 둥근 바퀴가 굴러가며 튕김 |
| 유리병 | 0.62 | 235 | 목과 몸통의 폭이 다르고 낮은 충격에도 깨짐 |
| 나무 차단대 | 1.95 | 480 | 가로판과 두 다리에 충돌하며 가운데 틈은 비어 있음 |

- 광선은 차폐판이나 화물의 기존 판정 지점까지 검사한다. 앞에 소품이 있으면 소품에 닿고 정상적으로 연료를 소모한다. 소품의 조준은 충돌 면에 한정한다. F와 Tab은 계속 회수 목표에만 적용한다.
- 바람, 감속장, 반중력장의 영향을 받는다. 소품을 맞혀도 화물 전환 여유나 필드 사용 실적을 받지 않는다.
- 접촉면에 수직인 상대 접근 속도와 질량당 충격량 중 큰 값으로 파손을 판정한다. 파손 직후 충돌을 끄고 0.62초 동안 파편을 표시한다. 파편에는 물리 판정이 없다.
- 소품은 화물을 밀 수 있다. 직접 충돌에는 화물 피해를 부여하지 않았다. 밀린 화물이 지형에 부딪치면 기존 충돌 규칙이 적용된다. 회수구에 들어가거나 부서져도 별도 보상과 감점은 없다. 저장 형식은 그대로다.

## 임무 배치

1~3스테이지는 초반 조작 학습을 위해 비워 두었다. 지면에 총 29개를 배치했다. 숫자는 월드 좌표의 x값이다. 자유 연습에서 물건이나 지형과 겹치면 12px 간격으로 빈자리를 찾는다. 공간이 없으면 해당 소품을 생략한다.

| 임무 | 소품과 위치 |
|---|---|
| 4 | 안전 콘 760 |
| 5 | 안전 콘 605 · 유리병 930 |
| 6 | 유리병 590 · 타이어 965 |
| 7 | 안전 콘 700 · 타이어 980 |
| 8 | 나무 차단대 735 · 유리병 910 |
| 9 | 타이어 525 · 나무 차단대 935 · 유리병 683 |
| 10 | 유리병 680 · 안전 콘 925 |
| 11 | 나무 차단대 672 · 타이어 916 |
| 12 | 타이어 435 · 유리병 697 · 안전 콘 976 |
| 13 | 나무 차단대 640 · 안전 콘 962 · 유리병 533 |
| 14 | 유리병 681 · 타이어 780 · 나무 차단대 960 |
| 15 | 안전 콘 490 · 나무 차단대 690 · 유리병 856 · 타이어 1190 |

배치 데이터는 `scripts/recovery/recovery_campaign.gd`, 소품 속성과 파손은 `scripts/recovery/recovery_field_prop.gd`, 배치 및 물리 상호작용은 `scripts/recovery/recovery_field_props.gd`에서 관리한다.

## 검증

Godot 4.8, 60Hz에서 `scripts/verify_field_props.gd`의 154개 항목을 헤드리스와 D3D12에서 모두 통과했다. 12px 낙하는 전부 유지, 105px는 유리병만 파손, 390px는 유리병과 차단대가 파손됐다. 소품이 회수구에 머물러도 회수가 완료되지 않았고 타이어가 상자를 밀었다. 자유 구성 스위치 16조합, 자유 연습 450개 검사와 배포판 51개 검사도 통과했다.

본편은 자동 입력 모델 v3, 시드 1209, 권장 운반 강화(transport)로 첫 학습과 긴 판단을 각 임무당 한 번씩 시험했다. 두 조건 모두 15/15 완료했다. 입력 기록 60개를 대조한 결과 반응·판단 규칙 위반은 없었다. 표는 직전 화물 정렬 검증과 비교해 완료 시간이 달라진 회차다. 최소 반복이므로 성공률 추정이나 난이도 변화의 인과 분석에는 사용하지 않는다.

| 임무 | 조건 | 이전 (초) | 적용 후 (초) |
|---|---|---:|---:|
| 8 | 첫 학습 | 61.08 | 62.85 |
| 8 | 긴 판단 | 74.13 | 75.57 |
| 15 | 첫 학습 | 76.28 | 74.28 |
| 15 | 긴 판단 | 90.88 | 93.63 |

## 이미지 제작

내장 이미지 생성 도구로 투명 배경의 단일 시트를 생성했다. 저장 경로는 [assets/sprites/field_props.png](../assets/sprites/field_props.png)다.

```text
Use case: stylized-concept. Produce ONE transparent PNG game sprite atlas for a side-view 2D UFO cargo recovery arcade game. A square image precisely divided into four equal invisible square cells in a regular 2 by 2 arrangement. EXACTLY four different sprites, one isolated centered item per quadrant. No artwork crossing the center lines. Comfortable transparent gutters all around. Each object fills around 78 percent of its cell along its longest dimension. No text or logos. All elements are original, in straight orthographic side or front elevation, no ground shadows, no pedestal, transparent holes and open spaces, no glow or surroundings. Highly polished Japanese arcade game art with bold crisp midnight indigo contour ink, clean colorful three-tone cel shading, cool reflected shadows, and glossy narrow ivory edge glints from upper left. Large simple shapes easy to recognize as tiny sprites on a game background.
TOP LEFT cell: single upright bright tangerine orange traffic cone with two thick reflective white bands, a broad flat dark rubber foot, tapered silhouette, as tall as it is wide.
TOP RIGHT: one round loose tire with chunky charcoal indigo rubber tread around a metallic steel wheel hub with five lug bolts and a small brass hub cap. Fully circular, centered face-on side view, dark tire with blue-gray edge highlights, no perspective.
BOTTOM LEFT: one upright tall emerald glass soda bottle, sparkling pale mint reflections, silver metal cap, empty unlabelled body with a thick glass base. Strong readable colored solid glass with opaque green interior. About 2.8 times as tall as wide. Intact.
BOTTOM RIGHT: freestanding low wooden traffic barricade facing us straight on, one wide horizontal amber yellow and black diagonal striped hazard plank across the very top on two separated chunky brown wooden vertical posts with short flat feet, clear empty space below center. Width about twice height. Wood grain detail, steel bolts on each end. No other props, no words, no lettering or numbers, no lights.
Strict 2x2 grid, no cell borders or boxes. Genuine transparent background.
```
