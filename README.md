# Folio

**A personalized daily arXiv reader for Mac and iPhone.** Folio ranks new papers using your publication history, gives recent work more weight, and lets you steer the next edition with a few clicks. Select any score to see which terms or papers influenced the recommendation.

**[Download Folio 1.1 for Mac (.pkg)](https://github.com/jfkamenik/Folio/releases/download/v1.1/Folio-1.1-macOS-universal.pkg)** · [Release notes](https://github.com/jfkamenik/Folio/releases/tag/v1.1) · [Run on iPhone](ios/README.md) · [Build from source](#build-from-source)

![Folio showing three ranked papers, subject filters and abstract previews](Folio-preview.png)

*Example screen with a fictional researcher and simulated papers.*

## Install on a Mac

The Mac build is a universal app for **macOS 14 Sonoma or later**, on Apple silicon and Intel. You also need **Python 3.9 or later**, with SQLite and HTTPS support. Folio looks for Homebrew Python first, then Python at `/usr/local/bin/python3` or `/usr/bin/python3`. If you need Python, install the [macOS package from python.org](https://www.python.org/downloads/macos/) and run its **Install Certificates** command, or use `brew install python` with [Homebrew](https://brew.sh/). No pip packages, account or API key are needed.

The installer is unsigned and the app is ad hoc signed. Neither is notarized by Apple. If macOS blocks the download, review [Apple’s guidance](https://support.apple.com/en-us/102445) before deciding whether to open it.

1. [Download the Mac installer](https://github.com/jfkamenik/Folio/releases/download/v1.1/Folio-1.1-macOS-universal.pkg). Quit Folio before updating.
2. Double-click the **.pkg** and follow Installer. It installs **Folio.app** in your home Applications folder (`~/Applications/Folio.app`). Your library and existing schedule stay in place.
3. In Finder press **⇧⌘H**, open **Applications**, then open **Folio**.
4. To refresh automatically, choose **Folio → Enable Daily Refresh at 07:15** in the macOS menu bar. Disable it from the same menu. Manual refresh works without the background job.

To check the download before installing, save the [SHA-256 checksum](https://github.com/jfkamenik/Folio/releases/download/v1.1/Folio-1.1-macOS-universal.pkg.sha256) alongside the installer in Downloads. Run the following in Terminal and look for `OK`.

```sh
cd ~/Downloads && shasum -a 256 -c Folio-1.1-macOS-universal.pkg.sha256
```

## Run on iPhone

[Download the Folio 1.1 source](https://github.com/jfkamenik/Folio/archive/refs/tags/v1.1.zip), unzip it and open [ios/Folio.xcodeproj](ios/Folio.xcodeproj) in Xcode 16 or newer. Choose a simulator or select a signing team and your connected iPhone running iOS 17 or later. Run with **⌘R**. See the [iPhone guide](ios/README.md) for setup, gestures and testing. There is no App Store or TestFlight build.

The standalone SwiftUI app supports profile previews, subject selection, ranking, continuous scrolling, Catch up, bookmarks, feedback and offline reading. It checks for a daily edition when opened or brought to the foreground. Each device keeps its own library and calculates scores locally. The phone italicizes single-letter math variables and keeps more complex equations in TeX. Ollama summaries are available only on Mac.

## Get your first recommendations on Mac

1. Paste your **public Google Scholar profile** or an **arXiv author URL** such as `https://arxiv.org/a/surname_j_1.html` in the setup window. You can also search by full name.
2. Choose **Preview**, check that the publications are yours, and click **Use this profile**. An author page helps when names overlap. If Scholar declines a request, try the arXiv link.
3. Review the selected subjects in the sidebar. Use **+** to add or remove subjects. If the profile has no arXiv categories, select the subjects you want and save them.
4. Open **Tune ranking** to add current interests, such as a topic, the name of a collaborator or an arXiv paper ID. Click **Apply & rerank**. Mark a few recommendations **Interesting** or **Less relevant** as you read.

Drag the standard macOS title bar to move the window. Closing the window keeps the book icon in the menu bar. Quitting the app leaves an enabled schedule active.

## Read and personalize

- **Daily feed** opens the latest available announcement. Scroll to load more cards automatically. Search and subject filters cover the whole list, including papers farther down. Use the date menu to revisit one of the last 45 downloaded editions. Weekends, holidays and failed downloads can leave an earlier date on screen.
- **Catch up** (⌘3) ranks the past **1–30 days** together, with a default of seven. Choose a preset or enter a whole number, check the inclusive dates and click **Find papers**. Folio searches arXiv even for days your Mac was offline. Click the date range to change it, or use **Open last search** in the dialog to reopen the previous results offline.
- **Read more** expands an abstract. Click a title to open its arXiv record, **PDF** to read the paper or the copy icon to copy its link. **Highlights** pairs a sentence selected from the abstract with matching research when there is a useful connection. The list icon switches to compact mode.
- Click a **point score** for the reasons behind it and related papers. The score measures relative affinity within an edition. A score of 60 does not imply a 60% chance you will find a paper useful.
- **Interesting** and **Less relevant** affect the next refresh. Choose **Rerank now** after rating a paper to apply feedback immediately. Click the same thumb again to undo it. **Feedback** lets you review and revise past votes. **Saved** is a separate reading list. Neither bookmarks nor opening links affect scores.
- Under **Tune ranking**, set the half-life of your publication history, enter priority topics, follow authors or paste arXiv paper IDs and links. Specify one author or paper per line. Full names help distinguish authors who share a surname. The initial two-year half-life gives more influence to current work while preserving a smaller contribution from older research.
- The **+** beside **Subjects** edits which feeds are downloaded. Click a subject to filter the current view, and click again to clear. Cross-listed papers can count toward several subjects. Revisions are excluded. Interests and followed authors only influence the papers in the selected feeds.
- Click your **name** to inspect the publications used, refresh the profile, import another public Google Scholar or arXiv author page, or switch between researchers. Check the preview for namesakes or missing publications. Each source has separate settings, editions and marks. Only the active profile gets the daily update.

### How Catch up counts days

Folio uses [arXiv’s original submission dates](https://info.arxiv.org/help/api/user-manual.html), including today in UTC. A three-day search on May 7 covers May 5 through May 7. The daily RSS feed uses **announcement** dates. A paper announced today may have been submitted several days earlier, and some recent submissions have yet to become public.

Folio downloads each page for your followed subjects, includes cross-listings once, excludes your own identified papers and ranks the entire range together. Large searches can take minutes. Use **Cancel** or Escape to stop. A warning identifies incomplete results. A failed search leaves the previous one available. Each researcher retains one catch-up separately from daily editions. Changing the subjects clears the cached search. Saved papers and feedback remain.

### Mac shortcuts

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

## How the Mac ranks papers

Folio starts from up to 100 dated publications. It can match a public Scholar profile to [INSPIRE](https://inspirehep.net/) using name and publication titles, or enrich Scholar titles from arXiv. If richer metadata is unavailable, title-only entries can remain. The application tries to refresh this publication list weekly. A failed or substantially less complete update leaves the prior list in place.

Folio builds sparse TF-IDF vectors of words and two-word phrases with extra weight on titles. It normalizes common physics terms and some TeX notation. Similarity to the weighted publication profile and to individual papers both contribute. The age weight for a paper of age *t* with chosen half-life *h* is 0.82 × 2^(−t/h) + 0.18 × 2^(−t/4h). The influence of very large collaborations is reduced. Subjects and repeated coauthor matches contribute smaller signals. Explicit topics, authors, closest reference papers and the most similar positive and negative votes among the latest 240 ratings influence the final order. Exact name collisions, ambiguous abbreviations and unrelated uses of the same words can still produce weak matches.

[IArxiv’s published description](https://ai-sunrise.com/projects/iarxiv/) describes topic models and learning from readership. Folio uses explicit feedback and keeps the model local. [ArXivDigest](https://arxiv.org/abs/2009.11576) also motivated showing the reason for a match. A local experiment in `test_ranking.py` hid later small-team works and measured how highly they ranked against 185 daily papers. Five overlapping time splits yielded mean average precision of 0.656 with two-year weighting and 0.657 without age decay. Authorship is a proxy for interest. This experiment provides no evidence of an advantage over IArxiv. The most useful evaluation will come from your own ratings.

## Optional AI summaries on Mac

Highlights are local extracted text and rule-based explanations. For on-demand generative summaries, run [Ollama](https://docs.ollama.com/quickstart) with a downloaded text model. In **Tune ranking**, click **Scan models**, select it and apply. **AI summary** then appears on papers. Folio sends the title, abstract, matched titles, matching signals and priority topics to the Ollama API on 127.0.0.1 only when requested. It filters out remote models. You can also disable cloud features in [Ollama's settings](https://docs.ollama.com/faq). Summaries last for the current session and should be checked against the abstract. No model is downloaded by the app.

## Mac schedule and local files

When enabled, a per-user LaunchAgent runs at **07:15 local time**. The 08:15 and 10:15 checks skip a completed morning refresh. Login and app startup check for a missed edition. A sleeping Mac can [run the missed task when it wakes](https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/ScheduledJobs.html). A powered-off or logged-out Mac cannot fetch papers. Scheduled refresh fetches the latest [arXiv RSS announcement](https://info.arxiv.org/help/rss.html). Use **Catch up** to search intervening submissions on demand. Requests are serialized and spaced under the [arXiv usage terms](https://info.arxiv.org/help/api/tou.html).

The local database, request lock and refresh logs live in `~/Library/Application Support/Folio/`. Back up `library.sqlite` when Folio and its worker are idle. Removing the app does not remove the data. Import uses public profile metadata, and arXiv receives the selected category codes, catch-up dates and any paper IDs requested for lookup. No account or API key is required. The interface uses locally bundled [KaTeX](ui/katex/LICENSE) for mathematics.

To update, quit Folio and run the new package. Your library stays in place. To uninstall, choose **Folio → Disable Daily Refresh** if enabled, quit the app and move it to the Trash. Keep the library if you want to restore your ratings later.

## Build from source

Use macOS 14+ with Python 3.9+ and the Xcode command line tools. Install the tools with `xcode-select --install` if needed. The app uses AppKit and WKWebView with a local Python worker. It runs without a web server.

```sh
git clone https://github.com/jfkamenik/Folio.git
cd Folio
bash release.sh
(cd dist && shasum -a 256 -c Folio-*-macOS-universal.pkg.sha256)
open dist/Folio-*-macOS-universal.pkg
```

`bash release.sh` runs the offline Python tests, builds the universal app and creates a per-user **.pkg** and SHA-256 checksum in `dist/`. It verifies the package destination, payload, upgrade behavior, app signature, both architectures and startup with an empty library. It does not publish to GitHub. The last command opens Installer. If you have several builds, open the desired package in Finder.

- `bash build.sh` only builds the app and prints its path. For a first install with the background job already enabled, `bash install.sh` builds and copies the app into the home Applications folder and stops if Folio already exists.
- `python3 -B -m unittest` runs offline feed, storage and ranking tests. `python3 -B qa/mac.py` opens a temporary QA app, checks the native title bar and exercises the feed in WKWebView with synthetic data. `ios/test.sh` runs the iPhone core tests.
- `python3 -B schedule.py remove` disables the job. `python3 -B schedule.py install` restores it. Both commands operate on the copy installed in your home Applications folder.
- `node --check ui/folio.js` checks the JavaScript syntax if you have Node installed. The optional `bash build.sh --qa` build adds a test driver for WKWebView snapshots. Keep QA builds and their temporary libraries separate from your main library.
- Set `FOLIO_HOME` to an isolated directory for tests. The benchmark accepts two JSON files from `profiles.import_profile` and `feeds.fetch` via `python3 -B test_ranking.py --benchmark profile.json feed.json`. Keep personal data outside the repository.

Folio is an independent reader. It uses arXiv metadata and bundles KaTeX 0.19.1 with its [MIT license](ui/katex/LICENSE). Please report reproducible problems in [Issues](https://github.com/jfkamenik/Folio/issues) without attaching your private library or credentials.
