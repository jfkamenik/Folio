"""Folio desktop shell for WebKitGTK. The reader and data engine are shared with macOS."""
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
from urllib.parse import urlsplit

# WebKit's DMA-BUF renderer may leave the first frame frozen on software-only VMs.
if not any(Path("/dev/dri").glob("renderD*")):
    os.environ.setdefault("WEBKIT_DISABLE_DMABUF_RENDERER", "1")

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
gi.require_version("WebKit2", "4.1")
gi.require_version("JavaScriptCore", "4.1")
from gi.repository import Gdk, Gio, GLib, Gtk, JavaScriptCore, WebKit2

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "linux"))
import engine
from settings import Settings
from summaries import Options

PAGE = (ROOT / "ui/index.html").as_uri()
TIMER = "folio-arxiv.timer"
LINKS = {"arxiv.org", "scholar.google.com", "ollama.com", "inspirehep.net"}


class Worker:
    """Serialize engine operations. Keep model work on an independent, cancellable queue."""

    def __init__(self, path):
        self.path = str(path)
        self.pending = []
        self.process = None

    def submit(self, op, request, reply):
        self.pending.append((op, request, reply))
        if not self.process:
            self.start()

    def start(self):
        op, request, reply = self.pending[0]
        try:
            self.process = Gio.Subprocess.new(
                [sys.executable, "-I", "-B", self.path],
                Gio.SubprocessFlags.STDIN_PIPE | Gio.SubprocessFlags.STDOUT_PIPE)
            self.process.communicate_utf8_async(json.dumps(request), None, self.completed)
        except GLib.Error:
            self.finish(json.dumps({"error": "Could not start the Folio worker."}))

    def completed(self, process, result):
        try:
            _, output, _ = process.communicate_utf8_finish(result)
            if process.get_successful() and output:
                self.finish(output)
                return
        except GLib.Error:
            pass
        self.finish(json.dumps({"error": "Folio could not complete this operation."}))

    def finish(self, output):
        _, _, reply = self.pending.pop(0)
        self.process = None
        reply(output)
        if self.pending:
            self.start()

    def cancel(self, op):
        for index, (action, _, reply) in enumerate(self.pending):
            if action != op:
                continue
            if index == 0:
                self.process.send_signal(signal.SIGINT)
            else:
                self.pending.pop(index)
                reply('{"result":{"cancelled":true}}')
            break


