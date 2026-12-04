# App Store screenshots

| Path | Contents | Git |
|------|----------|-----|
| `editor/` | Next.js app that frames raw captures ([README](editor/README.md)) | tracked, except screenshot PNGs |
| `releases/<version>/raw/` | unframed captures | ignored |
| `releases/<version>/export/` | editor export bundles, all sizes | ignored |
| `releases/<version>/upload/` | the framed upload sets, one folder per display slot | ignored |

## Per release

1. From the repo root, run `scripts/capture-appstore-screenshots.sh`. It writes `releases/<version>/raw/` and copies the captures into the editor.
2. In `editor/`, run `bun install && bun dev` and click **Export bundle**.
3. From the repo root, build the upload sets from the downloaded zip:

```bash
scripts/prepare-appstore-upload.sh <export.zip>
```

Upload only from `releases/<version>/upload/`, matching the folder to the slot App Store Connect is showing:

| Slot | Folder | Size |
|------|--------|------|
| 6.9" | `upload/6.9in/` | 1320×2868 |
| 6.5" | `upload/6.5in/` | 1284×2778 |
| 6.1" / 6.3" | `upload/6.3in/` | 1206×2622 |
