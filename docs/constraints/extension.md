# 확장 구조, 설치, 로드

검증일 2026-10-12, macOS Steam 1.3.18.6. 실험용 확장 두 벌(`pvif-pkgtest` 0.0.1~0.0.4, `pvif-pkgtest2` 0.1.0~0.1.1)로 확인. 소스 판독은 `v1.3.18` 태그의 `src/app/extensions.cpp`이며 1.3.18.6과의 일치는 미확인.

## 설치와 업데이트

- 사용자 설정 디렉터리는 `~/Library/Application Support/Aseprite/`. `extensions` 폴더는 첫 확장 설치 때 생성됨
- **설치 폴더명은 `package.json`의 `name`이며 버전은 경로에 포함되지 않음.** 압축 파일명에 버전이 있어도 반영되지 않음
- `plugin.path`는 설치 폴더 경로이며 끝 슬래시가 없음
- 설치는 Edit > Preferences > Extensions > Add Extension. 신규 설치는 확인과 재시작 없이 즉시 `init` 실행
- 업데이트 확인 문구는 `The extension "name" already exists. Do you want to upgrade from vA to vB?`. 재시작 요구 없음
- 업데이트는 같은 폴더에 덮어씀. 이전 버전 `exit` 후 새 버전 `init`
- 설치 파일은 `__info.json`의 `installedFiles`에 기록되며 하위 폴더도 별도 항목. 목록 밖 파일은 업데이트에서 보존되고 제거 시 그 때문에 폴더가 남음
- 제거 확인 문구는 `Do you really want to uninstall "displayName" extension?`. 제거 때도 `exit`가 호출되고 `__pref.lua`가 함께 삭제됨
- 압축은 zip이며 확장자만 `.aseprite-extension`. 실행한 명령

```bash
zip -qr ../pvif-pkgtest2-0.1.0.aseprite-extension package.json main.lua second.lua lib -x "*.DS_Store"
```

## 진입점과 로드

- `name`, `version`, `displayName`, `description`, `contributes.scripts`만으로 로드됨. 필수 필드 여부는 미확인
- `contributes.scripts`의 파일마다 `init(plugin)`과 `exit(plugin)`이 배열 순서로 따로 호출됨
- `init`과 `exit`에서 `plugin.name`, `plugin.version`, `plugin.path`, `plugin.preferences`를 읽을 수 있음
- **`init`의 오류는 표시되지 않음.** 소스에서 `lua_pcall` 결과가 버려짐. `"..." .. plugin.version`을 쓴 첫 확장이 출력도 명령 등록도 없이 실패했고 `tostring`으로 감싸자 동작함. 원인 값은 가려내지 못함
- **`require`는 파일 최상위에서만 확장 폴더를 찾음.** 명령 콜백 안에서 처음 호출하면 `module 'lib/late' not found`. 확장 경로가 스크립트 로드와 `init` 호출 동안에만 설정되기 때문(소스 기준)
- 콘솔 창은 `print` 호출 때 자동으로 뜸. 메뉴에서 직접 여는 항목은 찾지 못함

## 메뉴 등록

- 존재하지 않는 `group`을 주어도 오류 없이 등록되며 Run Command(Ctrl+Space)에만 나타남
- `plugin:newMenuGroup{ id, title, group }`으로 서브메뉴 생성. 안의 명령은 `newCommand` 호출 순서대로 표시

| group id | 붙는 위치 |
| --- | --- |
| `file_scripts` | File 메뉴의 Scripts 항목 아래, Exit 위 |
| `file_import`, `file_export` | Import, Export 서브메뉴 바로 아래 |
| `edit_fx` | Edit > FX 서브메뉴 안 |
| `sprite_properties` | Sprite 메뉴의 Properties 아래 |
| `layer_properties` | Layer 메뉴의 Open Group 아래 |
| `frame_properties` | 찾지 못함. 존재하지 않는 id와 같은 동작 |
