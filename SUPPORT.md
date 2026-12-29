# Folio support

For help with Folio on iPhone, iPad or Mac, [open a support request](https://github.com/jfkamenik/Folio/issues/new) or [look up an existing issue](https://github.com/jfkamenik/Folio/issues). The maintainer is [Jernej F. Kamenik](https://github.com/jfkamenik). Include the platform, OS version, Folio version, steps to reproduce and the error message. Issues are public. Please remove private details, API keys and library data.

## Getting started

Choose **Subjects**, select one or more arXiv categories, return to setup and choose **Start**. A profile is optional. Add topics in **Tune feed** to personalize the order. The [reader guide](ios/README.md) covers search, bookmarks, catch-up, feedback and AI settings.

- **Empty or stale feed.** Check your connection and selected categories. arXiv may have no announcements for a date. Try **Catch up** for seven days. Pull down to refresh on iPhone or iPad, or press **⌘R** on Mac.
- **Profile unavailable.** Public sites may restrict access. Try an arXiv author link, a full name or subjects and topics alone. Review suggested publications for namesakes.
- **AI error.** Check the endpoint, model, key permissions and provider limits. Try the abstract alone for an inaccessible PDF. AI is optional and a connection test may incur a charge from the configured provider.
- **iPad navigation.** Tap the sidebar button to bring back the paper list. In a narrow window, use Back. Saved papers and feedback are above the list.
- **Moving between apps.** Each Mac, iPhone and iPad keeps its own library. The standalone Mac installer and native Mac reader also keep separate libraries. They do not sync. Keep the older installation and its data if you still need them.
- **Removing local data.** Remove saved provider keys from AI settings first. On iPhone or iPad, delete the app. On Mac, quit the native reader. In Finder choose **Go → Go to Folder** and open `~/Library/Containers/org.folio.arxiv-reader.native/Data/Library/Application Support/` for the default native build. If you changed the app’s bundle identifier in Xcode, use that identifier in the path. Move only Folio’s `library.json`, `daily.json` and `history.json` to the Trash to reset the library. This removes settings, publications, feedback and bookmarks.

[Privacy policy](PRIVACY.md) · [Standalone Mac guide](README.md) · [Linux guide](linux/README.md)
