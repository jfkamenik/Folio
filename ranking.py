"""Local content-based recommendations. Scores are directional points, not probabilities."""
from collections import Counter, defaultdict
from datetime import date
import math
import re
import unicodedata


_STOP = set("""
a an and are as at be been being both but by can could did do does during each
either for from further has have having here how if in into is it its may more
most no of on or other our out over per should such than that the their these
they this those through to two under using via was we were what when where
which while will with within without would up there also one between then all
very only about well based new show find consider obtain give result provide
present propose study paper approach example include discuss use work first
however method different lead report demonstrate set case order large small
data calculation analysis prediction recent possible perform effect investigate
respect corresponding compare test imply allow constraint high low
scale respectively measure observation among several eg ie etc al et
not even suggest due existing used constitute update integrated collected
sim times simeq sqrt equiv pm approx leq geq odot ex
""".split())
# Retain these in compounds, e.g. "dark matter" or "standard model".
_WEAK = set("""
model theory standard matter strong state interaction process particle field
mass system energy value experiment experimental number precision parameter
time range limit measurement rate production physical physics event distribution
signal property bound framework decay mode channel term factor space current
search light heavy observable ratio detector final future region phenomenology
phenomenological effect leading contribution level coupling mechanism structure
dark ray cosmic central primary rare consistent role probe probing
ii iii iv np presence sensitivity top potential vector direct
general extension motivation motivated full delta ell universal
sigma alpha beta theta indirect type sin cos operator
""".split())
_CASE = {w.lower(): w for w in """
LHC LHCb CERN SM BSM QCD QED CP EFT SMEFT FCNC CKM PMNS Higgs ATLAS CMS
Belle FCC CEPC CMB UHECR SUSY LIGO QGP TeV GeV MeV PDF NLO NNLO NLL QFT
Majorana Dirac Yukawa Wilson Einstein Schwarzschild Lorentz Hubble
ISR MSSM AdS CFT UV IR BDT BFKL GR SU II III IV NP LFU PQCD
""".split()}
_CASE.update({"btok": "B → K", "btos": "b → s", "btoc": "b → c", "stod": "s → d",
              "bmeson": "B meson", "bsmeson": "Bₛ", "bdmeson": "B_d",
              "cpodd": "CP-odd", "cpeven": "CP-even", "emiss": "missing energy",
              "llm": "LLM", "mu": "μ", "nu": "ν", "pi": "π", "vectorlike": "vector-like"})
_GREEK = str.maketrans({ch: f" {name} " for ch, name in zip(
    "αβγδεζηθικλμνξοπρστυφχψωℓ",
    "alpha beta gamma delta epsilon zeta eta theta iota kappa lambda mu nu xi omicron pi rho sigma tau upsilon phi chi psi omega ell".split())})
_ALIASES = {
    "flavour": "flavor", "flavours": "flavor", "colour": "color",
    "flavoured": "flavor", "flavored": "flavor", "vector like": "vectorlike",
    "violate": "violation", "violating": "violation", "oscillating": "oscillation",
    "ultra high": "ultrahigh", "semi leptonic": "semileptonic", "non leptonic": "nonleptonic",
    "uhecr": "ultrahigh energy cosmic ray", "uhecrs": "ultrahigh energy cosmic ray",
    "darkmatter": "dark matter", "dm": "dark matter", "beyond the standard model": "bsm",
    "standard model effective field theory": "smeft", "effective field theory": "eft",
    "lfv": "lepton flavor violation", "e miss": "emiss",
    "cp odd": "cpodd", "cp even": "cpeven", "b to k": "btok", "b to s": "btos",
    "b to c": "btoc", "s to d": "stod", "b s": "bsmeson", "b d": "bdmeson",
    "b meson": "bmeson", "b mesons": "bmeson", "b decay": "bmeson decay",
    "b decays": "bmeson decay", "b mixing": "bmeson mixing", "b to kemiss": "btok emiss",
}
_ALIAS_RE = re.compile(r"\b(?:" + "|".join(sorted(_ALIASES, key=len, reverse=True)) + r")\b")
_PHRASES = {"dark matter", "cosmic ray", "rare decay", "dark energy"}
_TEX = re.compile(r"\\(?:mathrm|textrm|operatorname|text|mathbf|mathcal|mathsf|mathbb|rm|left|right|overline|bar|sqrt|hat|bf|frac|displaystyle)\b")


