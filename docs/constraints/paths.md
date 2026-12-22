# 한글 파일명과 경로 형태

## macOS

검증일 2026-10-13.

- `sprite.filename`이 유효한 UTF-8. 파일명은 NFD, 폴더명은 NFC로 한 경로 안에 공존. 저장하지 않은 새 스프라이트의 `filename`은 `Sprite`이고 경로가 없음
- 폴더 선택기, 저장 선택기, Finder 붙여넣기, 열린 스프라이트의 폴더가 돌려주는 경로가 모두 같은 NFC 바이트이며 원문 접두 비교가 성공
- **한글 IME로 입력란에 타이핑하면 완성형 음절이 아니라 호환 자모 낱자가 들어감.** 존재하지 않는 경로가 되어 입력란은 한글 경로 입력 수단으로 쓸 수 없음
- `app.fs.isDirectory`, `isFile`, `listFiles`가 NFC와 NFD 두 형태에서 모두 성공. 조회가 형태에 둔감하므로 다른 형태의 외부 경로가 유효성 검사를 통과하면서 원문 접두 비교에서는 실패할 수 있음
- `app.fs.normalizePath`는 한글 형태를 바꾸지 않음
- `Dialog:file`의 선택 메뉴는 `Relative Path`가 기본 체크이며 폴더만 고르는 모드가 없음

## Windows

검증일 2026-10-18. Aseprite 1.3.18.6, PC 1대, 한글 폴더 아래 한글 파일명 스프라이트 1건. `os.setlocale()` 반환값 `en-US`.

- `sprite.filename`이 유효한 UTF-8. 폴더명과 파일명이 모두 NFC이며 NFC·NFD 공존은 관찰되지 않음
- 구분자는 `\`뿐. `app.fs.pathSeparator`와 `package.config`의 첫 바이트가 모두 `\`. 경로는 드라이브 문자로 시작하고 `app.fs.filePath` 결과 끝에 구분자가 없음
- `app.fs.isDirectory`, `isFile`, `listFiles`가 `/`와 `\`를 모두 받음. 완성형 경로에서는 성공하고 분해형 경로에서는 false이며 분해형 폴더의 `listFiles`는 0건. **조회가 정규화 형태에 민감한 쪽은 Windows**
- `app.fs.normalizePath`는 `/`를 `\`로 바꾸고 한글 형태는 바꾸지 않음. 드라이브 문자 대소문자 변환 여부는 확인하지 못함
- 선택기 두 종, 탐색기 주소창 붙여넣기, 열린 스프라이트의 폴더가 모두 같은 NFC 바이트이며 원문 접두 비교가 성공
- 한글 IME로 입력란에 타이핑하면 완성형 음절이 들어감. macOS의 호환 자모 문제는 재현되지 않음
- `app.fs.userDocsPath`가 OneDrive 아래의 한글 폴더이며 유효한 UTF-8
- 코드 페이지 949 환경은 시험하지 못함
