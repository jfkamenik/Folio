"""Native preferences. API keys never enter the reader's web content."""
import hashlib
from threading import Thread

import gi

gi.require_version("Secret", "1")
gi.require_version("Gtk", "3.0")
from gi.repository import GLib, Gtk, Secret

from summaries import Options, Problem, complete, models

SCHEMA = Secret.Schema.new("org.folio.ArxivReader.Summary", Secret.SchemaFlags.NONE,
                           {"account": Secret.SchemaAttributeType.STRING})


def account(scope, options):
    identity = f"{scope}\n{options.provider}\n{options.url}"
    return {"account": hashlib.sha256(identity.encode()).hexdigest()}


class Settings(Gtk.Dialog):
    def __init__(self, owner, scope, options, home):
        super().__init__(title="AI summaries", transient_for=owner, modal=True,
                         destroy_with_parent=True, use_header_bar=True)
        self.scope, self.options, self.home = scope, options, home
        self.add_button("Cancel", Gtk.ResponseType.CANCEL)
        self.save = self.add_button("Save", Gtk.ResponseType.OK)
        self.save.get_style_context().add_class("suggested-action")
        self.grid = Gtk.Grid(row_spacing=12, column_spacing=16, margin=20)
        self.get_content_area().add(self.grid)
        self.provider = Gtk.ComboBoxText()
        for name in ("Off", "OpenAI", "Compatible", "Ollama"):
            self.provider.append(name, {"Compatible": "OpenAI compatible", "Ollama": "Ollama on this computer"}.get(name, name))
        self.model = Gtk.ComboBoxText.new_with_entry()
        self.endpoint = Gtk.Entry(placeholder_text="https://example.org/v1/chat/completions")
        self.key = Gtk.Entry(visibility=False, input_purpose=Gtk.InputPurpose.PASSWORD,
                             placeholder_text="Leave blank to reuse a saved key")
        self.pdf = Gtk.CheckButton(label="Include PDF excerpts with page numbers")
        self.context = Gtk.CheckButton(label="Include research topics and matched titles")
        self.scan = Gtk.Button(label="Scan models")
        self.remove = Gtk.Button(label="Remove saved key")
        self.test = Gtk.Button(label="Test connection")
        self.info = Gtk.Label(xalign=0, wrap=True, max_width_chars=55)
        self.status = Gtk.Label(xalign=0, wrap=True, max_width_chars=55)
        for i, (name, widget) in enumerate([("Provider", self.provider), ("Endpoint", self.endpoint),
                                             ("Model ID", self.model), ("API key", self.key)]):
            label = Gtk.Label(label=name, xalign=0, mnemonic_widget=widget)
            widget.set_size_request(335, -1)
            self.grid.attach(label, 0, i, 1, 1)
            self.grid.attach(widget, 1, i, 1, 1)
        buttons = Gtk.Box(spacing=8)
        for button in (self.test, self.scan, self.remove):
            buttons.pack_start(button, False, False, 0)
        for i, widget in enumerate([self.pdf, self.context, self.info, buttons, self.status], 4):
            self.grid.attach(widget, 0, i, 2, 1)
        self.provider.connect("changed", self.changed)
        self.endpoint.connect("changed", lambda *_: self.key.set_text(""))
        self.scan.connect("clicked", lambda *_: self.check(True))
        self.test.connect("clicked", lambda *_: self.check(False))
        self.remove.connect("clicked", self.forget)
        self.alive = True
        self.connect("destroy", lambda *_: setattr(self, "alive", False))
        self.show_all()
        self.provider.set_active_id(options.provider)

    def changed(self, *_):
        provider = self.provider.get_active_id()
        enabled = provider != "Off"
        hosted = provider in ("OpenAI", "Compatible")
        initial = self.options.provider == provider
        self.endpoint.set_text(self.options.endpoint if initial else "")
        self.key.set_text("")
        self.model.remove_all()
        suggested = "gpt-5.4-mini" if provider == "OpenAI" else ""
        self.model.get_child().set_text(self.options.model if initial else suggested)
        self.pdf.set_active(self.options.pdf if initial else True)
        self.context.set_active(self.options.personalize if initial else False)
        for i, visible in [(1, provider == "Compatible"), (2, enabled), (3, hosted)]:
            for column in range(2):
                self.grid.get_child_at(column, i).set_visible(visible)
        for control in (self.pdf, self.context, self.test):
            control.set_visible(enabled)
        self.scan.set_visible(provider == "Ollama")
        self.remove.set_visible(hosted)
        self.status.set_text("")
        self.info.set_text(
            "The provider receives the selected text when you request a summary. Tests and summaries may "
            "incur charges. Keys are saved in your desktop keyring." if hosted else
            "Only downloaded text models on 127.0.0.1 are supported. Start Ollama before scanning."
            if enabled else "Reading and ranking work without AI. Saved credentials stay in the keyring.")

    def draft(self):
        provider = self.provider.get_active_id()
        if provider == "Off":
            return Options()
        opts = Options(provider, self.model.get_child().get_text().strip(),
                       self.endpoint.get_text().strip() if provider == "Compatible" else "",
                       self.pdf.get_active(), self.context.get_active())
        opts.validate()
        return opts

    @staticmethod
    def credential(scope, options, replacement=""):
        if options.provider not in ("OpenAI", "Compatible"):
            return ""
        if replacement:
            if not all(33 <= ord(c) <= 126 for c in replacement):
                raise Problem("Enter a key without spaces.")
            return replacement
        try:
            value = Secret.password_lookup_sync(SCHEMA, account(scope, options), None) or ""
        except GLib.Error:
            if options.provider == "Compatible":
                return ""
            raise Problem("Unlock your desktop keyring or start a Secret Service.") from None
        if options.provider == "OpenAI" and not value:
            raise Problem("Enter an OpenAI API key.")
        return value

    def forget(self, *_):
        try:
            removed = Secret.password_clear_sync(SCHEMA, account(self.scope, self.draft()), None)
            self.key.set_text("")
            self.status.set_text("Key removed." if removed else "No saved key for this endpoint.")
        except (Problem, GLib.Error):
            self.status.set_text("Check the endpoint and unlock your keyring.")

    def check(self, scan):
        try:
            opts = None if scan else self.draft()
            key = "" if scan else self.credential(self.scope, opts, self.key.get_text().strip())
        except Problem as exc:
            self.status.set_text(str(exc))
            return
        self.grid.set_sensitive(False)
        self.save.set_sensitive(False)
        self.status.set_text("Checking…")

        def done(message, items):
            if self.alive:
                if items:
                    self.model.remove_all()
                    for name in items:
                        self.model.append_text(name)
                    self.model.set_active(0)
                self.status.set_text(message)
                self.grid.set_sensitive(True)
                self.save.set_sensitive(True)

        def run():
            try:
                if scan:
                    items = models()
                    GLib.idle_add(done, "Choose a model." if items else "No local text models found.", items)
                else:
                    complete(opts, key, "Reply with OK only.", "Connection test.")
                    GLib.idle_add(done, "Connected.", [])
            except Problem as exc:
                GLib.idle_add(done, str(exc), [])
            except Exception:
                GLib.idle_add(done, "Check the model and endpoint.", [])

        Thread(target=run, daemon=True).start()

    def edit(self):
        while self.run() == Gtk.ResponseType.OK:
            try:
                opts = self.draft()
                replacement = self.key.get_text().strip()
                key = self.credential(self.scope, opts, replacement)
                if replacement and key:
                    if not Secret.password_store_sync(SCHEMA, account(self.scope, opts), Secret.COLLECTION_DEFAULT,
                                                      "Folio · " + opts.provider, key, None):
                        raise Problem("Could not save your key.")
                opts.save(self.home, self.scope)
                self.options = opts
                return True
            except Problem as exc:
                self.status.set_text(str(exc))
            except (GLib.Error, OSError):
                self.status.set_text("Could not save. Check the keyring and local folder permissions.")
        return False
