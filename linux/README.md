# Folio for Linux

Folio ranks new arXiv papers on your computer using your publications, current interests and feedback. The reader runs in a native GTK window with WebKitGTK, uses KaTeX for mathematics and stores your library in SQLite. Reading and ranking work without a Folio account or API key.

[Release notes](https://github.com/jfkamenik/Folio/releases/tag/v1.2.1) · [Install](#install) · [Reading](#read-and-personalize) · [Shortcuts](#keyboard-shortcuts) · [Daily refresh](#daily-refresh) · [AI summaries](#ai-summaries) · [Support](https://github.com/jfkamenik/Folio/blob/main/SUPPORT.md)

![Folio on Ubuntu with a fictional researcher and simulated papers][linux-preview]

[Open full-size screenshot][linux-preview]

[linux-preview]: https://cdn.jsdelivr.net/gh/jfkamenik/Folio@v1.2.1/linux/Feed.png

## Install

Folio 1.2.1 for Linux targets **Ubuntu 24.04** and compatible desktops with Python 3.9+, GTK 3 and WebKitGTK 4.1 (WebKit 2.40 or newer). The package uses the system Python and native libraries, so the same files work on arm64 and x86-64. Choose one installation method. Close Folio before updating and use the same method for subsequent installs.

### Ubuntu and Debian package

Download the [Debian package](https://github.com/jfkamenik/Folio/releases/download/v1.2.1/Folio-1.2.1-linux_all.deb) and its [SHA-256 checksum](https://github.com/jfkamenik/Folio/releases/download/v1.2.1/Folio-1.2.1-linux_all.deb.sha256) into the same folder. Open a terminal there and paste the whole block. It verifies a temporary copy, lets APT read it without changing your folder permissions, then removes the copy. If verification fails, installation stops.

```sh
(
  set -e
  pkg=Folio-1.2.1-linux_all.deb
  tmp=$(mktemp -d /tmp/folio.XXXXXXXXXX)
  trap 'rm -f "$tmp/$pkg"; rmdir "$tmp"' EXIT
  install -m 644 "$pkg" "$tmp/"
  (cd "$tmp" && sha256sum -c -) < "$pkg.sha256"
  chmod 711 "$tmp"
  sudo apt install "$tmp/$pkg"
)
```

Open **Folio** from the application menu or run `folio-arxiv`. If the daily timer is unavailable immediately after installation, run `systemctl --user daemon-reload` and reopen the menu.

**Already saw an `_apt` permission warning?** APT can fall back to reading the package as root when its download account cannot access a private folder. Check with `dpkg-query -W -f='${Status} ${Version}\n' folio-arxiv`. If it prints `install ok installed 1.2.1`, you're done. Otherwise, use the commands above. Leave your home folder permissions and APT settings unchanged.

### Portable archive

Download the [portable archive](https://github.com/jfkamenik/Folio/releases/download/v1.2.1/Folio-1.2.1-linux.tar.gz) and its [SHA-256 checksum](https://github.com/jfkamenik/Folio/releases/download/v1.2.1/Folio-1.2.1-linux.tar.gz.sha256) into the same folder.

For Ubuntu 24.04, install the runtime dependencies once.

```sh
sudo apt install python3 python3-gi gir1.2-gtk-3.0 gir1.2-webkit2-4.1 \
  gir1.2-secret-1 poppler-utils ca-certificates fonts-cantarell
```

Other distributions need the corresponding Python GObject bindings, GTK 3, JavaScriptCore and WebKitGTK 4.1 introspection files, libsecret bindings, CA certificates and Poppler tools. Use a graphical session with D-Bus. API key storage needs a desktop Secret Service such as GNOME Keyring.

To run the archive directly, use the following commands in its download or build directory.

```sh
sha256sum -c Folio-1.2.1-linux.tar.gz.sha256
tar -xzf Folio-1.2.1-linux.tar.gz
./folio-arxiv/folio-arxiv
```

For a per-user install with a desktop entry and optional morning refresh, run `./folio-arxiv/install.sh` from the directory where you unpacked the archive. This installs under `~/.local` without administrator privileges. Start it with `~/.local/bin/folio-arxiv` or from your application menu.

### Build from source

Download the [1.2.1 source](https://github.com/jfkamenik/Folio/archive/refs/tags/v1.2.1.zip) or the [latest source](https://github.com/jfkamenik/Folio/archive/refs/heads/main.zip) and install the dependencies listed above. From the extracted project directory, run `/usr/bin/python3 -I -B linux/folio.py` to open Folio. Run `python3 linux/build.py --release` to build the portable archive in `dist/`. With `dpkg-deb` installed, the same command also builds the Debian package. Each file has a matching SHA-256 checksum.

Without `--release`, the builder creates a development preview. [GitHub Actions](https://github.com/jfkamenik/Folio/actions/workflows/linux.yml) also tests both packages and saves previews for 30 days.

## Read and personalize

1. Enter a public Google Scholar profile URL, an arXiv author URL or a full name. Choose **Preview**, check the publication list and select **Use this profile**. Select your name later to review or switch profiles.
2. Select **+** beside **Subjects** to change which categories Folio downloads, then choose **Save subjects**. Click a subject to filter the current feed and click it again to clear the filter.
3. Open **Tune ranking** to adjust how much recent work counts. Add topics separated by commas, followed authors by full name or up to 15 reference papers by arXiv ID or link. Enter one author or paper per line. Choose **Apply & rerank**.
4. Scroll for more papers. Click a score for an explanation, **Read more** for the full abstract or **PDF** to open the paper. Bookmarks go to **Saved**. Rate papers **Interesting** or **Less relevant** to influence the next refresh, or choose **Rerank now**. Review or undo past votes in **Feedback**.

**Daily feed** uses arXiv announcement dates. Revisit up to 45 downloaded editions from the date menu. To search original submission dates instead, choose **Catch up**, enter 1–30 days including today in UTC and click **Find papers**. **Open last search** reopens the last result offline.

## Keyboard shortcuts

| Key | Action |
| --- | --- |
| Ctrl+F or / | Search the current edition or library |
| Ctrl+R | Refresh the daily feed or repeat the current catch-up length through today |
| Ctrl+1 or Ctrl+2 | Daily feed or saved papers |
| Ctrl+3 | Choose a catch-up range |
| Ctrl+, | Tune ranking |
| ← or → | Scroll up or down by one screen |
| J or K | Select next or previous paper |
| A or W | Expand the selected abstract or its ranking explanation |
| S | Toggle bookmark |
| I or X | Toggle interesting or less relevant |

## Daily refresh

To refresh after closing the window, install Folio and choose **☰ → Enable daily refresh at 07:15**. Only the active profile gets the daily update. This optional systemd user timer checks again at 08:15 and 10:15 local time and catches up on login. A completed edition skips the retries. The app also checks for a missed edition on startup. A portable launch without installation works with manual refresh and startup checks.

## AI summaries

Choose **AI summaries** in the sidebar. Select **OpenAI**, **OpenAI compatible** or **Ollama on this computer**. Enter a model ID and, if required, your own key. Compatible services need an HTTPS Chat Completions URL, or HTTP on `127.0.0.1`. For local summaries, start Ollama with a downloaded model and click **Scan models**. Choose **Save**, then click **AI summary** on an individual paper.

**Test connection** sends a short test prompt. Summaries send the title and abstract to the chosen provider. PDF mode runs `pdftotext` locally and adds selected excerpts with page numbers. Research context optionally includes priority topics and matched titles. Hosted requests may incur charges. Check numerical claims against the original text. Refresh and ranking do not contact an AI provider.

Folio stores keys through the desktop Secret Service, separately for each researcher, provider and endpoint. Use **Remove saved key** in that provider’s settings to remove it. Switching to **Off** preserves the key. Generated summaries stay in memory during the session.

## Data, maintenance and tests

The library and non-secret settings live in `$XDG_DATA_HOME/folio`, normally `~/.local/share/folio`. Back up this directory while Folio and the morning service are idle. For a separate test library set `FOLIO_HOME` to an absolute directory. Use `journalctl --user -u folio-arxiv.service` to check scheduled runs.

Before uninstalling, disable the timer from the app menu or run `systemctl --user disable --now folio-arxiv.timer`. Remove the package using `sudo apt remove folio-arxiv`. For a per-user install remove `~/.local/bin/folio-arxiv`, `~/.local/share/folio-arxiv`, the two `folio-arxiv` units under `~/.local/share/systemd/user`, and the `org.folio.ArxivReader` desktop entry and icon under `~/.local/share/applications` and `~/.local/share/icons/hicolor/scalable/apps`. Run `systemctl --user daemon-reload` afterwards. The library remains in place.

To run the package and interface checks on Ubuntu, install the runtime dependencies above plus `dpkg-dev desktop-file-utils xvfb xauth dbus-x11 gnome-keyring fonts-dejavu-core`, then run `bash qa/linux.sh` from the checkout. The tests use a temporary home, a virtual display, a synthetic research profile, a session keyring and a loopback model server. They require no paid API or external paper downloads.
