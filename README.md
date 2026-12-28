<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/icon-dark.png">
  <img alt="Dunrevik icon: a pixel art gem" src="docs/images/icon-light.png" width="96">
</picture>

# Dunrevik

**한국어** | [English](#english)

Aseprite에서 그리는 동안 팔레트에 없는 색과 반투명 픽셀을 찾아 표시하는 확장입니다. 표시된 픽셀을 클릭하면 에디터가 그 위치로 이동합니다.

![Dunrevik 미리보기 창. 팔레트에 없는 픽셀이 노란색으로 표시되어 있음](docs/images/preview.png)

## 설치

1. [v0.1.0 다운로드 페이지](https://github.com/dunrevik/dunrevik-extension/releases/tag/v0.1.0)의 Assets에서 이름이 `dunrevik-0.1.0`으로 시작하는 파일을 받습니다. Source code 파일은 필요하지 않습니다.
2. Aseprite에서 Preferences > Extensions를 열고, Add Extension을 눌러 받은 파일을 고릅니다.

macOS의 Aseprite 1.3.18.7에서 확인했습니다. Windows와 Linux에서는 아직 확인하지 못했습니다.

## 사용

1. RGB 스프라이트를 열고, 기준으로 삼을 팔레트를 불러옵니다.
2. Sprite > Dunrevik > Use Current Palette를 실행합니다. 미리보기 창이 열립니다.
3. 그림을 그립니다. 지금 셀에서 팔레트에 없는 픽셀과 반투명 픽셀이 노란색으로 표시되고, 스프라이트 전체의 개수도 나옵니다.
4. 표시된 픽셀을 클릭하면 에디터가 그 위치로 이동합니다.

지정한 팔레트는 Aseprite를 껐다 켜도 남아 있습니다. 팔레트를 바꿨다면 Use Current Palette를 다시 실행합니다. 창을 닫았다면 Sprite > Dunrevik > Preview로 다시 엽니다.

Dunrevik은 그림을 수정하지 않습니다.

## 팀에서 써 보기

지금 버전에서는 각자 같은 팔레트를 불러와 Use Current Palette를 실행하면 같은 기준으로 확인할 수 있습니다. 팀이 팔레트 하나를 공유하고, 바뀐 팔레트를 모두의 Aseprite에 전달하는 기능은 개발 중입니다.

## 확인하지 않는 것

- Indexed와 Grayscale 스프라이트. 창에 "Can't check"가 나옵니다.
- 타일맵 레이어. 건너뛰고, 창에 "Partly checked"가 나옵니다.
- 레퍼런스 레이어.

## 의견 보내기

써 보셨다면 어떤 픽셀이 표시됐는지, 실제로 고칠 것이 있었는지 알려 주세요. 불편한 점이나 궁금한 점도 좋습니다.

- GitHub: [새 의견 쓰기](https://github.com/dunrevik/dunrevik-extension/issues/new)

---

## English

Dunrevik is an Aseprite extension that highlights off-palette and semi-transparent pixels while you draw. Click one in the preview window to jump to it in the editor.

### Install

1. Download the file whose name starts with `dunrevik-0.1.0` from the [v0.1.0 release](https://github.com/dunrevik/dunrevik-extension/releases/tag/v0.1.0).
2. In Aseprite, open Preferences > Extensions, choose Add Extension and pick the file.

Tested with Aseprite 1.3.18.7 on macOS. Not tested on Windows or Linux yet.

### Use

1. Open an RGB sprite and load the palette you want to work with.
2. Run Sprite > Dunrevik > Use Current Palette. The preview window opens.
3. Draw. Off-palette and semi-transparent pixels in the current cel are highlighted, and the window counts them for the whole sprite.
4. Click a highlighted pixel to move the editor to it.

Dunrevik remembers the palette after you close Aseprite. It never changes your sprite.

### What it can't check

- Indexed and grayscale sprites. The window says "Can't check".
- Tilemap layers. They are skipped, and the window says "Partly checked".
- Reference layers.

### Run the tests

From the repository root, with `aseprite` on your path:

    aseprite -b --script plugin-tests/run.lua

A passing run ends with `RESULT failures=0`.

### Feedback

If you try it, tell us which pixels were highlighted and whether any needed fixing. Questions are welcome too.

- GitHub: [Open an issue](https://github.com/dunrevik/dunrevik-extension/issues/new)

### Status

Shared team palettes are in development.

### License

MIT