def _fold(text):
    return "".join(ch for ch in unicodedata.normalize("NFKD", text.lower())
                   if not unicodedata.combining(ch))


def _tokens(text):
    s = _TEX.sub(" ", _fold(text or "")).translate(_GREEK)
    s = re.sub(r"\\(?:long)?rightarrow\b|→|->", " to ", s)
    s = _ALIAS_RE.sub(lambda m: _ALIASES[m[0]], " ".join(re.findall(r"[a-z0-9]+", s)))
    words = []
    for w in s.split():
        if len(w) < 2 or w.isdigit() or len(w) > 40:
            continue
        if w in _CASE or w in ("species", "series", "physics", "cosmos", "gas"):
            pass
        elif w.endswith("ies") and len(w) > 4:
            w = w[:-3] + "y"
        elif w.endswith(("sses", "ches", "xes", "shes")):
            w = w[:-2]
        elif len(w) > 3 and w.endswith("s") and not w.endswith(("ss", "is", "us", "as", "ics")):
            w = w[:-1]
        if w not in _STOP:
            words.append(w)
    return words


def _terms(words):
    yield from words
    for a, b in zip(words, words[1:]):
        if a != b:
            yield a + " " + b


def _features(p):
    # Titles have disproportionate information content. Repetition saturates.
    counts = Counter()
    for field, gain in (("title", 2.4), ("abstract", 1.0)):
        for t, n in Counter(_terms(_tokens(p.get(field)))).items():
            counts[t] += gain * (1 + math.log(n))
    return counts


def _unit(v):
    length = math.sqrt(sum(x * x for x in v.values())) or 1
    return {t: x / length for t, x in v.items()}


def _id(p):
    return re.sub(r"v\d+$", "", str(p.get("id") or "").lower().removeprefix("arxiv:"))


def _date(p):
    ds = str(p.get("date") or "")[:10]
    try:
        return date.fromisoformat(ds + {4: "-07-01", 7: "-15"}.get(len(ds), ""))
    except ValueError:
        return None


def _weight(p, today, half_life):
    issued = _date(p)
    # A slow component preserves older lines of work. Downweight large collaborations.
    age = max(0, (today - issued).days / 365.25) if issued else 4
    x = age / half_life
    return (0.82 * 2 ** -x + 0.18 * 2 ** (-x / 4)) * min(1, (10 / max(1, len(p.get("authors") or []))) ** 0.6)


def _author(name):
    if "," in name:
        last, first = name.split(",", 1)
        name = first + " " + last
    return re.findall(r"[^\W\d_]+", _fold(name))


def _matches(wanted, actual):
    if not wanted or not actual or wanted[-1] != actual[-1]:
        return False
    if len(wanted) == 1:
        return True
    if len(actual) == 1:
        return False
    return wanted[0] == actual[0] or ((len(wanted[0]) == 1 or len(actual[0]) == 1)
                                      and wanted[0][0] == actual[0][0])


def _common(v, ref):
    """Select non-overlapping human-readable terms shared with one specific work."""
    terms = [t for t in v if t in ref and t not in _WEAK and not t.endswith("ly")]
    def importance(term):
        return v[term] * ref[term] * (4 if " " in term else 1)
    terms.sort(key=importance, reverse=True)
    words, labels = set(), []
    for term in terms:
        if labels and importance(term) < 0.18 * importance(terms[0]):
            break
        parts = term.split()
        if words.intersection(parts) or (all(w in _WEAK for w in parts)
                                        and term not in _PHRASES):
            continue
        labels.append(" ".join(_CASE.get(w, w) for w in parts))
        words.update(parts)
        if len(labels) == 2:
            break
    return labels


