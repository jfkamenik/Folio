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

1. Enter a public Google Scholar URL, an arXiv author URL such as `https://arxiv.org/a/surname_j_1.html` or your full name. Choose **Preview**, check for namesakes and select **Use this profile**. If Scholar declines the request, try the arXiv author page. In the native readers, confirm with **Start** or begin with subjects alone.
2. Select **+** beside **Subjects**, choose the categories you want to download and select **Save subjects**. To filter an existing list, choose a subject. Select the same subject again to clear it.
3. Open **Tune ranking** (the sliders), choose how heavily to weight **Recent work** and add **Priority topics**, **Authors to follow** or **Reference papers**. Separate topics with commas or line breaks. Enter one full author name or one arXiv ID or link per line in the corresponding field.
4. Choose **Apply & rerank**. Select the points on a paper to see how it matches your interests.

To switch researchers, open your name in the desktop sidebar or the **…** menu in the native readers. Each researcher has a separate local library. Use **Add researcher** in the native readers to start a new one. Editing an existing profile keeps its bookmarks and feedback.

## Read and personalize

- **Daily feed** ranks the latest papers by relevance. Scroll for more or use the date menu to revisit up to 45 downloaded editions. Search for words in any order across titles, abstracts, authors, arXiv IDs and categories. For example, `solar wind astro-ph` finds papers containing all three terms. Search and subject filters also work in **Saved** and **Feedback**.
- **Reading modes** include **Abstracts**, **AI summaries**, **Excerpts** and **Compact list**. In Excerpts mode, Folio picks a sentence from the abstract locally. Use **Read more** for a longer abstract. In the native readers, select a row to open the paper. On iPad and native Mac you can read alongside the list.
- **Paper actions** include the title for the arXiv record, **PDF** for the paper and **Copy arXiv link**. The bookmark adds a paper to **Saved** without changing scores. On iPhone and iPad you can also swipe left to save or right to rate.
- **Feedback** shows your past ratings. Filter by **Interesting** or **Less relevant**. Repeat a rating to undo it. Ratings influence the next refresh. Choose **Rerank now** to apply them immediately. Scores compare papers within an edition. A score of 60 does not mean a 60% chance of interest.

With a keyboard, use **⌘1** for Daily feed, **⌘2** for Saved, **⌘3** for Catch up and **⌘,** for Tune ranking. Use **Ctrl** on Linux. See the [native reader](ios/README.md#keyboard-shortcuts), [Linux](linux/README.md#keyboard-shortcuts) and [standalone Mac](docs/standalone-mac.md#keyboard-shortcuts) guides for more shortcuts.

### Daily refresh

Folio uses **07:15 local time** for its morning check of the latest [arXiv announcement](https://info.arxiv.org/help/rss.html). Weekends and holidays can leave an earlier edition on screen.

| Platform | Automatic checks | Refresh now |
| --- | --- | --- |
| iPhone and iPad | On opening or returning to the app after 07:15. | Pull down on the feed. |
| Native Mac | While the reader is open and on return. | **⌘R** |
| Linux | On startup. To run after quitting, install Folio and choose **☰ → Enable daily refresh at 07:15**. | **Ctrl+R** |
| Standalone Mac | On startup. To run after quitting, choose **Folio → Enable Daily Refresh at 07:15**. | **⌘R** |

### Catch up

Open **Catch up**, set a range of **1–30 days** and select **Find papers**. The first search defaults to seven days. Folio searches arXiv even for days your device was offline, counts cross-listed papers once and ranks the entire range together.

The daily feed uses **announcement dates**. Catch up uses [original submission dates](https://info.arxiv.org/help/api/user-manual.html), including today in UTC. A three-day search on May 7 covers May 5 through May 7. A paper announced today may have been submitted earlier, and some recent submissions may still be awaiting announcement.

Large searches can take minutes. Keep the app open or choose **Cancel**. To revisit the last search offline, choose **Catch up → Open last search**. Select the date range to change it. Changing subjects clears that search and keeps your bookmarks and feedback.

## Optional AI summaries

AI is off by default. Folio requests a summary only when you choose one for a paper. It asks for the main finding, approach, caveat and, with research context enabled, a possible connection to your work.

1. Choose **AI summaries** in the **…** menu or desktop sidebar. You can also open **Tune ranking** to find AI settings.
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

The Python reader can match a public Scholar profile to [INSPIRE](https://inspirehep.net/) using names and publication titles, or enrich titles from arXiv. It checks for updated publications weekly and keeps the previous list if the update fails or is substantially less complete. In the native readers, open your name in the **…** menu and choose **Refresh and preview** to update your publications.

[IArxiv](https://ai-sunrise.com/projects/iarxiv/) describes topic models and learning from readership. [ArXivDigest](https://arxiv.org/abs/2009.11576) motivated showing why papers match. A local [ranking experiment](test_ranking.py) hid later small-team works and measured how highly they ranked against 185 daily papers. Five overlapping time splits yielded mean average precision of 0.656 with two-year weighting and 0.657 without age decay. Authorship is a proxy for interest. This experiment provides no evidence of an advantage over IArxiv.

</details>

## Build from source

Follow the build and test instructions for [iPhone, iPad and native Mac](ios/README.md#run-from-source), [Linux](linux/README.md#build-from-source) or [standalone Mac](docs/standalone-mac.md#build-from-source).

Folio is an independent reader that uses arXiv metadata. See [Support](SUPPORT.md) for troubleshooting and the [native reader privacy policy](PRIVACY.md) for data handling on iPhone, iPad and native Mac.

## License

Folio is available under the [MIT License](LICENSE). Linux and standalone Mac also bundle KaTeX 0.19.1 under its [own MIT license](ui/katex/LICENSE).
