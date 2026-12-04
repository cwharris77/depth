# App Store screenshots

| Path | Contents | Git |
|------|----------|-----|
| `editor/` | Next.js app that frames raw captures ([README](editor/README.md)) | tracked, except screenshot PNGs |
| `releases/<version>/raw/` | unframed captures | ignored |
| `releases/<version>/export/` | editor export bundles, all sizes | ignored |
| `releases/<version>/upload/` | the framed set to upload to App Store Connect | ignored |

## Per release

1. From the repo root, run `scripts/capture-appstore-screenshots.sh`. It writes `releases/<version>/raw/` and copies the captures into the editor.
2. In `editor/`, run `bun install && bun dev`, click **Export bundle**, and unzip it into `releases/<version>/export/`.
3. Put the `1284x2778` set in `releases/<version>/upload/` with the alpha channel removed (exports have one). From `releases/<version>/`:

```bash
mkdir -p upload && for f in export/ios/iphone/1284x2778/en/*.png; do sips -s format jpeg -s formatOptions 100 "$f" --out "upload/$(basename "$f" .png).jpg"; done
```

Upload to the **6.5-inch** iPhone slot, which takes 1284×2778. The other exported sizes are rejected by that slot.