def _excerpt(abstract, focus):
    """Return one intact sentence. Do not generate claims beyond the abstract."""
    s = " ".join((abstract or "").split())
    sentences = re.split(r"(?<!e\.g\.)(?<!i\.e\.)(?<! et al\.)(?<=[.!?])\s+(?=[A-Z$\\])", s)
    def merit(sentence):
        terms = dict.fromkeys(_terms(_tokens(sentence)))
        topical = sum(focus.get(t, 0) for t in terms)
        claim = bool(re.search(r"\b(?:show|find|obtain|conclude|demonstrate|establish|predict|measure|propose|derive|report)\b", sentence, re.I))
        return (0.1 + topical + 0.18 * claim) * min(1, len(sentence) / 75, 265 / (len(sentence) or 1))
    return max(sentences, key=merit)


def rank(papers, works, *, topics, authors, seeds, feedback, half_life):
    """Return copies ordered by unrounded affinity. All inputs are read-only.

    Use a shared inverse document frequency model for the issue and the
    library. Sparse postings avoid an exhaustive pairwise similarity matrix.
    """
    if not papers:
        return []
    years = max(0.25, float(half_life))
    today = max((_date(p) or date.min for p in papers + works), default=date.min)
    if today == date.min:
        today = date.today()
    topics = [(q, _tokens(q)) for q in topics if q.strip()]
    wanted = [_author(a) for a in authors]
    refs = [(p, "work") for p in works] + [(p, "seed") for p in seeds]
    refs += [(p, "like" if p["vote"] > 0 else "dislike") for p in feedback if p.get("vote")]
    ids = [_id(p) for p, _ in refs]
    # A month can span tens of thousands of abstracts. Always retain the
    # reference vectors, but reconstruct large candidate sets one at a time
    # after computing global frequencies, preserving the same score scale.
    ref_features = [_features(p) for p, _ in refs]
    cached = [_features(p) for p in papers] if len(papers) <= 1000 else None
    def candidates():
        return iter(cached) if cached is not None else map(_features, papers)

    df = Counter(t for doc in ref_features for t in doc)
    df.update(t for doc in candidates() for t in doc)
    # Damp singleton phrases: a document's many unique phrases should not
    # swamp the handful of concepts it actually shares with other papers.
    size = len(refs) + len(papers)
    for t, n in df.items():
        df[t] = min(4.0, 1 + math.log((size + 1) / (n + 1))) * (
            0.36 if t in _WEAK or (" " in t and n == 1) else 1.0)

    def vector(doc):
        return _unit({t: x * df[t] for t, x in doc.items()})

    vectors = [vector(doc) for doc in ref_features]
    del ref_features
    postings = defaultdict(list)
    center, categories, colleagues = Counter(), Counter(), Counter()
    occurrences = Counter()
    weights = []
    for i, (p, kind) in enumerate(refs):
        v = vectors[i]
        for t, x in v.items():
            postings[t].append((i, x))
        w = _weight(p, today, years) if kind == "work" else 1
        weights.append(w)
        if kind != "work":
            continue
        for t, x in v.items():
            center[t] += w * x
        for cat in p.get("categories") or []:
            categories[cat] += w
        if len(p.get("authors") or []) <= 20:
            for name in p.get("authors") or []:
                key = _author(name)
                if len(key) > 1:
                    k = (key[0][0], key[-1])
                    colleagues[k] += w
                    occurrences[k] += 1
    center = _unit(center)
    peak = max(categories.values(), default=0) or 1

    def recommend(p, v):
        dots = defaultdict(float)
        for t, x in v.items():
            for i, y in postings.get(t, ()):
                dots[i] += x * y
        nearest = {}
        pid = _id(p)
        for i, sim in dots.items():
            kind = refs[i][1]
            if pid and pid == ids[i] and kind != "seed":
                continue
            strength = sim * math.sqrt(weights[i])
            if strength > nearest.get(kind, (0, None))[0]:
                nearest[kind] = (strength, i)
        work, wi = nearest.get("work", (0, None))
        seed, si = nearest.get("seed", (0, None))
        like, li = nearest.get("like", (0, None))
        dislike, _ = nearest.get("dislike", (0, None))
        portfolio = sum(x * center.get(t, 0) for t, x in v.items())
        category = max((categories[c] / peak for c in p.get("categories") or []), default=0)
        points = 1.65 * portfolio + 1.9 * work + 0.028 * category
        points += 2.25 * seed + 1.65 * (like - dislike)
        reasons, related, lead, focus = [], [], "", {}
        topic_matches = []
        for label, tokens in topics:
            if tokens and all(t in v for t in tokens):
                exact = all(t in v for t in _terms(tokens))
                topic_matches.append((1 if exact else 0.65, label, tokens))
        if topic_matches:
            strength, label, tokens = max(topic_matches)
            points += 0.54 * strength + min(0.16, 0.08 * (len(topic_matches) - 1))
            focus.update({t: 0.55 for t in tokens})
            reasons.append(f"Topic · {label}")
            lead = f"The abstract or title matches your topic “{label}”."
        coauthor = (0, "")
        for name in p.get("authors") or []:
            key = _author(name)
            if any(_matches(q, key) for q in wanted):
                points += 0.66
                reasons.append(f"Followed author · {name}")
                lead = lead or f"{name}, an author you follow, is on this paper."
                break
            if len(key) > 1:
                k = key[0][0], key[-1]
                if occurrences[k] >= 2:
                    coauthor = max(coauthor, (colleagues[k], name))
        else:
            if coauthor[0] > 0.35:
                points += 0.12 * min(1, coauthor[0] / 2)
                reasons.append(f"Coauthor match · {coauthor[1]}")
                lead = lead or f"{coauthor[1]} matches a name in your publication history."

        for strength, i, kind in sorted([(work, wi, "work"), (seed, si, "seed"),
                                          (like, li, "like")], key=lambda row: row[0], reverse=True):
            if strength < (0.035 if kind == "work" else 0.075) or i is None:
                continue
            other = refs[i][0]
            labels = _common(v, vectors[i])
            if not labels or not other.get("title"):
                continue
            if not focus:
                focus = {t: x for t, x in v.items() if t in vectors[i]}
            if kind == "like":
                reasons.append("Similar to a paper you liked")
                source = "a paper you liked"
            else:
                if any(r["title"] == other["title"] for r in related):
                    continue
                related.append({k: other.get(k) or "" for k in ("id", "title", "date")})
                prefix = "Reference" if kind == "seed" else "Shared terms"
                reasons.append(prefix + " · " + ", ".join(labels))
                year = _date(other)
                source = ("a reference paper" if kind == "seed" else
                          (f"your {year.year} paper" if year else "one of your papers"))
            if not lead:
                lead = f"This paper shares “{'” and “'.join(labels)}” with {source} “{other['title']}”."
        if dislike > 0.09 and dislike > like:
            reasons.append("Similar to a paper you downranked")
        if not reasons and category:
            reasons.append("Subject in your publication history")
        excerpt = _excerpt(p.get("abstract"), focus or v)
        digest = "\n\n".join(filter(None, (lead, excerpt)))
        score = round(100 * (1 - math.exp(-1.35 * max(0, points))))
        return points, dict(p, score=score, reasons=reasons, related=related, digest=digest)

    results = [recommend(p, vector(doc)) for p, doc in zip(papers, candidates())]
    return [p for _, p in sorted(results, key=lambda row: row[0], reverse=True)]
