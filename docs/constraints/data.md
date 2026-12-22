# 레이어, 직렬화, 배치 모드

## 레이어 속성

검증일 2026-10-13.

- 종류 판별은 `isGroup`, `isTilemap`, `isReference`로 함. 일반 레이어는 `isImage`만 true이고 타일맵과 참조 레이어도 `isImage`가 true
- 그룹과 타일맵은 각각 `layers`, `tileset`을 가지며 해당하지 않는 레이어에서는 nil. 존재하지 않는 속성을 읽으면 오류
- `spr.layers`는 최상위만 돌려주고 `stackIndex`는 부모 안에서 1부터 아래에서 위로 증가
- 참조, 숨김, 그룹 안 레이어의 셀이 모두 `spr.cels`에 포함되고 이미지가 읽힘. 그룹의 `cels`는 비어 있음. 파일에서 가져온 참조 셀은 미시험
- API로 `isVisible`을 바꿀 때 change는 발생하지 않고 이름을 바꿀 때 1회 발생
- 저장 후 다시 연 파일에서도 `isReference`가 유지됨

## 직렬화와 문자열

Lua 5.4. 검증일 2026-10-13.

- 전역 `json`의 `encode`와 `decode`가 동작. 키 사전순 결정적 출력이며 한글은 UTF-8 원문으로 나감
- 디코드 결과는 `JsonObj` userdata. `next`와 `rawlen`은 거부하고 인덱싱, `#`, `tostring`, `json.encode`는 동작. 객체는 `pairs`, 배열은 `ipairs`로 순회
- 숫자는 float로 디코드. 정수값 float에 대해 `math.tointeger`, `%d`, `==`, 테이블 키는 정수로 동작하고 `tostring`만 `255.0`
- 인코더는 빈 테이블을 `[]`로 출력하고 배열 중간의 nil은 오류, NUL이 든 문자열은 NUL 앞에서 말없이 잘리며 잘못된 UTF-8은 통과. 디코더도 잘못된 UTF-8을 통과시킴
- `utf8.len`이 엄격 판정. NUL은 유효로 판정되므로 NUL 부재는 별도 검사가 필요
- 해시 함수는 전역과 `package.loaded`에서 발견되지 않음

## 디코드의 null, 최상위 스칼라, 지수 표기

배치 모드, 1.3.18.6-arm64, 검증일 2026-11-30, 1회 실행.

- 배치 모드에서도 전역 `json`의 `decode`와 `encode`가 동작. `json.null`은 없으며 읽으면 오류
- 객체 안 null은 nil로 읽히지만 `pairs`는 그 키를 값 nil과 함께 내보냄. 키 부재와 구별 가능
- 배열 안 null은 nil로 읽힘. `#v`는 null을 포함한 길이이고 `ipairs`는 첫 null에서 멈춤. 배열에 `pairs`를 쓰면 0건
- 최상위 null은 userdata이며 `tostring`이 `null`
- 최상위 스칼라(`5`, `"x"`, `true`, `-5`)도 userdata로 디코드됨. 산술과 `==`가 모두 실패해 값을 꺼낼 수 없음. 중첩된 스칼라는 일반 Lua 값
- `tostring`과 `json.encode`는 null을 `null`로 되살림
- 지수 표기를 디코드함. `1e2`와 `1.0e2`는 `math.tointeger`로 100이 되고 `1e20`은 nil

## 소수 float의 정수 변환

배치 모드, 1.3.18.6-arm64, 검증일 2026-11-30. 첫 항목은 I-001 로그, 나머지는 구현 중 1회 확인이며 로그를 남기지 않음.

- **`math.tointeger`가 소수부 있는 float를 내림한 정수로 돌려줌.** `1.5`는 1, `127.5`는 127, `-0.25`는 -1. 표준 Lua 5.4는 fail을 돌려줌. 정수 범위 밖(`1e20`)은 nil이며 일반 float와 디코드한 float가 같음
- `-9223372036854775808`은 디코드 뒤 `math.tointeger`로 `math.mininteger`가 됨
- 빈 문자열을 디코드하면 오류

## 배치 모드 종료와 실패 신호

검증일 2026-10-22, 경우별 1회 실행.

- **`os.exit`은 지원되지 않음.** 호출하면 `unsupported function 'exit'` 오류
- 정상 실행은 `PASS empty`와 `RESULT failures=0`을 출력하고 종료 코드 0
- 테스트 하나에 `error("x")`를 넣은 실행은 `FAIL empty`와 `RESULT failures=1`을 출력하고 종료 코드 255
- 존재하지 않는 스크립트 경로로 실행하면 출력이 없고 종료 코드 255. 테스트 실패와 같은 값이므로 종료 코드만으로 구분할 수 없고, `RESULT failures=` 줄은 하네스가 끝까지 실행된 경우에만 나옴
- 처리되지 않은 오류가 항상 같은 값이 되는지는 확인하지 않음
