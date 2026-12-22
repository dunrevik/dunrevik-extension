# 확인하지 못한 것

사실로 가정하지 않음. 구현에 필요해지면 실행으로 확인하거나 보고함.

## 확장과 권한

- `Give full trust to this script`가 저장하는 값과 권한 값 10의 비트 의미
- 체크 없이 쓰기 허용만 눌렀을 때의 저장 여부
- 권한이 저장된 파일을 이동하거나 개명했을 때의 동작(해시 판정으로 무효화를 추정함)
- `init()` 안의 `require`와 점 표기 `require`
- `package.json`의 필수 필드와 `name` 또는 `version`이 없을 때의 동작
- Finder 더블클릭 설치, 메뉴 그룹 id의 전체 목록, 첫 확장의 `init` 실패 원인 값
- 소스 판독 내용이 1.3.18.6 태그와 일치하는지

## WebSocket

- `https://` 스킴, PING과 FRAGMENT 수신, `deflate = true`
- Windows와 Linux, 다른 배포 경로 빌드에서의 wss와 기타 동작
- 응답 없는 서버에서 `close()` 후 남은 소켓이 닫히는 계기, 핸드셰이크 대기 60초의 설정 가능 여부
- 재시도 간격 증가 곡선의 식, 원격 서버에 대한 실제 연결 시간과 지연
- 종료 코드와 사유를 CLOSE 콜백이 전달하는지

## 이벤트와 편집

- `saveAs`와 `saveCopyAs` 호출 때의 쓰기 권한 대화상자 발생 여부
- UI로 닫은 스프라이트의 `isValid`가 계속 true인 원인, Close All과 마지막 스프라이트를 닫을 때의 `app.sprite` 값
- 프레임과 레이어 전환에서의 `sitechange` 발생, UI로 눈 아이콘을 토글했을 때의 `change` 발생
- 팔레트의 색값 편집, Load Palette, 정렬, 인덱스 모드 리맵, 256색 서명 비용
- 변경이 없는 저장의 디스크 쓰기 여부, 같은 이벤트 콜백 안의 `off` 동작, `exit`와 `init` 사이에 이벤트가 빠질 가능성
- 배치 모드에서의 `app.events` 동작
- `app.transaction` 안의 `change` 발생 횟수와 undo 단계 수, 오류 시 undo 이력 손상과 그 수정의 1.3.18.6 포함 여부
- 그리기 도구와 파일 저장을 거친 반투명 픽셀의 RGB 보존, 인덱스 모드의 투명 인덱스와 팔레트 알파 동작
- 그룹 불투명도. GUI에서 값을 준 파일을 열었을 때의 API 노출, 그룹을 따로 합성하는 실험 옵션을 켰을 때의 합성
- 레이어와 셀 불투명도를 함께 준 경우의 128과 128 밖 조합
- 파일에서 가져온 참조 이미지 셀의 읽기, 링크된 셀이 프레임마다 따로 열거되는지
- 위반 맵 생성 포함 시간과 두 규칙 합산 시간

## Lua 런타임

- `math.tointeger`가 소수부 있는 float를 내림하는 원인. 빌드의 float에서 정수 변환 설정 때문이라는 추정만 있음
- 음수 소수 float를 정수 자리에 넘겼을 때의 변환. 양수 1.5는 `%d`, `string.char`, `string.rep`, `sub`, `byte`, `getPixel` 좌표, `|`에서 모두 내림됨

## 경로와 OS

- Windows와 Linux의 사용자 설정 디렉터리와 권한 키 계산. Windows 스크립트 폴더는 `%APPDATA%\Aseprite\scripts`
- 로캘 949인 Windows의 `sprite.filename` 바이트, 분해형 이름의 파일을 Windows에서 연 경우의 형태
- 대소문자가 다른 경로로 연 스프라이트의 `filename`, 사용자 계정 이름이 한글인 Windows의 설치 경로와 권한 키
- 네트워크 드라이브, UNC 경로, 260자를 넘는 경로, Linux의 파일명 바이트, 심볼릭 링크 폴더의 루트 접두 비교

## 하네스

- 배치 모드에서 `loadfile`의 env 인자, `io.open`과 `app.fs` 상대 경로의 기준 폴더, `listFiles`의 없는 폴더 반환값과 정렬
- 처리되지 않은 오류의 종료 코드가 항상 같은지
