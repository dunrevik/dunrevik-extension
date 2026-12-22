# 저장소 구조와 모듈 경계

단일 저장소 `dunrevik`. 플러그인, 서버, 웹이 같은 샘플과 같은 규격 개정을 공유하므로 나누지 않음.

## 최상위

- `CLAUDE.md`: 작업 규약 색인
- `CONTRIBUTING.md`: 커밋 규격
- `docs/`: 설계 문서. 폴더별 역할은 CLAUDE.md에 있음
- `samples/`: 서버와 Lua 하네스가 함께 읽는 공유 샘플
- `plugin/`: Aseprite 확장. 배포 압축의 루트이며 이 폴더 밖 파일은 배포물에 들어가지 않음
- `plugin-tests/`: 배치 모드 하네스. plugin/ 밖에 둠
- `server/`, `web/`: 구현 전이라 이 저장소에 없음. 아래 서버와 웹 절은 설계이며, 만들 때 각자 package.json을 가짐. 패키지명 `dunrevik-server`, `dunrevik-web`

## 플러그인

- `package.json`의 name은 `dunrevik`, displayName은 `Dunrevik`. name은 설치 폴더명이자 권한 키 경로의 일부라 바꾸지 않음. displayName에 Aseprite 제품명을 붙이지 않는 것은 브랜드 사용 규정을 확인하지 못했기 때문
- `main.lua`: init과 exit, 메뉴와 명령 등록, 모듈 조립. `contributes.scripts`에는 main.lua 하나만 지정
- `lib/core/`: 순수 모듈. 검사, 한글 정규화, 규격 가드와 순수 테이블 변환, preferences 보호 함수, 수정 계산, 메시지 직렬화와 검증
- `lib/ui/`: Dialog 기반 화면. 미리보기, 루트 확인, 상태 줄
- `lib/socket.lua`: WebSocket 생성 전용 파일
- core는 `app`, `Dialog`, `WebSocket`, `Timer`, `plugin`을 참조하지 않음. 쓸 수 있는 것은 Lua 표준 라이브러리, `json`, `utf8`, 읽기 전용 열거 전역 `ColorMode`, 인자로 받은 Sprite·Image·Cel 같은 값 객체
- core가 ui나 socket을 require하는 일은 없어야 함

## 서버

- 구성은 `server/src/modules/{spec,report,project}`, `server/src/adapters/{ws,http}`, `server/src/main.ts`
- 모듈은 spec(발행, 버전, 구조 검증), report(검사 요약, 적용 상태), project(프로젝트, 팀원, 접속 식별). library는 이름만 예약하며 디렉터리·테이블·라우트를 만들지 않음
- 모듈 안 계층은 domain, application, infrastructure. 의존은 바깥에서 안쪽으로만 향함
    - domain: 집합체 Spec(버전 포함)과 CheckReport, 도메인 규칙. 다른 계층과 외부 라이브러리를 import하지 않음
    - application: 유스케이스와 포트 선언. domain만 import
    - infrastructure: 포트의 아웃바운드 구현. application과 domain을 import
- adapters/ws와 adapters/http는 동등한 인바운드 어댑터. application의 유스케이스만 호출함
- main.ts가 유일한 조립 지점
- 모듈 사이 참조는 상대 모듈 application의 공개 인터페이스로만 함. report가 요약 totals의 키를 검증할 때 spec의 종류 집합을 읽는 것이 대표 사례
- SpecBroadcaster 같은 전파 포트는 application이 선언하고 ws 게이트웨이가 구현함
- 전파의 정합성은 접속 시 catch-up에서 나옴. push는 지연을 줄이는 최적화이므로 정합성을 기대지 않음
- 서버 스택 재검토 관문의 결과가 나오기 전에는 server/ 아래에 코드를 만들지 않음

## 웹

- React. REST만 사용하며 WebSocket 협상 대상이 아님
- 발행, 팀 관리, 토큰 발급과 폐기는 웹 전용 경로
- 규격 편집 화면은 제출 전에 본문을 정규화함(hex 소문자화 등). 서버는 고쳐 주지 않고 거부함
- 식별자는 표시할 때만 NFC로 합침. 서버 값을 정규화해서 되돌려 보내지 않음
- 라이브러리 열람과 태그 검색은 1차 범위에서 구현하지 않음
