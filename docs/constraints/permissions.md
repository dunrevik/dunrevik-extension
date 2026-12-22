# 권한 대화상자와 권한 키

검증일 2026-10-12, macOS Steam 1.3.18.6. 실험용 확장 `pvif-pkgtest`, `pvif-pkgtest2`로 확인.

## 대화상자

- `WebSocket{ url = ... }` 생성 시 뜸. `connect()` 시점이 아님
- 제목은 `Security`. 본문은 `The following script: <스크립트 전체 경로> wants to ...` 형식이며 WebSocket은 `open a WebSocket connection to this URL`, 쓰기는 `write to this file`과 대상 경로를 표시
- 체크박스는 `Don't show this specific alert again for this script`와 `Give full trust to this script`. 버튼은 `Allow to Open Connections` 또는 `Allow Write Access`, 공통으로 `Stop Script`
- **다시 표시하지 않음 체크와 허용을 함께 눌러야 `script_access` 섹션에 저장됨.** 허용만 누르면 다음 생성 때 다시 뜸
- 배치 모드에서는 묻지 않고 통과
- 거부 시 에러는 `the script doesn't have access to create a WebSocket for` 뒤에 주소가 붙고 앞에 호출 위치가 붙음. 부분 문자열 검색으로 판별해야 함

## 권한 키

- **`script_access`의 키는 `.lua` 파일 전체 경로 문자열의 SHA-1.** 파일 내용 해시, 파일명 해시, 폴더 경로 해시는 모두 불일치
- 권한은 호출한 소스 파일 단위. `main.lua`와 `lib/util.lua`에서 각각 `WebSocket{}`을 만들자 대화상자와 키가 따로 생김
- 경로에 사용자 홈이 들어가므로 키는 사용자마다 다름
- 같은 파일에서 URL 스킴을 바꿔도 질문이 다시 뜨지 않음. 다른 호스트에서의 동작은 미확인
- 값은 소켓만 허용 시 8, 같은 파일에서 쓰기까지 허용 후 10. 비트 합이라는 해석은 추정
- **쓰기 권한도 대상 파일이 아니라 스크립트 파일 단위.** 한 파일 쓰기를 허용하면 그 스크립트는 홈 폴더의 다른 파일에도 질문 없이 쓸 수 있음
- 확장 자신의 폴더에 `io.open`으로 쓰는 경우도 대화상자가 뜸. `__pref.lua` 저장에는 뜨지 않음

## 유지와 무효화

- name과 파일 경로를 고정하면 업데이트, 재시작, 제거 후 재설치 모두에서 허용이 유지됨. 0.0.3에서 0.0.4로 내용과 버전을 바꿔도 다시 뜨지 않음
- 확장을 제거하거나 Aseprite를 종료해도 `script_access` 키는 지워지지 않음
- 파일 이동이나 개명 시 허용이 무효가 된다는 것은 해시 판정에서 도출한 것이며 직접 시험하지 않음

## 구조에 미치는 제약

- WebSocket 생성을 한 파일에 모으고 그 경로를 초기에 확정함. 이동이나 개명은 전 사용자에게 질문을 다시 띄움
- 권한에 민감한 파일은 WebSocket 생성 파일 하나. `io.open`을 1차 범위에서 쓰지 않으므로 쓰기 권한 파일 분리 문제는 없음
