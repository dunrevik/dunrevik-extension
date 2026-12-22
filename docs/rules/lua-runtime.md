# Lua 규약: 로드, 수치, 이벤트

## 로드와 진입점

- `init` 본문 전체를 `pcall`로 감싸고 실패하면 오류를 직접 `print`함. `init`의 `lua_pcall` 결과는 Aseprite가 버리므로 오류가 조용히 사라짐
- `init`에서 메뉴와 명령 등록을 `plugin.preferences` 접근보다 앞에 둠. 설정 접근은 `type(...) == "table"` 확인과 `pcall` 안에서 하고 실패하면 메모리 테이블로 대체함. `return 5` 같은 파일에서 확장이 죽지 않게 하기 위함
- `plugin.version`을 문자열에 이어 붙일 때는 `tostring`으로 감쌈
- `require`는 파일 최상위에서만 호출하고 결과를 지역 변수에 보관함. 명령 콜백 안과, 확인되지 않았으므로 `init` 안에서도 호출하지 않음. 경로는 슬래시 표기(`require("lib/core/check")`)
- 일반 레이어 판정에 `isImage`를 쓰지 않음. 일반·타일맵·참조 레이어가 모두 `isImage`가 true. `isGroup`, `isTilemap`, `isReference`를 먼저 확인함
- `layers`는 그룹에만, `tileset`은 타일맵에만 있음. 해당하지 않는 레이어에서 읽으면 nil이 아니라 오류
- 검사는 `spr.layers`를 재귀로 순회함. `isReference` 레이어는 제외하고 숨김 레이어는 가시성을 읽지 않고 포함

## 검사 모듈의 수치

- 픽셀은 `getPixel`의 정수를 시프트와 마스크로 분해함. `app.pixelColor`는 core에서 쓸 수 없음
- 정수 피연산자만 쓰고 `/`를 쓰지 않음. 이 빌드는 소수 float를 `getPixel` 좌표, `string.char`, `%d` 같은 정수 자리에 넘기면 오류 없이 내림하고, 테이블 키에서는 내림하지 않아 조회가 빗나감
- `//`도 피연산자가 float면 float를 돌려줌

## 이벤트와 리스너

- 감시 대상 관리는 `sitechange`에서 `app.sprites`를 읽어 함. 새 id는 부착하고 사라진 id는 그 자리에서 해제. 닫힘 판정은 보관한 id가 `app.sprites`에 없는지로 하며 `isValid`를 쓰지 않음
- `sitechange` 콜백은 가볍게 유지하고 검사와 전송을 거기서 하지 않음
- `events:on()`이 돌려주는 코드를 보관하고 `off` 직후 nil로 비움. 코드가 재사용되므로 오래된 코드로 `off`하면 새 리스너가 지워짐. 중복 등록을 하지 않음
- 닫히기 전에 `off`하지 않으면 콜백이 잡은 값이 남아 메모리가 늘어남. 스프라이트 리스너의 콜백은 id 같은 작은 값만 잡는 클로저로 씀
- 같은 이벤트의 콜백 안에서 그 이벤트의 리스너를 `off`하지 않음. 순회 중인 벡터를 건드리는 미정의 동작
- 검사 트리거는 `sprite.events:on('change')`. undo와 redo도 검사 대상이므로 `fromUndo`로 분기하지 않음
- 저장 감지는 `filenamechange`. 이전 파일명을 보관해 비교하고 콜백 안에서 `isModified`를 읽지 않음. `isModified == false`는 undo 위치를 반영하므로 저장 완료 신호가 아님. `aftercommand`도 저장 성공 신호로 쓰지 않음
- 감시 대상에 부착할 때 초기 검사를 수행함. 열자마자 저장하면 `change`가 발생하지 않아 보낼 결과가 없기 때문
- `init`은 `app.sprites` 전체를 훑어 현재 상태를 재구성하고 `exit`는 보관한 모든 코드를 해제함. 업데이트에서는 이전 버전 `exit`가 끝난 뒤 새 버전 `init`이 실행됨
- 서버가 보낸 규격 변경은 `change`를 일으키지 않으므로 `onreceive`에서 `app.sprites`를 순회해 재검사함
