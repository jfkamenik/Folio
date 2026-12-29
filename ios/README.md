# Native Folio for iPhone, iPad and Mac

One SwiftUI project builds a reader for **iOS 17**, **iPadOS 17** and **macOS 14** or later. Each device downloads public arXiv metadata, ranks it locally and keeps up to 45 daily editions, the last catch-up and your library available offline. Reading and ranking work without Python, a Folio account or an API key.

[Run from source](#run-from-source) · [First feed](#set-up-your-feed) · [iPhone](#iphone-controls) · [iPad](#ipad-controls) · [Mac](#mac-controls) · [Support](../SUPPORT.md)

<p>
  <img src="https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/Feed.png" alt="Ranked feed on iPhone 16" width="29%">
  <img src="https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/Explanation.png" alt="Paper abstract with the recommendation expanded" width="29%">
  <img src="https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/CatchUp.png" alt="Choosing 14 days in dark mode with larger text on iPhone SE" width="35%">
</p>

Open full size — [Ranked feed](https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/Feed.png) · [Ranking explanation](https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/Explanation.png) · [Catch up](https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/CatchUp.png)

*These earlier iPhone previews use fictional researchers and simulated papers. The current reader has four collection controls above the list.*

## Run from source

1. Clone the [repository](https://github.com/jfkamenik/Folio) or unzip the [current source](https://github.com/jfkamenik/Folio/archive/refs/heads/main.zip). On a Mac with Xcode 16 or newer, open [Folio.xcodeproj](Folio.xcodeproj) in the `ios` folder.
2. Select the **Folio** scheme. For the native Mac reader, choose **My Mac** and use **Sign to Run Locally** if prompted. For iPhone or iPad, choose a simulator for that device. Press **⌘R**. If Xcode has no simulator devices, install an iOS runtime in Xcode Settings or run `xcodebuild -downloadPlatform iOS`. Check the result with `xcrun simctl list runtimes`.
3. To run on your iPhone or iPad, select the **Folio** target under **Signing & Capabilities**. Choose your own development team and a unique bundle identifier. Connect your device, select it as the destination and press **⌘R**. Follow Xcode’s prompts for device trust and Developer Mode. The repository contains no team identity, credentials or signing profiles.

## Set up your feed

1. Enter a public Google Scholar URL, arXiv author URL or full name. Choose **Preview**, uncheck unrelated publications and choose **Use this profile**. An arXiv author page helps distinguish namesakes. If Scholar declines a request, try the other options.
2. Review **Subjects** and choose **Start**. You can also skip profile import and start with subjects alone.
3. Use **+** beside **Subjects** to change the downloaded categories, then **Save subjects**. To filter the current list, select a subject in **Subjects**. Choose it again to clear the filter.
4. Open **Tune ranking** with the sliders. Choose a publication half-life under **Recent work**, enter **Priority topics** separated by commas or line breaks, and add **Authors to follow** or **Reference papers**. Enter one full name or one arXiv ID or link per line. You can add up to 20 reference papers. Choose **Apply & rerank**.

## Read and personalize

**Daily feed**, **Catch up**, **Saved** and **Feedback** are above the paper list on all three devices. Search for any combination of title words, authors, arXiv IDs, categories and abstract text. Choose **Clear filters** to start over.

- **Daily feed** opens the latest announcement. Use the date menu to revisit up to 45 downloaded editions. An earlier edition may use different subjects.
- **Catch up** searches original submission dates over 1–30 days including today in UTC. Check the date range and choose **Find papers**. Keep the app open during a large request. Canceling or an incomplete download leaves the previous result intact. Choose **Open last search** to read it offline. Changing subjects clears that search.
- **Saved** contains your bookmarks. **Feedback** shows past ratings. Filter by **Interesting** or **Less relevant**. Repeat a rating to undo it. Ratings influence future rankings. Choose **Rerank now** to update the current order immediately.
- Switch **Abstracts** to **Excerpts** for a locally selected sentence, **Compact list** for shorter rows or **AI summaries** for notes requested this session. Switching modes does not send anything to an AI service.
- Select a paper and expand its points for a ranking explanation. Choose **Read more** for a longer abstract, the title for the arXiv record, **PDF** for the paper or **Copy arXiv link**. Single-letter math variables such as `$B$` appear in italics. More complex equations retain their original TeX.

In the **…** menu, select your name or **Research profile** to review publications, **Refresh and preview** to update them or **Add researcher** to create a separate library. To switch, select a name under **Active researcher** in the profile screen. Each researcher has separate settings, editions, bookmarks, ratings and AI credentials. Only the active library receives morning updates.

## iPhone controls

Tap a paper to read it, then use Back to return to the list. Swipe left to save a paper or right to rate it. Press and hold for more actions. Pull down to refresh.

On both iPhone and iPad, Folio checks for the daily RSS announcement when opened or brought to the foreground after 07:15 local time. If no check has run yet, opening it earlier can fetch the previous edition. There is no scheduled background job.

## iPad controls

Tap a paper to read it beside the list. The sidebar button hides the list for uninterrupted reading and brings it back to switch papers. In a narrow window, tap a title and use Back to return. You can rotate the iPad or widen the window without losing the selection. The same swipe, long-press and pull-to-refresh controls work on iPhone and iPad.

## Mac controls

Drag the divider between the list and selected paper to adjust their widths. Right-click a paper to save or rate it, open the arXiv record or PDF, or copy its link.

The native Mac reader checks for the daily edition at or after 07:15 local time while the window is open and on return. The [standalone Mac app](../docs/standalone-mac.md) offers a background scheduler and KaTeX and keeps a separate library.

## Keyboard shortcuts

| Key | Action |
| --- | --- |
| ⌘1 or ⌘2 | Daily feed or saved papers |
| ⌘3 | Choose a catch-up range |
| ⌘R | Refresh the daily feed or repeat the current catch-up length through today |
| ⌘, | Tune ranking |
| ⌘F or / | Search the current collection |
| J or K | Select next or previous paper |
| A or W | Toggle the full abstract or ranking explanation |
| S | Toggle bookmark |
| I or X | Toggle interesting or less relevant |

Single-key actions apply while browsing the paper list. You can type normally in the search field.

## AI summaries

Open **… → AI summaries** or **Tune ranking → AI summaries**, or choose **Set up AI summaries** below an abstract. Select OpenAI or an OpenAI-compatible HTTPS endpoint. The Mac reader also supports a local Ollama model. Enter your model ID and any required API key, choose the paper text to share and save. **Test connection** uses a short test prompt. Both tests and summaries can incur API charges.

Choose **AI summary** on an individual paper. For hosted requests, review the destination and shared information, then choose **Send and summarize**. Switch between the generated note and the original abstract at any time during the session. PDF mode extracts selected passages on your device and supplies page numbers. Review the referenced pages before relying on the result. If the PDF is unavailable, you can retry with the abstract alone.

The selected provider receives the title, abstract and any selected passages. **Include research context** optionally adds priority topics and matched titles. See [provider setup and privacy](../README.md#optional-ai-summaries). Keys are stored in your device’s Keychain. Use **Remove saved key** before deleting the app if you also want to remove its credential.

## Data and recommendations

The reader uses up to 100 dated works, TF-IDF word and phrase similarity, [recency weighting](../README.md#how-ranking-works) and smaller weights for large collaborations. It also considers explicit topics, followed authors, reference papers and the latest 240 ratings. Scores express relative affinity. The feed excludes papers matched to your publication list. With no ranking preferences, the list follows descending arXiv ID. All three native readers share the scoring code. The Linux and standalone Mac apps use a separate ranking implementation and can produce a different order.

Profile import fetches public data from the selected provider. For Scholar, Folio also looks up the author name on arXiv to match titles to abstracts. arXiv receives the selected subjects, catch-up dates and any requested paper IDs. Network requests are serial and spaced by at least 3.1 seconds. See [arXiv RSS](https://info.arxiv.org/help/rss.html) and the [arXiv API manual](https://info.arxiv.org/help/api/user-manual.html).

Folio keeps a separate folder for each researcher under Application Support. Editing a profile in place retains that library’s topics, references, bookmarks and feedback. Libraries do not sync. See the [privacy policy](../PRIVACY.md) and [support guide](../SUPPORT.md) for data removal and contact options.

## Development checks

From the repository root, run the dependency-free Swift checks on macOS with Xcode selected.

```sh
ios/test.sh
```

The checks use synthetic RSS, Atom and Scholar fixtures and temporary storage. They test profile import, math formatting, stable IDs, UTC date boundaries, pagination, invalid responses, ranking, feedback, paper selection across window sizes, multi-term search, subject and vote filters, local excerpts, archive retention, switching researchers, refresh timing and persistence. A generated PDF and simulated provider replies exercise extraction, context sharing, local model checks and error handling without a paid request.

On iPad, test a mini in portrait and a large iPad in landscape. Select a paper, rotate, hide and restore the sidebar, then narrow the window. Check that the selected paper stays open and that Back shows the list. Test search, rating, removing the selected bookmark and the 14-day calendar preset. Repeat with larger text in dark mode.

For a visual regression check, run the app on a regular iPhone and an iPhone SE with larger text in dark mode. Save and rate the same paper. Check that the score, date and both status icons fit, then open the paper and expand its ranking explanation. In **Catch up**, select 14 and 30 days. Both digits should stay together and **Find papers** should remain visible while you scroll.

For an unsigned build with the full iOS platform and simulator runtime installed, run

```sh
xcodebuild -project ios/Folio.xcodeproj -scheme Folio \
  -destination 'generic/platform=iOS' -derivedDataPath /tmp/Folio-iOS \
  CODE_SIGNING_ALLOWED=NO build
```

When only the SDKs are available, Xcode’s asset compiler can require a missing simulator runtime. The following compile-and-link check omits the app icon and needs no signing. Substitute `iphonesimulator` for `iphoneos` to check the simulator binary. Use the normal project settings for installation.

```sh
xcodebuild -project ios/Folio.xcodeproj -target Folio -sdk iphoneos \
  SYMROOT=/tmp/FolioProducts OBJROOT=/tmp/FolioObjects \
  CODE_SIGNING_ALLOWED=NO EXCLUDED_SOURCE_FILE_NAMES=Assets.xcassets \
  ASSETCATALOG_COMPILER_APPICON_NAME= build
```
