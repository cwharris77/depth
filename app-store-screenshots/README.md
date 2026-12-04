# App Store screenshots

| Path | Contents | Git |
|------|----------|-----|
| `editor/` | Next.js app that frames raw captures ([README](editor/README.md)) | tracked, except screenshot PNGs |
| `releases/<version>/raw/` | unframed captures | ignored |
| `releases/<version>/export/` | editor export bundles, all sizes | ignored |
| `releases/<version>/upload/` | the framed set to upload to App Store Connect | ignored |

## Per release

Capture from the code of the build being submitted. The capture script stops if the app sources differ from the `ios-v<version>` tag; `-p` skips the check for previews that won't be uploaded. If `main` has moved past the tag, run step 1 in a worktree and copy the results back before removing it:

```bash
git worktree add .claude/worktrees/shots ios-v<version>
```

1. From the repo root (or that worktree), run `scripts/capture-appstore-screenshots.sh`. It writes `releases/<version>/raw/` and copies the captures into the editor.
2. In `editor/`, run `bun install && bun dev` and click **Export bundle**.
3. From the repo root, build the upload set from the downloaded zip:

```bash
scripts/prepare-appstore-upload.sh <export.zip>
```

Upload only from `releases/<version>/upload/`, into the **6.3-inch** iPhone slot (1206×2622, no alpha).
