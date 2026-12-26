"""Import one public researcher profile. All outbound hosts are fixed here."""

import hashlib
import json
import re
import unicodedata
from collections import Counter
from datetime import date
from html.parser import HTMLParser
from http.client import HTTPException
from urllib.parse import parse_qs, urlencode, urlsplit
from urllib.request import Request, urlopen

import feeds


def _read(url):
    req = Request(url, headers={"User-Agent": "Folio/1.2 (personal arXiv reader)"})
    limit = 12 * 1024 * 1024
    with urlopen(req, timeout=16) as response:
        data = response.read(limit + 1)
        if len(data) > limit:
            raise ValueError("This profile is too large to import.")
        return data.decode(response.headers.get_content_charset() or "utf-8", "replace")


def _fold(text):
    plain = unicodedata.normalize("NFKD", text.casefold())
    return "".join(c for c in plain if c.isalnum())


def _given_first(name):
    return " ".join(reversed(name.split(", ", 1)))


def _result(source, name, provider, works, note=""):
    unique = {w["id"]: w for w in works}
    works = sorted(unique.values(), key=lambda w: w["date"], reverse=True)[:100]
    if not works:
        raise ValueError("No dated papers found. Try a public arXiv author page or full author name.")
    # Recent small-team papers are a better guide than a field-wide report.
    subjects = Counter()
    for i, paper in enumerate(works):
        weight = 2 ** (-i / 18) * min(1.0, 15 / max(len(paper["authors"]), 1))
        for j, code in enumerate(paper["categories"]):
            if code in feeds.CATEGORIES:
                subjects[code] += weight if j == 0 else weight * 0.6
    cutoff = max(subjects.values(), default=0) * 0.075
    categories = [k for k, v in subjects.most_common(5) if v >= cutoff]
    return dict(name=name, source=source, provider=provider, works=works,
                categories=categories, note=note)


class _Scholar(HTMLParser):
    """Read the publicly visible publication list, including accessible math."""

    def __init__(self):
        super().__init__()
        self.name = ""
        self.rows = []
        self.row = None
        self.tag = self.field = ""

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        classes = (attrs.get("class") or "").split()
        if attrs.get("id") == "gsc_prf_in":
            self.tag, self.field = tag, "name"
        elif tag == "tr" and "gsc_a_tr" in classes:
            self.row = {}
        elif self.row is not None:
            if "gsc_a_at" in classes:
                self.tag, self.field = tag, "title"
            elif "gsc_a_y" in classes:
                self.tag, self.field = tag, "year"
            elif "gs_gray" in classes and "authors" not in self.row:
                self.tag, self.field = tag, "authors"
            elif tag == "svg" and self.field == "title":
                self.handle_data(attrs.get("aria-label") or "")

    def handle_data(self, data):
        if self.field == "name":
            self.name += data
        elif self.row is not None and self.field:
            self.row[self.field] = self.row.get(self.field, "") + data

    def handle_endtag(self, tag):
        if tag == self.tag:
            self.tag = self.field = ""
        if tag == "tr" and self.row is not None:
            self.rows.append(self.row)
            self.row = None
            self.tag = self.field = ""

    def papers(self):
        papers = {}
        for row in self.rows:
            title = " ".join(row.get("title", "").split())
            year = row.get("year", "").strip()
            if not title or not re.fullmatch(r"(?:19|20)\d{2}", year):
                continue
            if re.match(r"(correction|erratum|retraction)\b", title, re.I):
                continue
            authors = [s.strip() for s in row.get("authors", "").split(",")
                       if s.strip(" .…")]
            key = hashlib.sha256(_fold(title).encode()).hexdigest()[:20]
            papers.setdefault(key, dict(id="scholar-" + key, title=title, authors=authors,
                                        abstract="", date=year + "-01-01", categories=[]))
        return list(papers.values())


def _atom_works(root):
    for entry in root.findall("{*}entry"):
        try:
            yield feeds.atom_paper(entry)
        except ValueError:
            continue


def _name_search(name):
    query = urlencode(dict(search_query='au:"' + name.replace('"', "") + '"',
                           sortBy="submittedDate", sortOrder="descending", max_results=100))
    root = feeds._xml("https://export.arxiv.org/api/query?" + query)
    return list(_atom_works(root))


def _inspire_records(endpoint, **params):
    url = "https://inspirehep.net/api/" + endpoint + "?" + urlencode(params)
    return [hit["metadata"] for hit in json.loads(_read(url))["hits"]["hits"]]


def _inspire_text(items, key):
    chosen = next((item for item in items if item.get("source") == "arXiv"), {})
    # INSPIRE escapes backslashes in some TeX strings a second time.
    return " ".join(chosen.get(key, "").replace("\\\\", "\\").split())


