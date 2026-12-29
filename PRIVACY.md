# Folio privacy policy

This policy covers the **1.3 native readers for iPhone, iPad and macOS** in the [Folio Xcode project](ios). For storage, provider settings and data removal in the other versions, see the [Linux guide](linux/README.md#ai-summaries), [standalone macOS guide](docs/standalone-mac.md#ai-summaries) and [support guide](SUPPORT.md#remove-local-data).

## What stays on the device

You can read and rank papers without a Folio account. The app stores your selected subjects, imported publications, preferences, references, votes, bookmarks and downloaded editions in its local container. It ranks papers on the device. Folio has no analytics or advertising SDK, no tracking, no developer-operated account server and no built-in library sync. Your device backup settings may include local app data.

## Requests to other services

- **Feeds and papers.** The app contacts [arXiv](https://arxiv.org/) for the subjects you choose. Catch-up requests include a date range. Looking up papers or downloading a PDF sends the paper identifiers. The app checks for new editions when opened or active. The native Mac reader also checks while open.
- **Optional publication import.** Entering a name or arXiv author link and choosing **Preview** sends the name or author identifier to arXiv. For a Google Scholar link the app requests the public profile from [Google](https://policies.google.com/privacy) using its identifier and searches arXiv for the author’s name to match publications. Canceling the preview discards the proposed import but cannot undo those requests.
- **Optional AI summaries.** AI is off by default. Saving a configuration stores the key separately in the operating system’s Keychain for that endpoint. A connection test sends a short test prompt. When you confirm a hosted summary, the selected provider receives your model choice, the paper title and abstract, any enabled PDF excerpts, and the credential required to authorize the request. Enabling research context also sends priority topics and matching publication titles. The full library and vote history stay on your device. Generated summaries stay in memory until cleared or the app quits.
- **Local models.** In the native Mac reader you can choose a local Ollama model. Folio sends model requests to the loopback address on your Mac. PDF mode still downloads the paper from arXiv. Check the configuration of any service you run.
- **Web links.** Opening a link takes you to the linked service. Sharing a paper uses the destination you choose in the system share sheet.

A network service can see your IP address and the requested information. Each service controls its own logs, retention and deletion. Check the policies of [arXiv](https://info.arxiv.org/help/policies/privacy_policy.html), [OpenAI](https://openai.com/policies/privacy-policy/) or your chosen endpoint before using it. Avoid sending confidential material. Folio does not sell personal information.

## Your choices

In the **…** menu, select your name to remove an imported profile, or choose **Tune ranking** to edit your interests. Choose **Add researcher** for a separate local library. Removing the profile keeps saved papers and feedback. Select a bookmark or rating again to remove it. In **AI summaries**, turn off research context or choose **Off** to stop using the provider. Use **Remove saved key** for each researcher and configured endpoint before deleting the app, since Keychain items can outlast the installation.

Deleting the app on iPhone or iPad removes its local container. On macOS, quit the native reader before removing data from its app container. See [Folio support](SUPPORT.md) for the location and contact options. For a copy or deletion of records held by a service you used, contact that service directly.

## Contact

For privacy questions, [contact the Folio maintainer](https://github.com/jfkamenik/Folio/issues/new). GitHub issues are public. Keep personal information, credentials, papers under embargo and library files out of reports.
