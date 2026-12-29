# Folio

**A personalized arXiv reader for macOS, Linux, iPhone and iPad.** Follow subjects, catch up after a few days away and see why a paper matches your work. Folio ranks papers on your device using your recent publications, current interests and feedback. Reading and ranking are free and require no Folio account or API key.

[Get Folio](#get-folio) · [First feed](#set-up-your-feed) · [Catch up](#catch-up) · [AI summaries](#optional-ai-summaries) · [Support](SUPPORT.md)

<p>
  <img src="https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/Folio-preview.png" alt="Desktop feed with ranked papers, subject filters and abstract previews" width="71%">
  <img src="https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/Feed.png" alt="Ranked papers in the iPhone feed" width="24%">
</p>

*Example feeds with fictional researchers and simulated papers.* View full size on [macOS][mac-preview], [Linux][linux-preview] or [iPhone][phone-preview].

[mac-preview]: https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/Folio-preview.png
[linux-preview]: https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/linux/Feed.png
[phone-preview]: https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/ios/Screenshots/Feed.png

## Get Folio

| Platform | How to get it | Guide |
| --- | --- | --- |
| iPhone · iOS 17+ | Build the native reader from [source][source] with Xcode 16+ on a Mac. | [Setup](ios/README.md#run-from-source) · [iPhone gestures](ios/README.md#iphone-controls) |
| iPad · iPadOS 17+ | Build from the same [source][source]. Read beside the list or hide it for a wider page. | [Setup](ios/README.md#run-from-source) · [iPad controls](ios/README.md#ipad-controls) |
| Linux · Ubuntu 24.04 or compatible | Download the [1.2.1 Debian package][deb] or [portable archive][tar]. | [Verify and install](linux/README.md#install) |
| macOS 14+ · standalone | Download the [1.2 universal installer][pkg] for Apple silicon or Intel. Requires Python 3.9+. | [Requirements, checksum and installation](docs/standalone-mac.md) |
| macOS 14+ · native | Build the SwiftUI reader from [source][source] with Xcode 16+. No Python required. | [Setup](ios/README.md#run-from-source) · [Mac controls](ios/README.md#mac-controls) |

The native iPhone, iPad and Mac readers are available from source in one [Xcode project](ios/Folio.xcodeproj). The standalone Mac and Linux apps share the desktop interface and offer an optional morning schedule. **Libraries stay on each device.** The two Mac versions also keep separate libraries.

[source]: https://github.com/jfkamenik/Folio/archive/refs/heads/main.zip
[deb]: https://github.com/jfkamenik/Folio/releases/download/v1.2.1/Folio-1.2.1-linux_all.deb
[tar]: https://github.com/jfkamenik/Folio/releases/download/v1.2.1/Folio-1.2.1-linux.tar.gz
[pkg]: https://github.com/jfkamenik/Folio/releases/download/v1.2/Folio-1.2-macOS-universal.pkg

## Set up your feed

**Subjects determine which papers arrive.** Your profile, topics, followed authors, reference papers and ratings influence their order. For example, to follow a new interest in gravitational waves, add the relevant arXiv categories, enter a phrase such as *pulsar timing arrays* and add a representative paper.

| Step | iPhone, iPad and native Mac | Linux and standalone Mac |
| --- | --- | --- |
| Start | Choose **Subjects**, select categories and choose **Start**. A profile is optional. | Enter a profile or name, choose **Preview**, check the publications and select **Use this profile**. |
| Review publications | Choose **Preview publications**, uncheck unrelated works and select **Use profile**. | Select your name to review, refresh or switch profiles. Each researcher has a separate library. |
| Change subjects | Open **Tune feed → Subjects**. | Select **+** beside **Subjects**, then **Save subjects**. |
| Set priorities | Open **Tune feed** with the sliders, add interests and up to 20 reference papers, then **Apply**. | Open **Tune ranking**, add interests and up to 15 reference papers, then **Apply & rerank**. |

For a profile, use a public Google Scholar URL, an arXiv author URL such as `https://arxiv.org/a/surname_j_1.html` or your full name. Check the preview for namesakes. If Scholar declines the request, try the arXiv author page. Separate topics with commas. Enter one full name per line under authors and one arXiv ID or link per line under reference papers.

## Read and personalize

Scroll for more papers, search across the feed or filter by subject. Select a paper’s **points** to see why it ranked where it did. Scores compare papers within an edition. A score of 60 does not mean a 60% chance of interest.

- **iPhone** — Tap a paper to read its abstract, open the PDF or share the link. Swipe left on a paper to save it or right to rate it. Open **Library** for saved papers and feedback.
- **iPad and native Mac** — Select a paper to read it beside the list. Switch between **Feed**, **Saved** and **Feedback** above the list. On iPad, hide the sidebar for a wider view or use Back in a narrow window. Swipe to save or rate on iPad, or right-click on Mac.
- **Linux and standalone Mac** — Choose **Read more** for the full abstract, the title for the arXiv record or **PDF** for the paper. **Excerpts** shows a matching sentence offline. Use the date menu to revisit up to 45 daily editions.

Mark papers **Interesting** or **Less relevant** to influence future rankings. Repeat a rating to undo it. To reorder the current feed immediately, choose **Apply feedback now** in the native readers or **Rerank now** in the desktop interface. Bookmarks keep papers in **Saved** without changing scores.

Keyboard shortcuts are listed in the [Linux](linux/README.md#keyboard-shortcuts), [standalone Mac](docs/standalone-mac.md#keyboard-shortcuts), [native Mac](ios/README.md#mac-controls) and [iPad](ios/README.md#ipad-controls) guides.

### Daily refresh

Folio uses **07:15 local time** for its morning check of the latest [arXiv announcement](https://info.arxiv.org/help/rss.html). Weekends and holidays can leave an earlier edition on screen.

| Platform | Automatic checks | Refresh now |
| --- | --- | --- |
| iPhone and iPad | On opening or returning to the app after 07:15. | Pull down on the feed. |
| Native Mac | While the reader is open and on return. | **⌘R** |
| Linux | On startup. To run after quitting, install Folio and choose **☰ → Enable daily refresh at 07:15**. | **Ctrl+R** |
| Standalone Mac | On startup. To run after quitting, choose **Folio → Enable Daily Refresh at 07:15**. | **⌘R** |

### Catch up

Open **Catch up** (the calendar in the native readers), set a range of **1–30 days** and select **Find papers**. The first search defaults to seven days. Folio searches arXiv even for days your device was offline, counts cross-listed papers once and ranks the entire range together.

The daily feed uses **announcement dates**. Catch up uses [original submission dates](https://info.arxiv.org/help/api/user-manual.html), including today in UTC. A three-day search on May 7 covers May 5 through May 7. A paper announced today may have been submitted earlier, and some recent submissions may still be awaiting announcement.

Large searches can take minutes. Keep the app open or choose **Cancel**. To revisit the last search offline, use the **Daily / Catch up** switch in the native readers or **Open last search** in the desktop dialog. Changing subjects clears that search and keeps your bookmarks and feedback.

## Optional AI summaries

AI is off by default. Folio requests a summary only when you choose one for a paper. It asks for the main finding, approach, caveat and, with research context enabled, a possible connection to your work.

1. Open **Tune feed → AI summaries** on iPhone, iPad or native Mac. On Linux and standalone Mac, choose **AI summaries** in the sidebar.
2. Select a provider and model. **Test connection** sends a short test prompt without research details. Hosted providers may charge for tests and summaries.
3. Choose whether to include PDF excerpts and research context, then **Save**.
4. Choose **AI summary** on a paper. For hosted requests in the native readers, review the destination and choose **Send and summarize**. Check claims and page references against the original paper.

| Provider | Setup |
| --- | --- |
| OpenAI | Enter a personal [API key](https://platform.openai.com/api-keys) and a model ID available to your API account. |
| OpenAI compatible | Enter the full HTTPS Chat Completions URL, such as `https://example.org/v1/chat/completions`, the model ID and a key if required. Linux and both Mac versions also allow HTTP on `127.0.0.1`. |
| Ollama · Linux and macOS | Start [Ollama](https://docs.ollama.com/quickstart) with a downloaded text model. Choose **Scan models** and select a local model. |

**What gets shared.** The provider receives the title and abstract. With PDF excerpts enabled, Folio downloads the paper from arXiv and extracts text on your device. It sends selected passages from the first 100 pages, up to 24,000 characters (8,000 for Ollama). If extraction fails, choose **Try abstract only**. Research context optionally adds up to 12 priority topics and three matched publication titles. Your full library and votes stay local. Check the provider’s retention policy before sending text.

**Keys and summaries.** Folio stores credentials in the system Keychain on Apple devices or the desktop keyring on Linux. Choosing **Off** preserves the key. Use **Remove saved key** to delete it. Generated summaries stay in memory during the session. Switch between the abstract and summary to compare them, or choose **Clear summary** to discard one.

## How ranking works

Folio compares titles and abstracts using TF-IDF weights for words and two-word phrases, with extra weight on titles. It uses up to 100 dated publications, reduces the influence of large collaborations and excludes papers matched to your publication list. Your latest 240 ratings can raise or lower the rank of similar papers.

The default publication half-life is **two years**. Shorten it to emphasize a recent change in direction or lengthen it to give older work more weight. A smaller part of the score decays more slowly, so older interests still contribute.

<details>
<summary>Scoring details and evaluation</summary>

For a publication of age <em>t</em> and a chosen half-life <em>h</em>, the age weight is 0.82 × 2<sup>−t/h</sup> + 0.18 × 2<sup>−t/(4h)</sup>. The native readers share a Swift implementation. With no preferences, they order papers by descending arXiv ID. Linux and standalone Mac share a Python implementation that also considers subjects and repeated coauthors. The two implementations can produce different orders.

The Python reader can match a public Scholar profile to [INSPIRE](https://inspirehep.net/) using names and publication titles, or enrich titles from arXiv. It checks for updated publications weekly and keeps the previous list if the update fails or is substantially less complete. In the native readers, refresh publications manually in **Tune feed**.

[IArxiv](https://ai-sunrise.com/projects/iarxiv/) describes topic models and learning from readership. [ArXivDigest](https://arxiv.org/abs/2009.11576) motivated showing why papers match. A local [ranking experiment](test_ranking.py) hid later small-team works and measured how highly they ranked against 185 daily papers. Five overlapping time splits yielded mean average precision of 0.656 with two-year weighting and 0.657 without age decay. Authorship is a proxy for interest. This experiment provides no evidence of an advantage over IArxiv.

</details>

## Build from source

Follow the build and test instructions for [iPhone, iPad and native Mac](ios/README.md#run-from-source), [Linux](linux/README.md#build-from-source) or [standalone Mac](docs/standalone-mac.md#build-from-source).

Folio is an independent reader that uses arXiv metadata. See [Support](SUPPORT.md) for troubleshooting and the [native reader privacy policy](PRIVACY.md) for data handling on iPhone, iPad and native Mac.

## License

Folio is available under the [MIT License](LICENSE). Linux and standalone Mac also bundle KaTeX 0.19.1 under its [own MIT license](ui/katex/LICENSE).
