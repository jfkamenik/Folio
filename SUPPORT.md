# Folio support

For help with Folio on iPhone, iPad, Linux or macOS, [look up an existing issue](https://github.com/jfkamenik/Folio/issues) or [open a support request](https://github.com/jfkamenik/Folio/issues/new). The maintainer is [Jernej F. Kamenik](https://github.com/jfkamenik).

Include your device, operating system, Folio version, steps to reproduce and the error message. On macOS, say whether you used the installer or built the native reader in Xcode. **Issues are public.** Remove private details, API keys and library data from reports and screenshots.

## Getting started

| Version | First launch | Guide |
| --- | --- | --- |
| iPhone, iPad and native Mac | Choose **Subjects**, select categories, return to setup and choose **Start**. Add an optional profile and topics in **Tune feed**. | [Native reader](ios/README.md) |
| Linux | Enter a profile or name, choose **Preview**, check publications and select **Use this profile**. Change subjects with **+**. | [Linux](linux/README.md) |
| Standalone Mac installer | Enter a profile or name, choose **Preview** and confirm with **Use this profile**. Change subjects with **+**. | [Standalone Mac](docs/standalone-mac.md) |

## Feed and ranking

- **Empty or stale feed.** Clear any search or subject filter. Check the connection and selected categories. Pull down to refresh on iPhone or iPad, press **Ctrl+R** on Linux or **⌘R** on macOS. Some dates have no announcements. Try **Catch up** for seven days to search by submission date.
- **No morning update.** Check [when your version refreshes](README.md#daily-refresh). On iPhone and iPad, open Folio after 07:15 local time. The native Mac reader checks while open or on return. Linux and standalone Mac can refresh after quitting if you enable the schedule. The Linux timer requires installation.
- **Profile unavailable or incorrect.** Try an arXiv author URL or full name if a public Google Scholar profile fails. Check the preview for namesakes. The native readers can also start with subjects alone.
- **Missing topic or author.** Check that you follow the relevant arXiv subjects. Topics and authors influence the order within those subjects. Add one or two representative papers to help Folio recognize related work.
- **Rating had no immediate effect.** Choose **Apply feedback now** in the native readers or **Rerank now** on Linux and standalone Mac. Bookmarks alone do not change scores.
- **Missing paper list on iPad.** Tap the sidebar button to bring back the list. In a narrow window, use Back. Saved papers and feedback are above the list. On iPhone, open **Library**.

## Installation and AI summaries

- **Linux package warning about `_apt`.** Follow the [package check and install steps](linux/README.md#ubuntu-and-debian-package). They let APT read a verified copy without changing your home folder permissions.
- **macOS blocks the installer.** Review the [standalone installer details and checksum](docs/standalone-mac.md#install-or-update) before deciding whether to open it.
- **AI error.** Check the endpoint, model, key permissions and provider limits. On Linux, check that the desktop keyring is available. If PDF extraction fails, choose **Try abstract only**. AI is optional. [Connection tests and summaries](README.md#optional-ai-summaries) may incur provider charges.

## Moving between devices or versions

Libraries do not sync. Each installation keeps its own data, including the two different macOS apps. Keep your previous installation and library if you still need them. Linux and standalone Mac keep separate profiles for different researchers. Replacing the profile in a native reader keeps that device’s topics, references, bookmarks and feedback.

## Remove local data

To remove stored credentials, first choose **Remove saved key** in AI settings for each configured provider and endpoint. Choosing **Off** keeps the key. Back up anything you want to keep before resetting the library. Resetting removes local publications, editions, feedback and bookmarks.

- **iPhone and iPad** — Delete the app to remove its local container.
- **Native Mac** — Quit the reader. In Finder choose **Go → Go to Folder** and open `~/Library/Containers/org.folio.arxiv-reader.native/Data/Library/Application Support/` for the default build. If you changed the app’s bundle identifier in Xcode, use that identifier in the path. Move only Folio’s `library.json`, `daily.json` and `history.json` to the Trash.
- **Linux** — Disable the [daily timer](linux/README.md#data-maintenance-and-tests), quit Folio and wait for any active refresh to finish. The data folder is `$XDG_DATA_HOME/folio`, normally `~/.local/share/folio`. Uninstalling the app leaves this folder in place.
- **Standalone Mac** — Disable [daily refresh](docs/standalone-mac.md#schedule-and-local-files), quit Folio and wait for any active refresh to finish. The data folder is `~/Library/Application Support/Folio/`. Removing the app leaves this folder in place.

On Linux and standalone Mac, confirm the data folder contains Folio’s `library.sqlite` before moving the folder to the Trash. This removes data for **all researchers** in that installation.

[All versions](README.md) · [Native reader privacy policy](PRIVACY.md)
