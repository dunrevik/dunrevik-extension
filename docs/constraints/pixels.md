# 픽셀 표현과 배치 모드 합성

배치 모드, 1.3.18.6-arm64 / API 41, 검증일 2026-11-30, exp6 1회 실행. 원문은 `docs/experiments/exp6_check_inputs.lua`.

## 픽셀 정수

- RGB 이미지의 `getPixel`은 정수 `r | g<<8 | b<<16 | a<<24`. `rgba(255,255,255,255)`는 4294967295이며 양수
- `img.bytes`는 픽셀마다 R, G, B, A 순서. 3x2 이미지는 24바이트, `rowStride`는 12. 행 패딩은 이 크기에서만 확인
- `putPixel`로 넣은 알파 128과 알파 0 픽셀의 RGB가 그대로 읽힘. 그리기 도구와 파일 저장을 거친 경우는 미시험

## 색 모드 상수

- `ColorMode`는 테이블. RGB 0, GRAYSCALE 1, INDEXED 2, TILEMAP 4
- 인덱스와 그레이스케일 스프라이트를 만들 수 있고 `spr.colorMode`와 셀 이미지의 `colorMode`가 상수와 같음

## 스프라이트 합성

- `Sprite`, `newLayer`, `newGroup`, `parent` 지정에 의한 중첩 그룹, `newFrame`, 위치를 준 `newCel`이 동작. 셀의 `position`, `bounds`, 이미지 크기가 넘긴 값과 같음
- 셀이 없는 프레임의 `layer:cel(n)`은 nil
- 숨김 레이어의 셀 이미지가 읽힘
- 그룹을 포함한 재귀 순회에서 `ipairs` 순서가 `stackIndex` 오름차순
- `app.sprite`를 지정한 뒤 `app.command.NewLayer`의 `tilemap`과 `reference`가 동작하고 두 레이어 모두 `newCel`로 셀을 만들 수 있음. 타일맵 셀은 이미지 없이도, `ColorMode.TILEMAP` 이미지로도 만들어짐
- 같은 레이어와 프레임에 `newCel`을 두 번 호출하면 두 번째가 첫 셀을 대체함
- `NewLayer`의 `reference`는 활성 레이어 위가 아니라 맨 아래에 레이어를 만듦. `stackIndex`를 쓰면 오류 없이 그 자리로 옮겨짐(I-002, 일반 레이어 하나인 스프라이트에서 1회 확인)

## 소수 float의 정수 자리

- `string.format("%d")`, `string.char`, `string.rep`, `sub`, `byte`, `getPixel` 좌표, `| 0`이 1.5를 오류 없이 내림해 1로 처리. 표준 Lua 5.4는 오류
- 테이블 키는 내림되지 않아 `t[1.5]`가 nil
- `7 // 2`는 정수 3, `7 / 1`은 float 7.0, `6 // 2.0`은 float 3.0
- 양수에서만 시험함

## 불투명도와 합성 알파

검증일 2026-11-30, exp7 1회 실행. 원문은 `docs/experiments/exp7_opacity.lua`.

- 레이어와 셀의 `opacity`는 정수이며 기본값 255. 쓰고 다시 읽으면 쓴 값. 숨김, 타일맵, 참조 레이어에서도 읽힘
- `newGroup`으로 만든 그룹의 `opacity`는 nil이고 128을 써도 오류 없이 nil. 그룹 안 레이어의 합성 결과가 그룹이 없을 때와 같음
- `Image(spr.spec)`에 `drawSprite(spr, 1)`로 합성할 수 있음
- 합성 알파는 레이어와 셀 불투명도를 먼저 곱한 뒤 픽셀 알파에 적용하며, 곱마다 `(x * y + 127) // 255`
    - 레이어나 셀 하나만 준 112건, 레이어와 셀을 함께 준 7건이 모두 일치
    - 내림 `x * y // 255`는 34건 불일치. 하나씩 차례로 적용하면 알파 1, 레이어 128, 셀 128에서 실제 0, 예측 1
    - 레이어와 셀을 함께 준 조합은 128과 128 하나뿐
- `(x * y + 127) // 255`와 `t = x * y + 128; (t + (t >> 8)) >> 8`은 0~255의 모든 쌍에서 같은 값. 별도 스크립트 1회 실행이며 원문은 보관하지 않음
- 합성 결과의 RGB는 알파가 0이 된 경우를 포함해 저장값 그대로. 투명 이미지 위에 그린 경우만 확인
