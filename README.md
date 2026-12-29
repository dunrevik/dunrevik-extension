<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/icon-dark.png">
  <img alt="Dunrevik icon: a pixel art gem" src="docs/images/icon-light.png" width="96">
</picture>

# Dunrevik

**한국어** | [English](#english)

Aseprite에서 그리는 동안 팔레트에 없는 색과 반투명 픽셀을 찾아 표시하는 확장입니다. 표시된 픽셀을 클릭하면 에디터가 그 위치로 이동합니다. 팀이 팔레트 하나를 함께 쓸 수도 있습니다. 웹에서 바꾼 팔레트를 발행하면 연결된 Aseprite에 전달됩니다.

![Dunrevik 미리보기 창. 팔레트에 없는 픽셀이 노란색으로 표시되어 있음](docs/images/preview.png)

## 설치

1. [v0.2.0 다운로드 페이지](https://github.com/dunrevik/dunrevik-extension/releases/tag/v0.2.0)의 Assets에서 `dunrevik-0.2.0.aseprite-extension`을 받습니다. Source code 파일은 필요하지 않습니다.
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

1. [dunrevik.com](https://dunrevik.com)에서 팀을 만듭니다. 계정은 필요하지 않습니다. 웹 화면은 영어입니다.
2. 색을 넣고 발행합니다.
3. 웹에서 초대 글을 복사해 팀에 보냅니다. 초대 글에는 주소와 연결 코드가 들어 있습니다.
4. 각자 Aseprite에서 Sprite > Dunrevik > Connect to Server를 실행하고 주소와 연결 코드를 붙여 넣습니다. Aseprite가 연결을 허용할지 물으면 허용합니다. 미리보기 창에 "Server: connected"가 나오면 연결된 것입니다.

그다음부터는 새로 발행한 팔레트가 연결된 Aseprite에 적용되고, 표시되는 픽셀도 함께 바뀝니다. Aseprite를 다시 켰다면 Connect to Server를 한 번 더 실행합니다. 주소와 코드는 기억하고 있습니다. 그전까지는 마지막으로 받은 팀 팔레트를 씁니다.

확장은 연결 코드만 서버에 보내고 그림은 보내지 않습니다. Aseprite의 연결은 암호화되지 않아, 같은 네트워크에 있는 사람이 연결 코드와 팔레트를 볼 수 있습니다. 연결 코드로는 팔레트를 받을 수만 있습니다. 팔레트를 바꾸려면 편집 링크가 필요하고, 편집 링크는 암호화된 웹에서 씁니다.

팀 팔레트를 쓰는 동안에는 직접 지정한 팔레트를 쓰지 않습니다. 다시 혼자 쓰려면 Sprite > Dunrevik > Stop Using Team Palette를 누르고 Use Current Palette를 실행합니다.

## 확인하지 않는 것

- Indexed와 Grayscale 스프라이트. 창에 "Can't check"가 나옵니다.
- 타일맵 레이어. 건너뛰고, 창에 "Partly checked"가 나옵니다.
- 레퍼런스 레이어.

## 의견 보내기

써 보셨다면 어떤 픽셀이 표시됐는지, 실제로 고칠 것이 있었는지 알려 주세요. 불편한 점이나 궁금한 점도 좋습니다.

- GitHub: [새 의견 쓰기](https://github.com/dunrevik/dunrevik-extension/issues/new)

---

## English

Dunrevik is an Aseprite extension that highlights off-palette and semi-transparent pixels while you draw. Click one in the preview window to jump to it in the editor. A team can share one palette: publish a change on the web page, and connected Aseprite windows use it.

### Install

1. Download `dunrevik-0.2.0.aseprite-extension` from the [v0.2.0 release](https://github.com/dunrevik/dunrevik-extension/releases/tag/v0.2.0).
2. In Aseprite, open Preferences > Extensions, choose Add Extension and pick the file.

Tested with Aseprite 1.3.18.7 on macOS. Not tested on Windows or Linux yet.

### Use

1. Open an RGB sprite and load the palette you want to work with.
2. Run Sprite > Dunrevik > Use Current Palette. The preview window opens.
3. Draw. Off-palette and semi-transparent pixels in the current cel are highlighted, and the window counts them for the whole sprite.
4. Click a highlighted pixel to move the editor to it.

Dunrevik remembers the palette after you close Aseprite. It never changes your sprite.

### Share a palette with your team

1. Create a team at [dunrevik.com](https://dunrevik.com). No account needed.
2. Add your colors there and publish them.
3. Send your team the invite the page gives you. It has an address and a connect code.
4. In Aseprite, everyone runs Sprite > Dunrevik > Connect to Server and pastes the two. If Aseprite asks for permission, allow it. The preview window says "Server: connected".

After that, each published version replaces the palette in connected Aseprite windows, and the highlights change with it. After restarting Aseprite, run Connect to Server again; it remembers the address and the code. Until then the last team palette stays in use.

The extension sends only the connect code to the server, never your sprites. Aseprite can't make encrypted connections, so someone on the same network could read the connect code and the palette. The connect code can only receive the palette. Changing it needs the editing link, which is used on the encrypted web page.

A team palette takes the place of the one you set yourself. To use your own again, run Sprite > Dunrevik > Stop Using Team Palette, then Use Current Palette.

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

### In this repository

The extension and its tests. The server and the web page are not included.

### License

MIT
