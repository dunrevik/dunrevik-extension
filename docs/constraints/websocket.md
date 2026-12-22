# WebSocket 실측

검증일 2026-10-12, macOS Steam 1.3.18.6. 동작 판정이며 파일 감시 방식으로 전환할 이유 없음. 이전에 보고된 수신 콜백이 error 타입으로만 도착하는 현상은 재현되지 않음.

## 기본 동작

- 생성 인자는 `url`, `onreceive`, `deflate`, `minreconnectwait`, `maxreconnectwait`. 대기 시간 단위는 초
- `onreceive`는 메시지 타입, 데이터, 오류 문자열을 받음. 정상 이벤트의 오류 문자열은 빈 문자열
- 관찰한 타입은 OPEN, CLOSE, TEXT, BINARY, ERROR, PONG. PING과 FRAGMENT는 소스 기준으로만 확인
- `connect()`는 비동기이며 즉시 반환. 결과는 콜백으로 도착
- 연결 전 송신은 예외 발생. 메시지는 `WebSocket is not connected, can't send text`이며 앞에 호출 위치가 붙음. OPEN 수신 전에도 동일
- 객체 수명이 참조에 묶임. 참조를 버리면 다음 가비지 컬렉션에서 close code 1000으로 끊김
- URL 스킴을 라이브러리가 검증하지 않음. `http://`로 생성해도 정상 연결됨

## 전송

- `sendText`와 `sendBinary`는 여러 인자를 길이 기반으로 이어 붙임. NUL 바이트가 있어도 잘리지 않음
- 바이너리 무결성은 0~255 전 바이트값, 4096바이트, 1 MiB, 실제 이미지 바이트 모두 일치
- 유효하지 않은 UTF-8을 `sendText`로 보내면 close code 1007로 닫히고 예외 발생
- 연속 에코의 서버 수신 간격은 4 KiB에서 p50 28ms, 1 MiB에서 p50 32ms. 33ms 주기 UI 타이머가 콜백 전달을 양자화하기 때문일 가능성(소스 기준 추정)
- 1 MiB 송신 직후 UI 멈춤은 체감되지 않음(주관 관찰)

## 연결 관리

- 서버 중단 시 CLOSE 직후 첫 ERROR가 오고 첫 재시도는 대기 없이 발생
- 재시도 간격은 min에서 시작해 max에서 멈춤. min 1 max 8에서 1,1,1,1,1,3,7,8,8,8초. min 3 max 3에서는 3초 고정. 지터 없음
- 연결 거부 상태의 err는 `Bad file descriptor`로 원인을 담지 않음
- `close()`는 즉시 반환하고 이후 자동 재연결은 없음
- 서버가 꺼진 약 47초 동안 재시도 중에도 UI 멈춤 없음(주관 관찰)

## 확인된 제약

- **wss 불가.** user-agent가 `ixwebsocket/11.4.4 macos nossl zlib 1.3.1`이며 `wss://` 연결 시 err가 `TLS support is not enabled on this platform.` 영구 실패인데도 재시도가 계속됨. macOS Steam 빌드 한정 확인
- 배치 모드에서 수신 불가. 생성, `connect()`, `sendText`는 동작하고 서버가 수신하지만 콜백은 0건. 이벤트 루프가 없기 때문으로 보임(소스 기준)
- 핸드셰이크 무응답 서버에 60초 대기. TCP만 수락하는 서버에서 첫 ERROR가 정확히 60초 뒤에 도착. `close()` 후에도 소켓이 ESTABLISHED로 남는 현상을 두 번 확인했고 원인은 미확인
- `print` 출력은 GUI에서 Aseprite 콘솔 창에만 나옴. 콘솔 창에서 한글이 깨짐
