<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/icon-dark.png">
  <img alt="Dunrevik icon: a pixel art gem" src="docs/images/icon-light.png" width="96">
</picture>

# Dunrevik

Dunrevik is an Aseprite extension that highlights off-palette and semi-transparent pixels while you draw. Click one in the preview window to jump to it in the editor.

![The Dunrevik preview window in Aseprite, with off-palette pixels marked in yellow](docs/images/preview.png)

## Install

1. Download `dunrevik-0.1.0.aseprite-extension` from [Releases](https://github.com/dunrevik/dunrevik-extension/releases).
2. In Aseprite, open Preferences > Extensions, choose Add Extension and pick the file.

Tested with Aseprite 1.3.18.7 on macOS. Not tested on Windows or Linux yet.

## Use

1. Open an RGB sprite and load the palette you want to work with.
2. Run Sprite > Dunrevik > Use Current Palette. The preview window opens.
3. Draw. Off-palette and semi-transparent pixels in the current cel are highlighted, and the window counts them for the whole sprite.
4. Click a highlighted pixel to move the editor to it.

Dunrevik remembers the palette after you close Aseprite. It never changes your sprite.

## What it can't check

- Indexed and grayscale sprites. The window says "Can't check".
- Tilemap layers. They are skipped, and the window says "Partly checked".
- Reference layers.

## Run the tests

From the repository root, with `aseprite` on your path:

    aseprite -b --script plugin-tests/run.lua

A passing run ends with `RESULT failures=0`.

## Status

Shared team palettes are in development.

## License

MIT
