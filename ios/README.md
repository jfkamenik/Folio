# Folio for iPhone

A standalone SwiftUI reader for **iOS 17 or later**. The phone downloads public arXiv metadata, ranks it locally and keeps the latest daily feed, the last catch-up and your library available offline. It works independently of the Mac app. No Python, server or API key is required for reading and ranking.

<p>
  <img src="Screenshots/Feed.png" alt="Ranked feed on iPhone 16" width="29%">
  <img src="Screenshots/Explanation.png" alt="Paper abstract with the recommendation expanded" width="29%">
  <img src="Screenshots/CatchUp.png" alt="Choosing 14 days in dark mode with larger text on iPhone SE" width="35%">
</p>

*iOS 18.3.1 Simulator with a fictional researcher and simulated papers.*

## Run from source

This is an Xcode project. An App Store or TestFlight download is not available.

1. Clone the [repository](https://github.com/jfkamenik/Folio) or unzip the [current source](https://github.com/jfkamenik/Folio/archive/refs/heads/main.zip) for AI summaries. The [1.1 source](https://github.com/jfkamenik/Folio/archive/refs/tags/v1.1.zip) predates this feature. On a Mac with Xcode 16 or newer and the iOS platform installed, open [Folio.xcodeproj](Folio.xcodeproj) in the `ios` folder.
2. Select the **Folio** scheme. To try it locally, choose an installed iPhone simulator and press **⌘R**. If Xcode has no simulator devices, install an iOS runtime in Xcode Settings or run `xcodebuild -downloadPlatform iOS`. Check the result with `xcrun simctl list runtimes`.
3. To run on your iPhone, select the **Folio** target under **Signing & Capabilities**. Choose your own development team and a unique bundle identifier. Connect your iPhone, select it as the destination and press **⌘R**. Follow Xcode’s prompts for device trust and Developer Mode. The repository contains no team identity, credentials or signing profiles.

## Read and personalize

- **Start with subjects** or paste a public Google Scholar URL, arXiv author URL or full name. Tap **Preview publications**, uncheck unrelated records and choose **Use profile**. An arXiv author page helps distinguish namesakes. If Scholar declines a request, try the other options. Check the suggested subjects before starting.
- **Feed** scrolls continuously. Search titles, authors, IDs and abstracts, or filter by subject. Tap a paper to read its abstract, inspect ranking reasons, open the arXiv page or PDF, or share its link. Single-letter math variables such as `$B$` appear in italics. More complex equations retain their original TeX.
- **Catch up** downloads public papers originally submitted to your subjects over 1–30 UTC calendar dates, including today. For example, on March 1 in a leap year, three days starts on February 28. arXiv may announce papers after their submission date. Keep the app open during a large request. Canceling or an incomplete download leaves the previous edition intact. Use the **Daily** and **Catch up** switch to go back and forth.
- **Refresh** by pulling down on either list. Folio checks for the daily RSS announcement when opened or brought to the foreground after 07:15 local time. If no check has run yet, opening it earlier can fetch the previous edition. There is no scheduled background job on iPhone.
- **Tune feed** with the sliders button. Adjust the publication half-life, enter comma-separated topics, list followed authors by full name or add up to 20 reference arXiv IDs or links, one per line. Tap **Apply**. Revisit this screen to refresh the profile. Changing subjects starts a new daily feed and clears the displayed catch-up.
- **Save** with a left swipe. Swipe right to rate a paper, or use the controls in its detail view. Repeat a rating to undo it. **Library** separates saved papers from feedback. Only ratings influence future rankings. Tap **Apply feedback now** to reorder the current feed immediately.

## AI summaries

Open **Tune feed → AI summaries** or tap **Set up AI summaries** below an abstract. Select OpenAI or an OpenAI-compatible HTTPS endpoint. Enter your model ID and API key, choose the paper text to share and save. **Test connection** uses a short test prompt. Both tests and summaries can incur API charges.

Tap **AI summary** on an individual paper. Switch between the generated note and the original abstract at any time during the session. PDF mode extracts selected passages on the phone and supplies page numbers. Review the referenced pages before relying on the result. If the PDF is unavailable, you can retry with the abstract alone.

The selected provider receives the title, abstract and any selected passages. **Include research context** optionally adds priority topics and matched titles. See [provider setup and privacy](../README.md#optional-ai-summaries). Keys are stored in the phone’s Keychain. Use **Remove saved key** before deleting the app if you also want to remove its credential.

## Data and recommendations

The reader uses up to 100 dated works, TF-IDF word and phrase similarity, the Mac app’s two-component age decay and smaller weights for large collaborations. It also considers explicit topics, followed authors, reference papers and the latest 240 ratings. Scores express relative affinity. The feed excludes papers matched to your publication list. With no ranking preferences, the list follows descending arXiv ID. The iPhone and Mac scoring implementations differ and can produce different orders.

Profile import fetches public data from the selected provider. For Scholar, Folio also looks up the author name on arXiv to match titles to abstracts. arXiv receives the selected subjects, catch-up dates and any requested paper IDs. Network requests are serial and spaced by at least 3.1 seconds. See [arXiv RSS](https://info.arxiv.org/help/rss.html) and the [arXiv API manual](https://info.arxiv.org/help/api/user-manual.html).

The app stores one local library under Application Support. Replacing the profile retains this phone’s topics, references, bookmarks and feedback. There is no Mac sync. Deleting the app removes its local library.

## Development checks

From the repository root, run the dependency-free Swift checks on macOS with Xcode selected.

```sh
ios/test.sh
```

The checks use synthetic RSS, Atom and Scholar fixtures and temporary storage. They test profile import, math formatting, stable IDs, UTC date boundaries, pagination, invalid responses, ranking, feedback, refresh timing and persistence. A generated PDF and simulated provider replies exercise extraction, context sharing, local model checks and error handling without a paid request.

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
