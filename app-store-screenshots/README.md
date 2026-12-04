# App Store screenshots

| Path | Contents | Git |
|------|----------|-----|
| `editor/` | Next.js app that frames raw captures ([README](editor/README.md)) | tracked, except screenshot PNGs |
| `releases/<version>/raw/` | unframed captures | ignored |
| `releases/<version>/export/` | editor export bundles, all sizes | ignored |
| `releases/<version>/upload/` | the framed set to upload to App Store Connect | ignored |

## Per release

1. From the repo root, run `scripts/capture-appstore-screenshots.sh`. It writes `releases/<version>/raw/` and copies the captures into the editor.
2. In `editor/`, run `bun install && bun dev` and click **Export bundle**.
3. From the repo root, build the upload set from the downloaded zip:

```bash
scripts/prepare-appstore-upload.sh <export.zip>
```

Upload only what that script writes to `releases/<version>/upload/`, into the **6.5-inch** iPhone slot (1284×2778, no alpha).
