# Orca project icon

[master.svg](master.svg) adapts the sky, sun and cloud from [weather-glass.svg](../../weather-glass.svg).
The larger cloud frames a bold `>_` prompt for the sidebar.

From this directory, regenerate [icon.png](icon.png) with librsvg.

```sh
rsvg-convert -w 256 -h 256 -o icon.png master.svg
```
