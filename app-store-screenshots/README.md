# App Store screenshots

| Path | Contents | Git |
|------|----------|-----|
| `editor/` | Next.js app that frames raw captures ([README](editor/README.md)) | tracked, except screenshot PNGs |
| `releases/<version>/raw/` | unframed captures | ignored |
| `releases/<version>/export/` | archived editor export ZIPs, all sizes | ignored |
| `releases/<version>/upload/` | the framed JPEGs to upload to App Store Connect | ignored |

The editor saves slide copy and layout in `editor/app-store-screenshots.json`. Its local image inputs and generated Next.js files are ignored. The editor supports other platforms, but Depth's release deck uses English iPhone screenshots.

## Per release

1. From the Depth repo root, run `scripts/capture-appstore-screenshots.sh -r <version>`. Use the version of the build being submitted. The script checks the app sources against `ios-v<version>` and captures against production by default. Use `-p` only for previews you won't submit. The capture needs the playoff bracket card, which the app shows only from November 15 through February, and it fails if the followed team is out of the playoffs.
2. Open the iPhone deck in the editor:

   ```bash
   cd app-store-screenshots/editor
   bun install
   bun dev
   ```

   Review all ten slides and click **Export bundle** to download the ZIP with both iPhone sizes.
3. From the Depth repo root, run `scripts/prepare-appstore-upload.sh <export.zip> -r <version>` using the same version as step 1. The script archives the ZIP under `export/` and replaces that release's `upload/` directory.
4. Review the JPEGs under `releases/<version>/upload/`. Upload the files in `upload/` itself to the **6.3-inch** iPhone slot (1206×2622) and those in `upload/1320x2868/` to the **6.9-inch** slot, all without alpha. The app is iPhone only, so there is no iPad set.

### Capturing from a tag checkout

If your usual checkout has moved past the release tag, run step 1 in a checkout of `ios-v<version>`. Before removing that checkout, copy these PNGs back to the matching paths in your usual checkout:

- `app-store-screenshots/releases/<version>/raw/*.png` for the release archive.
- `app-store-screenshots/editor/public/screenshots/apple/iphone/en/*.png` for the editor.

Then run steps 2–4 from your usual checkout. Keep the same explicit version even if its `project.yml` has moved on.