class Reader(Gtk.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="Folio")
        self.set_default_size(1120, 780)
        self.set_size_request(820, 550)
        self.set_icon_name("org.folio.ArxivReader")
        self.engine = Worker(ROOT / "engine.py")
        self.models = Worker(ROOT / "linux/summaries.py")
        self.header()
        self.web = WebKit2.WebView.new_with_context(WebKit2.WebContext.new_ephemeral())
        manager = self.web.get_user_content_manager()
        manager.connect("script-message-with-reply-received::folio", self.message)
        if not manager.register_script_message_handler_with_reply("folio", None):
            raise RuntimeError("WebKit could not register Folio.")
        self.web.connect("decide-policy", self.policy)
        self.web.connect("context-menu", lambda *_: True)
        self.web.get_settings().set_allow_universal_access_from_file_urls(False)
        self.add(self.web)
        self.web.load_uri(PAGE)
        self.modified = None
        self.monitor = GLib.timeout_add_seconds(60, self.check_edition)
        self.connect("focus-in-event", self.on_focus)
        self.connect("destroy", self.shutdown)

    def header(self):
        bar = Gtk.HeaderBar(title="Folio", show_close_button=True)
        button = Gtk.MenuButton()
        button.add(Gtk.Image.new_from_icon_name("open-menu-symbolic", Gtk.IconSize.BUTTON))
        button.set_tooltip_text("Folio menu")
        menu = Gtk.Menu()
        accelerators = Gtk.AccelGroup()
        self.add_accel_group(accelerators)

        def item(label, callback, key=None):
            entry = Gtk.MenuItem(label=label)
            entry.connect("activate", callback)
            menu.append(entry)
            if key:
                entry.add_accelerator("activate", accelerators, Gdk.keyval_from_name(key),
                                      Gdk.ModifierType.CONTROL_MASK, Gtk.AccelFlags.VISIBLE)
            return entry

        for label, action, key in [
                ("Daily feed", "daily", "1"), ("Saved papers", "saved", "2"),
                ("Catch up…", "catchup", "3"), ("Find papers", "search", "f"),
                ("Refresh arXiv", "refresh", "r"), ("Tune ranking…", "preferences", "comma"),
                ("AI summaries…", "summarySettings", None)]:
            item(label, lambda _, act=action: self.js(f"window.shortcut?.('{act}')"), key)
        menu.append(Gtk.SeparatorMenuItem())
        self.schedule = item("Daily refresh at 07:15", self.toggle_timer)
        menu.connect("show", lambda *_: self.timer_state())
        item("Quit", lambda *_: self.close(), "q")
        button.set_popup(menu)
        menu.show_all()
        bar.pack_end(button)
        self.set_titlebar(bar)

    def timer_state(self):
        try:
            result = subprocess.run(["systemctl", "--user", "is-enabled", TIMER],
                                    capture_output=True, timeout=2, text=True)
            enabled = result.returncode == 0
            available = enabled or result.stdout.strip() == "disabled"
        except (OSError, subprocess.TimeoutExpired):
            available = enabled = False
        self.schedule.set_label(("Disable" if enabled else "Enable") + " daily refresh at 07:15"
                                if available else "Daily refresh needs the systemd user timer")
        self.schedule.set_sensitive(available)
        return enabled

    def toggle_timer(self, *_):
        action = "disable" if self.timer_state() else "enable"
        try:
            subprocess.run(["systemctl", "--user", action, "--now", TIMER], timeout=6, check=True)
        except (OSError, subprocess.SubprocessError):
            self.js("toast('Unable to update the timer. Check your systemd user session.')")
        else:
            self.js(f"toast('Daily refresh {action}d.')")

    def js(self, script):
        self.web.evaluate_javascript(script, -1, None, None, None, None)

    def on_focus(self, *_):
        self.check_edition()
        return False

    def check_edition(self):
        try:
            modified = (engine.HOME / "library.sqlite").stat().st_mtime_ns
            if self.modified is not None and modified != self.modified:
                self.js("window.checkEdition?.()")
            self.modified = modified
        except OSError:
            pass
        return True

    def shutdown(self, *_):
        GLib.source_remove(self.monitor)
        self.engine.cancel("catchup")
        self.models.cancel("generate")

    def policy(self, _, decision, kind):
        if kind == WebKit2.PolicyDecisionType.RESPONSE:
            return False
        action = decision.get_navigation_action()
        uri = action.get_request().get_uri()
        if uri == PAGE and kind == WebKit2.PolicyDecisionType.NAVIGATION_ACTION:
            decision.use()
        else:
            decision.ignore()
            if action.get_navigation_type() == WebKit2.NavigationType.LINK_CLICKED:
                try:
                    url = urlsplit(uri)
                    if url.scheme == "https" and url.netloc in LINKS:
                        Gtk.show_uri_on_window(self, uri, Gdk.CURRENT_TIME)
                except (ValueError, GLib.Error):
                    self.js("toast('Could not open that link.')")
        return True

    def message(self, manager, value, reply):
        # Keep the JS context and the boxed WebKit reply alive until the subprocess exits.
        context = value.get_context()

        def respond(text):
            reply.return_value(JavaScriptCore.Value.new_string(context, text))

        try:
            if self.web.get_uri() != PAGE:
                raise ValueError("Invalid document.")
            req = json.loads(value.to_json(0))
            op = req["op"]
            if op == "copy":
                Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).set_text(req["text"], -1)
            elif op == "cancelCatchup":
                self.engine.cancel("catchup")
            elif op == "cancelSummary":
                self.models.cancel("generate")
            elif op in ("summarySettings", "summaryStatus", "generate"):
                scope = req["scope"]
                options = Options.load(engine.HOME, scope)
                if op == "generate":
                    options.validate()
                    key = Settings.credential(scope, options)
                    self.models.submit(op, dict(options=vars(options), key=key, paper=req["paper"],
                                                abstractOnly=req.get("abstractOnly", False)), respond)
                    return True
                saved = False
                if op == "summarySettings":
                    dialog = Settings(self, scope, options, engine.HOME)
                    try:
                        saved = dialog.edit()
                        options = dialog.options
                    finally:
                        dialog.destroy()
                respond(json.dumps({"result": options.status(saved)}))
                return True
            else:
                self.engine.submit(op, req, respond)
                return True
            respond("{}")
        except (ValueError, TypeError, KeyError, OSError) as exc:
            respond(json.dumps({"error": str(exc) if isinstance(exc, ValueError) else "Invalid request."}))
        return True


def activate(app):
    window = app.get_active_window() or Reader(app)
    window.show_all()
    window.present()


if __name__ == "__main__":
    os.umask(0o077)
    GLib.set_prgname("org.folio.ArxivReader")
    GLib.set_application_name("Folio")
    application = Gtk.Application(application_id="org.folio.ArxivReader")
    application.connect("activate", activate)
    sys.exit(application.run(sys.argv))
