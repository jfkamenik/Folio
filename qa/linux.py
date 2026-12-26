"""Run against the source tree or pass an installed Folio data directory."""
import contextlib
from http.server import HTTPServer
import os
from pathlib import Path
import sys
import tempfile
import threading

ROOT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "linux"))
from folio import Gdk, GLib, Gtk, Options, Reader, Settings, engine
from desktop import LocalModel, STEPS, seed
from settings import SCHEMA, Secret, account

CHECKS = STEPS + [
    "return linux&&$('#searchBox kbd').textContent==='Ctrl F'&&!!$('.katex')",
    "await action('profile');return $('#dialog').open&&!$('#modal').textContent.includes('this Mac')",
    "await action('close');await action('preferences');return $('#dialog').open&&!!$('#topics')",
]


def check_keyring(scope):
    """Use only the disposable D-Bus session's in-memory collection."""
    opts = Options("OpenAI", "test-model")
    attrs = account(scope, opts)
    assert Secret.password_store_sync(SCHEMA, attrs, Secret.COLLECTION_SESSION, "Folio QA", "test-only", None)
    try:
        assert Settings.credential(scope, opts) == "test-only"
        other = Options("Compatible", "test-model", "https://example.org/v1/chat/completions")
        assert not Settings.credential(scope, other)
        assert not Secret.password_lookup_sync(SCHEMA, account("0"*64, opts), None)
    finally:
        assert Secret.password_clear_sync(SCHEMA, attrs, None)


def run(server):
    with contextlib.closing(engine.connect()) as db:
        seed(db)
        scope = engine.view(db, engine.current(db), {})["summaryScope"]
    options = Options("Compatible", "local-test", f"http://127.0.0.1:{server.server_port}/v1/chat/completions",
                      pdf=False)
    options.save(engine.HOME, scope)
    window = Reader(None)
    window.web.get_settings().set_enable_write_console_messages_to_stdout(True)
    window.show_all()
    index = 0

    def snapshot(name, widget):
        if folder := os.environ.get("FOLIO_SCREENSHOTS"):
            w, h = widget.get_allocated_width(), widget.get_allocated_height()
            image = Gdk.pixbuf_get_from_window(widget.get_window(), 0, 0, w, h)
            image.savev(str(Path(folder) / (name + ".png")), "png", [], [])

    def check():
        if index == 1:
            snapshot("Feed", window)
        body = CHECKS[index]
        if index in (0, 2):
            # Wait for the worker and the intersection observer on cold CI runners.
            body = ("for(let i=0;i<100;i++){if((()=>{" + body + "})())return true;"
                    "await new Promise(r=>setTimeout(r,60))}return false")
        window.web.call_async_javascript_function(body, -1, None, None, None, None, finish)

    def finish(view, result):
        nonlocal index
        try:
            if not view.call_async_javascript_function_finish(result).to_boolean():
                raise AssertionError(CHECKS[index])
        except (AssertionError, GLib.Error) as exc:
            print(f"Linux UI step {index + 1} failed: {exc}", file=sys.stderr)
            snapshot("Failure", window)
            Gtk.main_quit()
            return
        index += 1
        if index == len(CHECKS):
            Gtk.main_quit()
        else:
            GLib.timeout_add(260, check)

    GLib.timeout_add(1800, check)
    GLib.timeout_add_seconds(80, Gtk.main_quit)
    Gtk.main()
    assert index == len(CHECKS) and server.calls == 2, (index, server.calls)
    dialog = Settings(window, scope, options, engine.HOME)
    dialog.provider.set_active_id("OpenAI")
    assert dialog.model.get_child().get_text() == "gpt-5.4-mini" and not dialog.context.get_active()
    if os.environ.get("FOLIO_TEST_KEYRING") == "1":
        check_keyring(scope)
    dialog.key.set_text("discard-on-provider-change")
    dialog.provider.set_active_id("Ollama")
    assert not dialog.key.get_text() and dialog.scan.get_visible()
    dialog.provider.set_active_id("Off")
    GLib.timeout_add(150, lambda: dialog.response(Gtk.ResponseType.OK))
    assert dialog.edit() and not Options.load(engine.HOME, scope).url
    dialog.destroy()
    window.destroy()
    print(f"Folio for Linux · {index} UI checks and native settings passed")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as folder, HTTPServer(("127.0.0.1", 0), LocalModel) as server:
        server.calls = 0
        threading.Thread(target=server.serve_forever, daemon=True).start()
        engine.HOME = Path(folder) / "library"
        os.environ["FOLIO_HOME"] = str(engine.HOME)
        try:
            run(server)
        finally:
            server.shutdown()
