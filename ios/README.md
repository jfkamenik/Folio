# Native Folio for iPhone, iPad and Mac

One SwiftUI project builds a reader for **iOS 17**, **iPadOS 17** and **macOS 14** or later. Each device downloads public arXiv metadata, ranks it locally and keeps the latest daily feed, the last catch-up and your library available offline. Reading and ranking work without Python, a Folio account or an API key.

[Run from source](#run-from-source) · [First feed](#set-up-your-feed) · [iPhone](#iphone-controls) · [iPad](#ipad-controls) · [Mac](#mac-controls) · [Support](../SUPPORT.md)

<p>
  <img src="https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/Feed.png" alt="Ranked feed on iPhone 16" width="29%">
  <img src="https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/Explanation.png" alt="Paper abstract with the recommendation expanded" width="29%">
  <img src="https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/CatchUp.png" alt="Choosing 14 days in dark mode with larger text on iPhone SE" width="35%">
</p>

Open full size — [Ranked feed](https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/Feed.png) · [Ranking explanation](https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/Explanation.png) · [Catch up](https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/CatchUp.png)

*The iPhone previews use fictional researchers and simulated papers.*

## Run from source

1. Clone the [repository](https://github.com/jfkamenik/Folio) or unzip the [current source](https://github.com/jfkamenik/Folio/archive/refs/heads/main.zip). On a Mac with Xcode 16 or newer, open [Folio.xcodeproj](Folio.xcodeproj) in the `ios` folder.
2. Select the **Folio** scheme. For the native Mac reader, choose **My Mac** and use **Sign to Run Locally** if prompted. For iPhone or iPad, choose a simulator for that device. Press **⌘R**. If Xcode has no simulator devices, install an iOS runtime in Xcode Settings or run `xcodebuild -downloadPlatform iOS`. Check the result with `xcrun simctl list runtimes`.
3. To run on your iPhone or iPad, select the **Folio** target under **Signing & Capabilities**. Choose your own development team and a unique bundle identifier. Connect your device, select it as the destination and press **⌘R**. Follow Xcode’s prompts for device trust and Developer Mode. The repository contains no team identity, credentials or signing profiles.

## Set up your feed

Choose **Subjects**, select one or more categories, return to setup and choose **Start**. To personalize the order, add topics, reference papers or a publication profile during setup or later in **Tune feed**.

To import publications, paste a public Google Scholar URL, arXiv author URL or full name. Choose **Preview publications**, uncheck unrelated records and choose **Use profile**. An arXiv author page helps distinguish namesakes. If Scholar declines a request, try the other options. Review the suggested subjects before starting.

## iPhone controls

Tap a paper in **Feed** to read it, then use Back to return to the list. Tap **All subjects** to filter by category. Open **Library** to switch between **Saved** and **Feedback**. The calendar opens **Catch up**, and the sliders open **Tune feed**.

Swipe left to save a paper, swipe right to rate it or pull down on the feed to refresh.

## iPad controls

Use **Feed**, **Saved** and **Feedback** above the list. Tap a paper to read its abstract alongside the list. Tap its points to see the ranking explanation. The sidebar button hides the list for uninterrupted reading and brings it back when you want to switch papers.

- Swipe left to save a paper, swipe right to rate it or pull down on the feed to refresh.
- In a narrow window, the list and paper use the same space. Tap a title to read and use Back to return. You can rotate the iPad or widen the window without losing the selected paper.
- Use the search field to filter the current collection. In **Feed**, choose **All subjects** to filter by category. The calendar opens **Catch up**, and the sliders open **Tune feed**.
- With a keyboard attached, use **⌘R** to refresh the current edition and **⌘,** to tune your feed.

## Mac controls

The Mac window shows the list and selected paper side by side. Drag the divider to adjust their widths. Switch between **Feed**, **Saved** and **Feedback** above the list. Use **⌘F** to search, **⌘R** to refresh the selected edition and **⌘,** to tune your feed. The calendar opens **Catch up**. Right-click a paper to save or rate it.

The Mac reader checks for the daily edition at or after 07:15 local time while the window is open and on return. It does not install a login item or a scheduled background job. The [standalone Mac app](../docs/standalone-mac.md) uses a separate database and includes additional desktop features such as the background scheduler and KaTeX. The two apps do not migrate data between them.

## Read and personalize

- **Feed** scrolls continuously. Search titles, authors, IDs and abstracts, or filter by subject. Select a paper to read its abstract, inspect ranking reasons, open the arXiv page or PDF, or share its link. Single-letter math variables such as `$B$` appear in italics. More complex equations retain their original TeX.
- **Daily refresh on iPhone and iPad** runs when you open or return to Folio after 07:15 local time. If no check has run yet, opening it earlier can fetch the previous edition. There is no scheduled background job.
- **Catch up** downloads public papers originally submitted to your subjects over 1–30 UTC calendar dates, including today. arXiv may announce papers after their submission date. Keep the app open during a large request. Canceling or an incomplete download leaves the previous edition intact. Use the **Daily** and **Catch up** switch to go back and forth.
- **Tune feed** lets you adjust the publication half-life, enter comma-separated topics, list followed authors by full name or add up to 20 reference arXiv IDs or links, one per line. Choose **Apply**. Use **Refresh and preview** to update your publications. Changing subjects starts a new daily feed and clears the displayed catch-up.
- **Bookmarks and ratings** are also available in the paper view on every device. Only ratings influence future rankings. Repeat a rating to undo it. Choose **Apply feedback now** to reorder the current feed immediately.

## AI summaries

Open **Tune feed → AI summaries** or choose **Set up AI summaries** below an abstract. Select OpenAI or an OpenAI-compatible HTTPS endpoint. The Mac reader also supports a local Ollama model. Enter your model ID and any required API key, choose the paper text to share and save. **Test connection** uses a short test prompt. Both tests and summaries can incur API charges.

Choose **AI summary** on an individual paper. For hosted requests, review the destination and shared information, then choose **Send and summarize**. Switch between the generated note and the original abstract at any time during the session. PDF mode extracts selected passages on your device and supplies page numbers. Review the referenced pages before relying on the result. If the PDF is unavailable, you can retry with the abstract alone.

The selected provider receives the title, abstract and any selected passages. **Include research context** optionally adds priority topics and matched titles. See [provider setup and privacy](../README.md#optional-ai-summaries). Keys are stored in your device’s Keychain. Use **Remove saved key** before deleting the app if you also want to remove its credential.

## Data and recommendations

The reader uses up to 100 dated works, TF-IDF word and phrase similarity, [recency weighting](../README.md#how-ranking-works) and smaller weights for large collaborations. It also considers explicit topics, followed authors, reference papers and the latest 240 ratings. Scores express relative affinity. The feed excludes papers matched to your publication list. With no ranking preferences, the list follows descending arXiv ID. All three native readers share the scoring code. The Linux and standalone Mac apps use a separate ranking implementation and can produce a different order.

Profile import fetches public data from the selected provider. For Scholar, Folio also looks up the author name on arXiv to match titles to abstracts. arXiv receives the selected subjects, catch-up dates and any requested paper IDs. Network requests are serial and spaced by at least 3.1 seconds. See [arXiv RSS](https://info.arxiv.org/help/rss.html) and the [arXiv API manual](https://info.arxiv.org/help/api/user-manual.html).

The app stores one local library under Application Support. Replacing the profile retains this device’s topics, references, bookmarks and feedback. Libraries do not sync. See the [privacy policy](../PRIVACY.md) and [support guide](../SUPPORT.md) for data removal and contact options.

## Development checks

From the repository root, run the dependency-free Swift checks on macOS with Xcode selected.

```sh
ios/test.sh
```

The checks use synthetic RSS, Atom and Scholar fixtures and temporary storage. They test profile import, math formatting, stable IDs, UTC date boundaries, pagination, invalid responses, ranking, feedback, paper selection across window sizes, refresh timing and persistence. A generated PDF and simulated provider replies exercise extraction, context sharing, local model checks and error handling without a paid request.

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
