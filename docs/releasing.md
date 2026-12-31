# Release Otter

A release starts with a tag. GitHub then builds the APK, the Windows zip and the Linux tarball, and puts them on a **draft** release. Nobody sees it until you publish it.

## Each release

1. In a pull request:
   - `CHANGELOG.md`: rename `## [Unreleased]` to `## [0.1.0] - 2027-01-15`, and add an empty `## [Unreleased]` above it.
   - `apps/otter/pubspec.yaml`: set `version: 0.1.0+1`. Raise the number after the `+` every time, or Android won't install the update.
   - `apps/otter/lib/wiring/version.dart`: the same version, without the `+1`. Otter compares it with the newest release.
2. Merge it, then tag `main`:

   ```bash
   git switch main && git pull
   git tag v0.1.0
   git push origin v0.1.0
   ```

3. Wait for the **Release** workflow. It takes the notes from the changelog.
4. Install the APK from the draft on a phone and try it.
5. Retake the screenshots in [issue #1](https://github.com/SoFluffyOS/otter/issues/1).
6. Press **Publish** on the draft. The **Discord release** workflow then posts it to the Discord channel, with its notes and a link. Otter on people's devices finds the release within a day, through `releases/latest`, `Otter-android.apk` and `SHA256SUMS`: keep those names.

A tag with a `-`, such as `v0.2.0-beta.1`, makes a pre-release.

If one platform didn't build, the draft says so. Fix it, then run the workflow again from the **Actions** tab with the same tag: that replaces the draft. It never touches a published release.

## Who can release

Only `simonpham`. The workflow stops for anyone else before it reaches the signing key, and the rule in `.github/rulesets/release-tags.json` lets only the repository's admins create, move or delete `v*` tags. The tag has to be on `main`.

## The signing key

Every release has to be signed with the same key, or Android won't install it over the one before. **Keep a copy of the key and its passwords somewhere safe**: GitHub doesn't give a secret back.

| Secret | What it is |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | The keystore file, from `base64 -i otter.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | The keystore's password |
| `ANDROID_KEY_ALIAS` | The key's name in it |
| `ANDROID_KEY_PASSWORD` | The key's password |

## The post on Discord

It goes out through the channel's webhook, in the secret `DISCORD_RELEASE_WEBHOOK`. **Whoever has that URL can post there**, so keep it out of files. To change it, copy the new one in Discord under **Edit Channel → Integrations → Webhooks**, then run this and paste it:

```bash
gh secret set DISCORD_RELEASE_WEBHOOK -R SoFluffyOS/otter
```

Editing a published release doesn't post it again. To do that, run the workflow from the **Actions** tab with its tag. To see a message without posting it:

```bash
./scripts/discord_release.sh v0.1.0 --print
```

## Try a build on your computer

```bash
OTTER_ALLOW_DEBUG_KEY=1 ./scripts/package_android.sh   # an APK with the debug key
./scripts/package_linux.sh                             # on Linux
./scripts/release_notes.sh Unreleased                  # what the notes will say
```

On Windows, run `./scripts/package_windows.ps1`. To sign with the real key, write `storeFile`, `storePassword`, `keyAlias` and `keyPassword` to `apps/otter/android/key.properties`. Git ignores that file.

## Try an update before it's published

Otter can ask a server on your computer in place of GitHub. Build the version that is out now with this, and the new one with a higher number after the `+`:

```bash
cd apps/otter
OTTER_ALLOW_DEBUG_KEY=1 flutter build apk --release --dart-define=OTTER_UPDATE_FEED=http://127.0.0.1:8899
```

Serve a folder with the new APK as `Otter-android.apk`, its `SHA256SUMS`, and GitHub's answer as `repos/SoFluffyOS/otter/releases/latest`. Copy that from [the real one](https://api.github.com/repos/SoFluffyOS/otter/releases/latest), and change `tag_name`, the sizes and the addresses. Then, with the older version on the phone:

```bash
python3 -m http.server 8899 --bind 127.0.0.1 &
adb reverse tcp:8899 tcp:8899
```

Open **Settings → Updates** and press **Check now**.

## Going public

GitHub Actions is off until the repository is public, where it's free. Then, in this order:

1. Make `SoFluffyOS/wayland_server`, `simonpham/proot`, `SoFluffyOS/virglrenderer` and `simonpham/pocketnt` public. The builds can't fetch them otherwise, and PRoot's and PocketNT's licenses ask for their source.
2. Make this repository public.
3. Turn on Actions, private reporting and the two rules:

   ```bash
   gh api -X PUT repos/SoFluffyOS/otter/actions/permissions -F enabled=true -f allowed_actions=all
   gh api -X PUT repos/SoFluffyOS/otter/private-vulnerability-reporting
   gh api -X POST repos/SoFluffyOS/otter/rulesets --input .github/rulesets/release-tags.json
   gh api -X POST repos/SoFluffyOS/otter/rulesets --input .github/rulesets/main.json
   ```
