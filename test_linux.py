"""Offline checks for Linux storage, provider privacy and PDF selection on either desktop."""
from dataclasses import replace
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import engine
from linux import summaries as ai


class LinuxTests(unittest.TestCase):
    def setUp(self):
        self.openai = ai.Options("OpenAI", "test-model", pdf=False)
        self.paper = dict(id="2310.12345", title="Example", abstract="A study.", topics=["private"],
                          related=["prior work"], authors=["An Author"])

    def test_linux_data_home(self):
        with patch("sys.platform", "linux"), patch.dict(os.environ, {"FOLIO_HOME": "", "XDG_DATA_HOME": "/data"}):
            self.assertEqual(engine.library_path(), Path("/data/folio"))
            os.environ["XDG_DATA_HOME"] = "relative"
            self.assertEqual(engine.library_path(), Path.home() / ".local/share/folio")
            os.environ["FOLIO_HOME"] = "/override"
            self.assertEqual(engine.library_path(), Path("/override"))

    def test_options_per_researcher(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            self.openai.save(home, "a"*64)
            self.assertEqual(ai.Options.load(home, "a"*64), self.openai)
            self.assertFalse(ai.Options.load(home, "b"*64).url)
            self.assertEqual(ai.Options.file(home, "a"*64).stat().st_mode & 0o777, 0o600)
            with self.assertRaises(ai.Problem):
                self.openai.save(home, "../someone")

    def test_destinations(self):
        for url in ["http://localhost", "http://127.0.0.1.example.org", "https://key@host",
                    "https://host?key=test", "https://host#fragment", "https://host:99999",
                    "https://host\\@127.0.0.1", "file:///tmp", "https://host:0"]:
            with self.subTest(url=url), self.assertRaises(ai.Problem):
                ai.Options("Compatible", "m", url+"/chat/completions").validate()
        for url in ["http://127.0.0.1:8080", "https://host"]:
            ai.Options("Compatible", "m", url+"/chat/completions").validate()

    @patch.object(ai, "request")
    def test_privacy_and_context(self, request):
        request.return_value = {"choices": [{"message": {"content": "Finding — Test."}}]}
        result = ai.summarize(self.openai, self.paper, "test")
        self.assertEqual(result["source"], "Abstract only")
        url, body, key = request.call_args.args
        self.assertEqual((url, key), (ai.OPENAI, "test"))
        self.assertFalse(body["store"])
        self.assertEqual(set(json.loads(body["messages"][1]["content"].splitlines()[0])), {"title", "abstract"})
        self.assertNotIn("private", json.dumps(body))
        with patch.object(ai, "excerpts", return_value=[dict(page=3, text="Evidence")]) as pdf:
            result = ai.summarize(replace(self.openai, pdf=True, personalize=True), self.paper, "test")
            pdf.assert_called_once_with("2310.12345", 24000)
            self.assertIn("1 page", result["source"])
            self.assertIn("private", json.dumps(request.call_args.args[1]))
            self.assertNotIn("An Author", json.dumps(request.call_args.args[1]))
            ai.summarize(replace(self.openai, pdf=True), self.paper, "test", abstractOnly=True)
            self.assertEqual(pdf.call_count, 1)

    @patch.object(ai, "request")
    def test_local_models(self, request):
        options = ai.Options("Ollama", "qwen", pdf=False)
        tags = {"models": [{"name": "qwen"}, {"name": "other", "remote_host": "example.org"},
                           {"name": "m-cloud"}, {"name": "embed"}]}
        request.side_effect = [tags, {"remote_model": "cloud"}]
        with self.assertRaises(ai.Problem):
            ai.summarize(options, self.paper, "")
        self.assertEqual(request.call_count, 2)
        request.side_effect = [tags, {"capabilities": ["thinking"]}, {"response": "A summary."}]
        ai.summarize(options, self.paper, "")
        url, body = request.call_args.args
        self.assertFalse(body["think"])
        self.assertEqual(url, "http://127.0.0.1:11434/api/generate")

    @patch.object(ai.http.client, "HTTPSConnection")
    def test_redirects_and_sensitive_errors(self, connect):
        reply = connect.return_value.getresponse.return_value
        for status in (307, 401, 429):
            reply.status = status
            with self.assertRaises(ai.Problem) as failure:
                ai.summarize(self.openai, self.paper, "secret")
            self.assertNotIn("secret", str(failure.exception))
        reply.read.assert_not_called()
        self.assertEqual(connect.call_count, 3)

    def test_pdf_budget_and_references(self):
        blocks = ai.passages(["Introduction. " * 120, "Results. We find a signal. " * 35,
                              "References\n" + "Other papers " * 70, "Conclusions. " * 50], 1100)
        self.assertEqual([block["page"] for block in blocks], [2])
        self.assertLessEqual(sum(len(b["text"]) for b in blocks), 1100)
        with self.assertRaises(ai.Problem):
            ai.excerpts("../invalid", 8000)
