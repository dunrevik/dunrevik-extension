# 수동 점검

배치 모드로 확인할 수 없는 화면 동작의 점검 항목. 점검할 때마다 Aseprite 버전, OS, 날짜, 결과를 함께 적음.

| Aseprite Version | OS | Date |
| --- | --- | --- |
| v1.3.18.7 | macOS | 26.12.22 |

## 설치

- [x] `plugin/` 안에서 `zip -qr ../dunrevik-<버전>.aseprite-extension . -x "*.DS_Store" "*.gitkeep"`로 만든 압축이 Preferences > Extensions > Add Extension으로 설치됨
- [x] 재시작 없이 Sprite > Dunrevik 메뉴에 Preview와 Use Current Palette가 나타남
- [x] 제거하면 메뉴가 사라지고 오류 창이 뜨지 않음

## 규격 지정

| Aseprite Version | OS | Date |
| --- | --- | --- |
| v1.3.18.7 | macOS | 26.12.22 |

- [x] 스프라이트가 없으면 Use Current Palette가 비활성
- [x] Use Current Palette를 실행하면 미리보기가 열리고 첫 줄의 색 개수가 팔레트와 같음
- [x] Aseprite를 정상 종료하고 다시 열어도 지정한 팔레트가 남아 있음

## 자동 검사와 미리보기

| Aseprite Version | OS | Date |
| --- | --- | --- |
| v1.3.18.7 | macOS | 26.12.22 |

- [x] 팔레트에 없는 색으로 한 픽셀을 그리면 곧바로 그 위치가 강조됨
- [x] 반투명 픽셀을 그리면 강조되고 semi-transparent 건수가 늘어남
- [x] 실행 취소와 다시 실행에 강조와 건수가 따라 바뀜
- [x] 레이어, 프레임, 탭을 바꾸면 그 셀의 내용으로 바뀜
- [x] 타일맵 레이어가 있으면 Partly checked 줄이 보임
- [x] 인덱스 모드로 바꾸면 0건이 아니라 Can't check로 보임
- [x] 캔버스보다 큰 스프라이트에서도 외톨이 위반 픽셀 하나가 보임

## 클릭 이동

- [x] 강조된 픽셀을 클릭하면 에디터 가운데로 그 픽셀이 옴
- [x] 강조되지 않은 곳을 클릭하면 아무 일도 없음

## 창 닫기

- [x] 미리보기를 닫고 다시 열 수 있고, 닫은 동안 그려도 오류가 없음
- [x] 스프라이트를 모두 닫으면 No sprite open으로 바뀜

## 서버 연결

| Aseprite Version | OS | Date |
| --- | --- | --- |
|  |  |  |

- [ ] 서버를 켜고 Sprite > Dunrevik > Connect to Server를 실행하면 주소와 연결 코드 창이 뜨고, 코드를 넣고 Connect를 누르면 연결 허용 창이 뜸
- [ ] 허용하면 미리보기 둘째 줄이 Server: connected로 바뀌고 발행된 팔레트가 적용됨
- [ ] 틀린 연결 코드를 넣으면 this connect code doesn't work로 바뀌고 다시 시도하지 않음
- [ ] 웹에서 색 하나를 빼고 발행하면 아무것도 누르지 않아도 그 색의 픽셀이 강조됨
- [ ] 허용 창에서 Stop Script를 누르면 주소 창이 안내와 함께 다시 뜸
- [ ] 서버를 끄면 can't connect로 바뀌고 팔레트는 그대로 쓰임. 다시 켜면 connected로 돌아옴
- [ ] Disconnect from Server 뒤에도 팔레트가 남고, Stop Using Team Palette를 누르면 Use Current Palette를 다시 쓸 수 있음
