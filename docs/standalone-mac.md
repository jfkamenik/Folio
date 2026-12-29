# Standalone Folio for macOS

This guide covers the **1.2 installer**. It includes a menu bar icon, a morning refresh that can run after you quit Folio, and a separate library for each researcher. For the SwiftUI version that runs without Python, see the [native reader guide](../ios/README.md). The two versions keep separate libraries.

[Reading and personalization](../README.md#read-and-personalize) · [Release notes](https://github.com/jfkamenik/Folio/releases/tag/v1.2) · [Support](../SUPPORT.md)

## Install or update

The Mac build is a universal app for **macOS 14 Sonoma or later**, on Apple silicon and Intel. You also need **Python 3.9 or later**, with SQLite and HTTPS support. Folio looks for Homebrew Python first, then Python at `/usr/local/bin/python3` or `/usr/bin/python3`. If you need Python, install the [macOS package from python.org](https://www.python.org/downloads/macos/) and run its **Install Certificates** command, or use `brew install python` with [Homebrew](https://brew.sh/). No pip packages, account or API key are needed.

The installer is unsigned and the app is ad hoc signed. Neither is notarized by Apple. If macOS blocks the download, review [Apple’s guidance](https://support.apple.com/en-us/102445) before deciding whether to open it.

1. [Download the Mac installer](https://github.com/jfkamenik/Folio/releases/download/v1.2/Folio-1.2-macOS-universal.pkg). Quit Folio before updating.
2. Double-click the **.pkg** and follow Installer. It installs **Folio.app** in your home Applications folder (`~/Applications/Folio.app`). Your library and existing schedule stay in place.
3. In Finder press **⇧⌘H**, open **Applications**, then open **Folio**.
4. To refresh automatically, choose **Folio → Enable Daily Refresh at 07:15** in the macOS menu bar. Disable it from the same menu. Manual refresh works without the background job.

To check the download before installing, save the [SHA-256 checksum](https://github.com/jfkamenik/Folio/releases/download/v1.2/Folio-1.2-macOS-universal.pkg.sha256) alongside the installer in Downloads. Run the following in Terminal and look for `OK`.

```sh
cd ~/Downloads && shasum -a 256 -c Folio-1.2-macOS-universal.pkg.sha256
```

## Set up your feed

1. Paste your **public Google Scholar profile** or an **arXiv author URL** such as `https://arxiv.org/a/surname_j_1.html` in the setup window. You can also search by full name.
2. Choose **Preview**, check that the publications are yours, and click **Use this profile**. An author page helps when names overlap. If Scholar declines a request, try the arXiv link.
3. Review the selected subjects in the sidebar. Use **+** to add or remove subjects. If the profile has no arXiv categories, select the subjects you want and save them.
4. Open **Tune ranking** to add current interests, such as a topic, the name of a collaborator or an arXiv paper ID. Click **Apply & rerank**. Mark a few recommendations **Interesting** or **Less relevant** as you read.

Drag the standard macOS title bar to move the window. Closing the window keeps the book icon in the menu bar. Quitting the app leaves an enabled schedule active.

Click your name to see the publications used for ranking, refresh your profile or switch researchers. Each profile has its own settings, editions, bookmarks and ratings. Only the active profile gets the daily update.

In **Daily feed**, use the date menu to revisit up to 45 downloaded editions. Choose **Catch up** to search recent submissions. Select the date range to change it, or use **Open last search** to read the previous results offline. Press Escape to cancel a search.

## AI summaries

Choose **Folio → AI Summaries…** or **AI summaries** in the sidebar. Follow the [provider and privacy guide](../README.md#optional-ai-summaries) to set up OpenAI, a compatible endpoint or Ollama. With OpenAI, **Import key file…** reads a small UTF-8 text file containing only the key. Choose **Save** to store it in Keychain. The original file stays in place. Keep credentials outside repositories and shared folders.

For a local test, start [Ollama](https://docs.ollama.com/quickstart) and run `ollama pull qwen3.5:4b` in Terminal. Choose **Ollama on this Mac → Scan models**, select [qwen3.5:4b](https://ollama.com/library/qwen3.5:4b), then choose **Test connection** and **Save**. You can [disable Ollama’s cloud features](https://docs.ollama.com/faq#how-do-i-disable-ollamas-cloud-features) separately.

## Keyboard shortcuts

| Key | Action |
| --- | --- |
| ⌘F or / | Search the current edition or library |
| ⌘R | Refresh the daily feed or repeat the current catch-up length through today |
| ⌘1 or ⌘2 | Daily feed or saved papers |
| ⌘3 | Choose a catch-up range |
| ⌘, | Tune ranking |
| ← or → | Scroll up or down by one screen |
| J or K | Select next or previous paper |
| A or W | Expand the selected abstract or its ranking explanation |
| S | Toggle bookmark |
| I or X | Toggle interesting or less relevant |

## Schedule and local files

When enabled, a per-user LaunchAgent runs at **07:15 local time**. The 08:15 and 10:15 checks skip a completed morning refresh. Login and app startup check for a missed edition. A sleeping Mac can [run the missed task when it wakes](https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/ScheduledJobs.html). A powered-off or logged-out Mac cannot fetch papers. Scheduled refresh fetches the latest [arXiv RSS announcement](https://info.arxiv.org/help/rss.html). Use **Catch up** to search intervening submissions on demand. Requests are serialized and spaced under the [arXiv usage terms](https://info.arxiv.org/help/api/tou.html).

The local database, request lock and refresh logs live in `~/Library/Application Support/Folio/`. Back up `library.sqlite` when Folio and its worker are idle. Removing the app does not remove the data. Import uses public profile metadata, and arXiv receives the selected category codes, catch-up dates and any paper IDs requested for lookup. Reading and ranking require no account or API key. The interface uses locally bundled [KaTeX](../ui/katex/LICENSE) for mathematics.

To uninstall, choose **Folio → Disable Daily Refresh** if enabled, quit the app and move it to the Trash. Keep the library if you want to restore your ratings later.

## Build from source

Use macOS 14+ with Python 3.9+ and the Xcode command line tools. Install the tools with `xcode-select --install` if needed. The app uses AppKit and WKWebView with a local Python worker. It runs without a web server.

```sh
git clone https://github.com/jfkamenik/Folio.git
cd Folio
bash release.sh --preview
(cd dist && shasum -a 256 -c Folio-*-preview-*-macOS-universal.pkg.sha256)
open dist/Folio-*-preview-*-macOS-universal.pkg
```

The `--preview` flag includes the build number in the installer filename so local tests preserve the released file. With or without this flag, `bash release.sh` runs the offline Python tests, builds the universal app and creates a per-user **.pkg** and SHA-256 checksum in `dist/`. It verifies the package destination, payload, upgrade behavior, app signature, both architectures and startup with an empty library. It does not publish to GitHub. The last command opens Installer. If you have several builds, open the desired package in Finder.

- `bash build.sh` only builds the app and prints its path. For a first install with the background job already enabled, `bash install.sh` builds and copies the app into the home Applications folder and stops if Folio already exists.
- `python3 -B -m unittest` runs offline feed, storage and ranking tests. `python3 -B qa/mac.py` opens a temporary QA app, checks the native title bar and exercises the feed and summary controls in WKWebView with synthetic data and a loopback test server. `ios/test.sh` runs the native reader core tests and checks the shared Swift summary client with a synthetic PDF and simulated provider responses.
- `python3 -B schedule.py remove` disables the job. `python3 -B schedule.py install` restores it. Both commands operate on the copy installed in your home Applications folder.
- `node --check ui/folio.js` checks the JavaScript syntax if you have Node installed. The optional `bash build.sh --qa` build adds a test driver for WKWebView snapshots. Keep QA builds and their temporary libraries separate from your main library.
- Set `FOLIO_HOME` to an isolated directory for tests. The benchmark accepts two JSON files from `profiles.import_profile` and `feeds.fetch` via `python3 -B test_ranking.py --benchmark profile.json feed.json`. Keep personal data outside the repository.
