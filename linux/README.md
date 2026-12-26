# Folio for Linux

Folio opens in a native GTK window and uses WebKitGTK for the reader. Linux and Mac share the interface, math typesetting, Python ranking engine, SQLite library format and arXiv requests. The Linux app keeps its own library on this computer.

![Folio on Ubuntu with a fictional researcher and simulated papers](Feed.png)

## Install

The Linux preview targets **Ubuntu 24.04** and compatible desktops with Python 3.9+, GTK 3 and WebKitGTK 4.1 (WebKit 2.40 or newer). The package uses the system Python and native libraries, so the same files work on arm64 and x86-64. Choose one installation method. Close Folio before updating and use the same method for subsequent installs.

To get a prebuilt preview, sign in to GitHub and open [Linux desktop builds](https://github.com/jfkamenik/Folio/actions/workflows/linux.yml). Choose the most recent successful push to `main` and download **Folio-Linux** under **Artifacts**. Unzip it to find both packages and their SHA-256 files. Previews expire after 30 days. You can also build from the public source below.

### Ubuntu and Debian package

In the directory containing the preview and its checksum, run

```sh
sha256sum -c Folio-1.2-linux-preview_all.deb.sha256
sudo apt install ./Folio-1.2-linux-preview_all.deb
folio-arxiv
```

Open **Folio** from the desktop application menu on subsequent launches. If the daily timer is unavailable immediately after installation, run `systemctl --user daemon-reload` and reopen the menu.

### Portable archive or source checkout

For Ubuntu 24.04, install the runtime dependencies once.

```sh
sudo apt install python3 python3-gi gir1.2-gtk-3.0 gir1.2-webkit2-4.1 \
  gir1.2-secret-1 poppler-utils ca-certificates fonts-cantarell
```

Other distributions need the corresponding Python GObject bindings, GTK 3, JavaScriptCore and WebKitGTK 4.1 introspection files, libsecret bindings, CA certificates and Poppler tools. Use a graphical session with D-Bus. API key storage needs a desktop Secret Service such as GNOME Keyring.

To start from a [source download](https://github.com/jfkamenik/Folio/archive/refs/heads/main.zip), unzip it, open a terminal in the project folder and run `/usr/bin/python3 -I -B linux/folio.py`. To create the portable archive from that same directory, run `python3 linux/build.py` and then `cd dist`. On systems with `dpkg-deb`, the build also creates the Debian package.

To run the archive directly, use the following commands in its download or build directory.

```sh
sha256sum -c Folio-1.2-linux-preview.tar.gz.sha256
tar -xzf Folio-1.2-linux-preview.tar.gz
./folio-arxiv/folio-arxiv
```

For a per-user install with a desktop entry and optional morning refresh, run `./folio-arxiv/install.sh` from the directory where you unpacked the archive. This installs under `~/.local` without administrator privileges. Start it with `~/.local/bin/folio-arxiv` or from your application menu.

## Read and personalize

1. Paste a public Google Scholar profile, an arXiv author URL or a full name. Choose **Preview**, check the publication list and select **Use this profile**.
2. Choose subjects and open **Tune ranking** to add topics, authors or reference papers. Save a paper with the bookmark button. Rate recommendations to influence the next refresh.
3. Scroll for more papers. Use **Ctrl+F** to search, **Ctrl+R** to refresh, **Ctrl+1** for the daily feed, **Ctrl+2** for saved papers and **Ctrl+3** for **Catch up**. Press **J** or **K** to move between cards. Click the score for an explanation.
4. To refresh after closing the window, install Folio and choose **☰ → Enable daily refresh at 07:15**. This optional systemd user timer checks again at 08:15 and 10:15 local time and catches up on login. A completed edition skips the retries. The app also checks for a missed edition on startup. A portable launch without installation works with manual refresh and startup checks.

## AI summaries

Choose **AI summaries** in the sidebar. Select **OpenAI**, **OpenAI compatible** or **Ollama on this computer**. Enter a model ID and, if required, your own key. Compatible services need an HTTPS Chat Completions URL, or HTTP on `127.0.0.1`. For local summaries, start Ollama with a downloaded model and click **Scan models**. Choose **Save**, then click **AI summary** on an individual paper.

**Test connection** sends a short test prompt. Summaries send the title and abstract to the chosen provider. PDF mode runs `pdftotext` locally and adds selected excerpts with page numbers. Research context optionally includes priority topics and matched titles. Hosted requests may incur charges. Check numerical claims against the original text. Refresh and ranking do not contact an AI provider.

Folio stores keys through the desktop Secret Service, separately for each researcher, provider and endpoint. Use **Remove saved key** in that provider’s settings to remove it. Switching to **Off** preserves the key. Generated summaries stay in memory during the session.

## Data, maintenance and tests

The library and non-secret settings live in `$XDG_DATA_HOME/folio`, normally `~/.local/share/folio`. Back up this directory while Folio and the morning service are idle. For a separate test library set `FOLIO_HOME` to an absolute directory. Use `journalctl --user -u folio-arxiv.service` to check scheduled runs.

Before uninstalling, disable the timer from the app menu or run `systemctl --user disable --now folio-arxiv.timer`. Remove the package using `sudo apt remove folio-arxiv`. For a per-user install remove `~/.local/bin/folio-arxiv`, `~/.local/share/folio-arxiv`, the two `folio-arxiv` units under `~/.local/share/systemd/user`, and the `org.folio.ArxivReader` desktop entry and icon under `~/.local/share/applications` and `~/.local/share/icons/hicolor/scalable/apps`. Run `systemctl --user daemon-reload` afterwards. The library remains in place.

To run the package and interface checks on Ubuntu, install the runtime dependencies above plus `dpkg-dev desktop-file-utils xvfb xauth dbus-x11 gnome-keyring fonts-dejavu-core`, then run `bash qa/linux.sh` from the checkout. The tests use a temporary home, a virtual display, a synthetic research profile, a session keyring and a loopback model server. They require no paid API or external paper downloads.
