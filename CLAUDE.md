# CLAUDE.md

- Claude Code가 작업마다 읽는 색인. 규칙 본문은 `docs/`에 있으며 작업에 해당하는 파일만 열어 읽음
- 제약이 불편해 보여도 우회하지 말고 멈추고 보고할 것
- `docs/`는 지식 베이스의 사본이며 기준이 아님. 사본 기준일은 2026-11-30

## 프로젝트

Dunrevik은 Aseprite에서 작업 중인 스프라이트가 프로젝트 규격을 벗어나지 않는지 편집 중에 검사하고, 서버를 단일 기준으로 삼아 팀이 같은 규격을 공유하게 하는 도구. 구성은 Aseprite 확장(Lua), 서버(Node.js/TypeScript, PostgreSQL), 웹(React). 차별점은 규격의 중앙 보관과 팀 전파, 편집 중 위반 위치 탐색. 이 저장소에는 확장만 있으며 서버와 웹은 포함하지 않음.

## 항상 지킬 것

- 검사 로직은 플러그인에만 둠. 서버는 구조만 검증하고 규칙의 의미를 해석하지 않음
- 위반 좌표, 절대 경로, 프로젝트 루트 경로를 서버로 보내지 않음
- WebSocket 생성은 `plugin/lib/socket.lua` 한 파일에만 둠. 이 경로와 package.json의 name을 바꾸지 않음
- plugin/ 안에서 `io.open`을 쓰지 않음. `change` 이벤트 안에서 스프라이트를 수정하지 않음
- `lib/core/`는 `app`, `Dialog`, `WebSocket`, `Timer`, `plugin`을 참조하지 않음
- 단계 3~5의 직접 구현 구역에서는 코드를 쓰지 않고 개념 설명과 리뷰만 함
- 설계 문서에 없는 결정은 멈추고 근거를 붙인 권고안과 함께 물음
- 작업 중 실제로 깨진 것은 그 자리에서 `docs/review/`에 발생 기록 파일을 만듦. 리뷰 항목은 만들지 않음
- 커밋하지 않음. `docs/`는 `docs/review/`를 빼고 고치지 않음
- 현재 단계는 사용자가 알려 주며 모르면 물음. 단계 범위를 넓히는 제안은 구현하지 말고 지적함
- 한 문서 파일은 60줄을 넘기지 않음

## 문서 지도

- `docs/rules/workflow.md`: 결정, 직접 구현 구역, 발생 기록, 커밋. 작업 시작 전에 읽음
- `docs/rules/structure.md`: 저장소와 모듈 경계. 파일을 어디에 둘지 정할 때
- `docs/rules/contracts.md`: 서버와 계약의 절대 제약. 서버나 프로토콜 코드 전
- `docs/rules/plugin.md`: 플러그인 구조와 범위의 절대 제약. 플러그인 기능 전
- `docs/rules/lua-runtime.md`: init, require, 레이어 판정, 이벤트와 리스너
- `docs/rules/lua-io.md`: JSON 변환과 송신, WebSocket
- `docs/rules/lua-data.md`: preferences 쓰기, 미리보기, 한글 정규화
- `docs/rules/tools.md`: 확정 도구와 미결 사항. 도구를 고르기 전
- `docs/rules/testing.md`: 하네스, 서버 테스트, 공유 샘플. 테스트 전
- `docs/spec/`: 필드를 만들거나 바꾸기 전
    - `body.md` 규격 본문과 봉투, `preferences.md` 키와 저장 규칙, `check-result.md` 검사 모듈 반환
    - `summary.md` 요약과 식별자, `validation.md` 서버 구조 검증과 가드, `protocol.md` 메시지 일곱 종류
- `docs/constraints/`: Aseprite Lua API 실측. Lua 코드 전에 해당 주제 파일을 읽고, `unverified.md`의 항목은 사실로 가정하지 않음
- `docs/experiments/`: 검증된 Lua 실험 원문. 같은 주제의 코드를 새로 쓰기 전에 확인함
- `docs/review/README.md`: 발생 기록의 형식
- `CONTRIBUTING.md`: 커밋 메시지를 제안할 때