def _inspire(name, scholar_titles):
    """Only trust a unique author identifier corroborated by published titles."""
    candidates = _inspire_records("authors", q=name, size=5, fields="name,ids,stub")
    identifiers = set()
    for author in candidates:
        names = author["name"]
        if author.get("stub") or _fold(name) not in (
                _fold(names.get("preferred_name", "")), _fold(_given_first(names["value"]))):
            continue
        for item in author.get("ids", []):
            if item.get("schema") == "INSPIRE BAI" and re.fullmatch(r"[\w.-]+", item["value"]):
                identifiers.add(item["value"])
    if len(identifiers) != 1:
        return []
    records = _inspire_records(
        "literature", q="a " + identifiers.pop(), sort="mostrecent", size=100,
        fields="titles,abstracts,authors.full_name,earliest_date,preprint_date,arxiv_eprints")
    works = []
    for record in records:
        if not record.get("arxiv_eprints"):
            continue
        eprint = record["arxiv_eprints"][0]
        title = _inspire_text(record.get("titles", []), "title")
        abstract = _inspire_text(record.get("abstracts", []), "value")
        published = record.get("preprint_date") or record.get("earliest_date") or ""
        try:
            identifier = feeds.normalize_id(eprint.get("value"))
            date.fromisoformat(published)
        except ValueError:
            continue
        if title and abstract:
            authors = [_given_first(a["full_name"]) for a in record.get("authors", [])[:100]
                       if a.get("full_name")]
            works.append(dict(id=identifier, title=title, abstract=abstract, authors=authors,
                              date=published, categories=eprint.get("categories", [])))
    shared = scholar_titles.intersection(_fold(p["title"]) for p in works)
    return works if len(shared) >= 2 else []


def _scholar(source, uid):
    url = "https://scholar.google.com/citations?" + urlencode(
        dict(user=uid, hl="en", sortby="pubdate", pagesize=100))
    page = _Scholar()
    try:
        page.feed(_read(url))
        page.close()
    except (OSError, HTTPException, LookupError) as exc:
        raise ValueError("Could not load Google Scholar. Try an arXiv author URL or full name.") from exc
    name = " ".join(page.name.split())
    works = page.papers()
    if not name or not works:
        raise ValueError("Google Scholar did not return a public publication list. "
                         "Use a public profile, arXiv author link or full name.")
    titles = {_fold(p["title"]) for p in works}
    if any(re.search(r"\b(quarks?|collider|neutrinos?|lhc|leptons?|higgs|baryons?|"
                     r"cosmic rays?|mesons?|standard model|supersymmetry)\b", p["title"], re.I)
           for p in works):
        try:
            curated = _inspire(name, titles)
        except (OSError, HTTPException, LookupError, TypeError, ValueError):
            curated = []
        if curated:
            return _result(source, name, "Google Scholar + INSPIRE", curated)

    # Exact title matches avoid pulling a namesake's publications into the profile.
    try:
        matches = {_fold(p["title"]): p for p in _name_search(name)
                   if _fold(p["title"]) in titles}
    except ValueError:
        matches = {}
    if matches:
        merged = [matches.get(_fold(p["title"]), p) for p in works]
        note = "" if len(matches) == len(works) else (
            f"Matched {len(matches)} titles to arXiv. Other publications use titles and years from Scholar.")
        return _result(source, name, "Google Scholar + arXiv", merged, note)
    return _result(source, name, "Google Scholar", works,
                   "Using Scholar titles and years. Choose arXiv subjects to follow.")


def import_profile(source: str) -> dict:
    """Accept an arXiv /a/ URL, a Google Scholar citations URL, or a full name."""
    source = source.strip()
    if not source or len(source) > 1024:
        raise ValueError("Enter a public Google Scholar or arXiv profile link, or an author name.")
    parsed = urlsplit(source if "://" in source else "https://" + source)
    host = parsed.hostname or ""
    if parsed.scheme in ("https", "http"):
        if re.fullmatch(r"scholar\.google\.(?:com?|[a-z]{2}|(?:co|com)\.[a-z]{2})", host):
            uid = parse_qs(parsed.query).get("user", [""])[0]
            if parsed.path.rstrip("/") != "/citations" or not re.fullmatch(r"[\w-]{6,32}", uid, re.ASCII):
                raise ValueError("Paste a public Google Scholar profile link containing ?user=…")
            return _scholar(source, uid)
        if host in ("arxiv.org", "www.arxiv.org", "export.arxiv.org"):
            match = re.fullmatch(r"/a/([\w-]{1,100})(?:\.html|\.atom)?/?", parsed.path, re.ASCII)
            if not match:
                raise ValueError("Use an arXiv author link of the form arxiv.org/a/surname_j_1.")
            root = feeds._xml("https://arxiv.org/a/" + match[1] + ".atom")
            name = re.sub(r"['’]s articles on arXiv$", "", root.findtext("{*}title") or "").strip()
            return _result(source, name or match[1], "arXiv", _atom_works(root))
    if (len(source) > 120 or len(source.split()) < 2 or not any(c.isalpha() for c in source)
            or not re.fullmatch(r"[\w .,'’\-]+", source)):
        raise ValueError("Use a Google Scholar profile, an arXiv /a/ link or a full author name.")
    name = _given_first(source)
    works = _name_search(name)
    return _result(source, name, "arXiv name search", works,
                   "A name search can include other researchers. Use an author profile for a closer match.")
