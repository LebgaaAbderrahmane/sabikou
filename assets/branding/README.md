# Branding

Source art and the derived platform files.

| File | What it is |
| --- | --- |
| `icon.jpg` | the original generated artwork (kept for reference, not shipped) |
| `mark.png` | the original generated transparent mark |
| `icon.png` | flat-background icon rebuilt from the mark, 1024×1024 |
| `adaptive_foreground.png` | mark at 54% so the Android mask never clips it |
| `adaptive_monochrome.png` | white silhouette for Android 13 themed icons |
| `splash.png` / `splash_dark.png` | splash marks; the dark one recolours the emerald to mint so it stays legible on `#0B1512` |
| `mark_ui.png` | 512px mark used inside the app (welcome screen, in-app splash) |

The icon was rebuilt on a flat `#F7F5EF` field rather than the generator's
slightly noisy background: it stays crisp at 48 px and matches the theme
exactly.

Regenerate the platform files after changing any source asset:

```bash
dart run flutter_launcher_icons        # mipmaps, adaptive + monochrome layers
dart run flutter_native_splash:create  # launch background, Android 12+ splash
```

Both are driven by `flutter_launcher_icons.yaml` and
`flutter_native_splash.yaml` at the repository root.
