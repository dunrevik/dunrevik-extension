# 이벤트 훅 실측

검증일 2026-10-12~13. 최소 스크립트와 실험용 확장을 GUI에서 실행해 콘솔 로그로 판정.

## 저장 시점

- 저장 전용 이벤트는 없음. `filenamechange`가 실제로 저장된 경우에만 발생하며 취소와 복사본 저장에서는 발생하지 않음
- 같은 파일명 일반 저장에서도 발생하므로 개명과의 구분은 이전 파일명 비교가 필요
- Lua의 `saveAs`와 `saveCopyAs`가 모두 `SaveFileCopyAs`로 보여 `ev.name`으로 구분 불가
- `aftercommand`는 취소에서도 발생하므로 저장 성공 신호가 아님
- Ctrl+S와 Save As는 `BEFORE` → `FILENAMECHANGE` → `AFTER`, `spr:saveAs()`는 `BEFORE` → `AFTER` → `FILENAMECHANGE`. 후자 시점에는 `isModified`가 아직 true
- **`isModified == false`는 저장 완료 신호가 아님.** undo로 저장 시점 위치에 돌아가도 false가 됨
- Timer 폴링은 이벤트보다 21~100ms 늦어 쓸 이유가 없음

## 변경 이벤트

- `change`는 undo 히스토리 변화에 연결됨. 상태 추가는 `fromUndo=false`, 현재 상태 이동은 `fromUndo=true`(소스 기준)
- 붓질 1회에 1회, undo·redo도 각각 1회. 콜백 시점에 `isModified`는 이미 갱신됨
- `Sprite:newLayer()`, `Sprite:setPalette()`, `Palette:setColor()` 직접 호출은 호출 하나에 `change` 1회가 동기로 발생
- 팔레트 전용 이벤트는 없고 `change`로 잡힘. 붓질에서는 팔레트가 바뀌지 않음
- 서버에서 규격이 바뀐 경우에는 `change`가 발생하지 않음

## 스프라이트 생애주기

- **`app.events:on('sitechange')` 하나로 새로 만들기, 열기, 탭 전환, 닫기가 모두 감지됨.** 레이어 추가와 `Sprite()` 생성에서도 발생
- 열기는 `BEFORE 명령` → `BEFORESITE` → `SITE` → `AFTER 명령`. `SITE` 시점에 `app.sprites`에 새 스프라이트가 있음
- 닫기는 `SITE` 시점에 목록에서 빠짐. 저장 확인 창에서 취소하면 `SITE` 없음
- `app.sprites`는 스냅샷이며 읽을 때마다 새로 읽어야 함. 스프라이트 id는 관찰 범위에서 재사용되지 않음
- **`isValid`는 닫힘 신호로 쓸 수 없음.** UI로 닫은 스프라이트는 80초 넘게 true를 유지함

## 리스너 관리

- `events:on()`의 반환값은 레지스트리 참조 번호이며 `off`에 쓸 수 있는 유일한 식별자
- 중복 등록은 중복 호출로 나타남. `off(함수)`는 호출 한 번에 등록 하나만 해제
- **코드가 재사용됨.** `off` 직후 새로 `on`하면 같은 코드가 반환되어 오래된 코드로 `off`하면 새 리스너가 지워짐
- 닫기 전에 `off`하지 않으면 콜백이 잡은 값이 남음. 100KB를 잡은 콜백의 스프라이트 20개를 닫자 Lua 메모리 1955KB 증가, 해제 시 0KB
- UI로 닫는 경우 `sitechange` 콜백 안에서 닫히는 스프라이트에 `off`를 호출하면 성공

## 확장 교체

- 업데이트에서 이전 버전 `exit`가 리스너를 모두 해제한 뒤 새 버전 `init`이 실행되며 중복 호출이 없음
- 열려 있지 않은 파일의 검사는 1차 범위 밖. `app.open()`과 `Sprite{ fromFile }`이 탭을 만들고 활성 스프라이트를 바꿈
