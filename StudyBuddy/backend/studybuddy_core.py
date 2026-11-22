# ===================== StudyBuddy backend core =====================
# All the AI logic. server.py imports this file. No Colab, no input(), no audio display.
import os, io, re, csv, json, time, asyncio, threading, html
import numpy as np
import requests
from datetime import datetime
from google import genai
from google.genai import types
from googleapiclient.discovery import build
from pypdf import PdfReader
from gtts import gTTS
try:
    import edge_tts
except Exception:
    edge_tts = None
try:
    from fpdf import FPDF
    from fpdf.enums import XPos, YPos
except Exception:
    FPDF = None

# ===================== SETTINGS =====================
HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = ["models/gemini-4-hydrogen", "models/gemini-2.5-flash", "models/gemini-flash-latest",
          "models/gemini-flash-lite-latest", "models/gemini-pro-latest"]
GEMMA_MODELS = ["models/gemma-4-26b-a4b-it", "models/gemma-4-31b-it"]
GROQ_LLM = "openai/gpt-oss-120b"
GROQ_STT = "whisper-large-v3"
FONT_FILE = os.path.join(HERE, "urdu_font.ttf")      # the Urdu font you upload and rename
EMBED_MODEL = "gemini-embedding-001"
LATIN_FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
LOG_FILE = os.path.join(HERE, "unhandled_log.csv")
DEBUG = False
# ====================================================

# Clean output: hides status lines that start with "(" unless DEBUG is True
import builtins
_print = builtins.print
def print(*a, **k):
    s = " ".join(str(x) for x in a)
    if not DEBUG and s.lstrip().startswith("("):
        return
    _print(*a, **k)

def secret(name):
    return os.environ.get(name)

client = genai.Client(api_key=secret("GEMINI_API_KEY"))
GKEY = secret("GOOGLE_API_KEY")
TAVILY_KEY = secret("TAVILY_API_KEY")
GROQ_KEY = secret("GROQ_API_KEY")
books_api = build("books", "v1", developerKey=GKEY)
yt_api = build("youtube", "v3", developerKey=GKEY)

state = {"lang": "English", "course": "general studies", "voice": True, "how": ""}
BOOK = {}

class Resp:
    def __init__(self, text): self.text = text

MSG = {
    "Urdu": {
        "off": "میں صرف پڑھائی سے متعلق سوالات میں مدد کر سکتا ہوں۔ کیا ہم پڑھائی جاری رکھیں؟",
        "fail": "میں اس جواب کی تصدیق نہیں کر سکا۔ براہِ کرم اپنے استاد سے پوچھیں یا کسی مستند ذریعے سے تصدیق کریں۔",
        "q": "سوال", "refs": "حوالہ جات",
        "note": "یہ مسودہ طالب علم کے اپنے خیالات سے اسٹڈی بڈی کی مدد سے تیار کیا گیا ہے۔ جمع کرانے سے پہلے اسے ضرور پڑھ لیں۔",
    },
    "English": {
        "off": "I can only help with study questions. Shall we continue studying?",
        "fail": "I couldn't verify this. Please ask your teacher or check an official source.",
        "q": "Question", "refs": "References",
        "note": "This draft was prepared with StudyBuddy from the student's own ideas. Please read it carefully before submitting.",
    },
}

# ===================== AI calls with backups =====================
def skippable(e):
    s = str(e)
    return any(x in s for x in ("429", "500", "503", "404", "RESOURCE_EXHAUSTED", "UNAVAILABLE", "NOT_FOUND", "overloaded"))

DOWN = {}   # model name -> time until which it is skipped

def groq_chat(prompt, system=None, json_out=False):
    msgs = ([{"role": "system", "content": system}] if system else []) + [{"role": "user", "content": prompt}]
    for use_json in ([True, False] if json_out else [False]):
        body = {"model": GROQ_LLM, "messages": msgs, "temperature": 0.2}
        if use_json:
            body["response_format"] = {"type": "json_object"}
        for attempt in range(2):
            r = requests.post("https://api.groq.com/openai/v1/chat/completions",
                              headers={"Authorization": "Bearer " + GROQ_KEY}, json=body, timeout=90)
            if r.status_code == 429 and attempt == 0:
                time.sleep(12); continue
            break
        if r.status_code == 400 and use_json:
            continue
        r.raise_for_status()
        out = r.json()["choices"][0]["message"]["content"]
        return re.sub(r"^```(?:json)?|```$", "", out.strip()).strip()
    raise RuntimeError("Groq failed")

def txt(r):
    try:
        return (r.text or "").strip()
    except Exception:
        return ""

def gen(prompt, system=None, tools=None, json_out=False, models=None):
    order = list(models or MODELS)
    if not tools:   # Gemma is not used for Google Search calls
        order += [m for m in GEMMA_MODELS if m not in order]
    last = "all Google models are at their limit"
    for m in order:
        if DOWN.get(m, 0) > time.time():
            continue
        is_gemma = "gemma" in m.lower()
        try:
            if is_gemma:   # Gemma: no system instruction / JSON mode
                p = f"{system}\n\n{prompt}" if system else prompt
                if json_out:
                    p += "\n\nReturn only valid JSON, no markdown fences."
                r = client.models.generate_content(
                    model=m, contents=p, config=types.GenerateContentConfig(temperature=0.2))
                if json_out:
                    return Resp(re.sub(r"^```(?:json)?|```$", "", txt(r)).strip())
                return r
            cfg = types.GenerateContentConfig(
                system_instruction=system, tools=tools, temperature=0.2,
                response_mime_type="application/json" if json_out else None)
            return client.models.generate_content(model=m, contents=prompt, config=cfg)
        except Exception as e:
            last = str(e)[:150]
            if skippable(e) or is_gemma:
                DOWN[m] = time.time() + 300
            else:
                raise
    if tools:
        raise RuntimeError("Gemini search unavailable: " + last)
    if GROQ_KEY and GROQ_LLM:
        try:
            return Resp(groq_chat(prompt, system, json_out))
        except Exception as e:
            last = "Groq: " + str(e)[:150]
    raise RuntimeError("All AIs are busy. Please wait a minute and try again. " + last)

def review_call(prompt):
    """Second reviewer: a different model (Groq) when available."""
    if GROQ_KEY and GROQ_LLM:
        try:
            return groq_chat(prompt, json_out=True)
        except Exception:
            pass
    order = [MODELS[1], MODELS[0]] if len(MODELS) > 1 else MODELS
    return txt(gen(prompt, json_out=True, models=order))

# ===================== Urdu quality =====================
GLOSSARY = {   # starter terms: ask an Urdu teacher to check and add more
    "photosynthesis": "ضیائی تالیف", "cell": "خلیہ", "energy": "توانائی",
    "equation": "مساوات", "speed": "رفتار", "density": "کثافت",
}
def glossary_text():
    return "; ".join(f"{k} = {v}" for k, v in GLOSSARY.items())

AR_FIX = {"ي": "ی", "ى": "ی", "ك": "ک", "ة": "ہ"}
def clean_urdu(t):
    for a, b in AR_FIX.items():
        t = t.replace(a, b)
    return re.sub(r"[*#_`>]+", "", t).strip()

def urdu_ok(t):
    if re.search(r"[\u0900-\u097F]", t):
        return False
    outside = re.sub(r"\([^)]*\)", "", t)
    urdu = len(re.findall(r"[\u0600-\u06FF]", outside))
    latin = len(re.findall(r"[A-Za-z]", outside))
    return urdu > 0 and latin <= 0.1 * urdu

def log(q, reason):
    new = not os.path.exists(LOG_FILE)
    with open(LOG_FILE, "a", newline="", encoding="utf-8-sig") as f:
        w = csv.writer(f)
        if new:
            w.writerow(["time", "question", "reason"])
        w.writerow([datetime.now().isoformat(timespec="seconds"), q, reason])

SPELL = None
def spell_hints(text):
    global SPELL
    if SPELL is False:
        return ""
    try:
        if SPELL is None:
            from LughaatNLP import LughaatNLP
            SPELL = LughaatNLP()
        fn = getattr(SPELL, "corrected_sentence_spelling", None)
        if not fn:
            SPELL = False
            return ""
        hints = []
        for s in re.split(r"[۔\n]", text):
            s = s.strip()
            if len(s) < 4:
                continue
            c = fn(s, 60)
            if isinstance(c, str) and c.strip() and c.strip() != s:
                hints.append(f"{s}  =>  {c.strip()}")
        return "\n".join(hints[:8])
    except Exception:
        SPELL = False
        return ""

def urdu_polish(text, deep=True):
    """Editor pass; if deep, also a spell-checker hint and an independent reviewer pass."""
    text = clean_urdu(text)
    if not text:
        return text
    hints = spell_hints(text) if deep else ""
    hint_txt = ("\nA spell checker suggested these possible errors (check each yourself, they may be wrong):\n" + hints + "\n") if hints else ""
    for _ in range(2):
        out = clean_urdu(txt(gen(f"""You are an expert Pakistani Urdu editor. Edit the text below.
- Correct spelling (imla), grammar, gender agreement and punctuation (۔ and ،).
- Use standard Pakistani Urdu as in school and university books. Replace Hindi or Sanskrit words with proper Urdu words.
- Use only Urdu letters (ی ک ہ ے ھ). Never Arabic ي ك ة and never Devanagari.
- Keep English technical terms in brackets. Keep numbers, formulas and names exactly.
- Use these approved terms: {glossary_text()}
- Do NOT add, remove or change any facts. Return only the corrected text.
{hint_txt}
TEXT:
{text}""")))
        if out and urdu_ok(out):
            text = out
            break
        text = out or text
    if deep:
        try:
            raw = review_call(f"""You are a second, independent Pakistani Urdu proofreader. Find only DEFINITE mistakes in this Urdu text: spelling (imla), wrong letters, wrong spacing between words, grammar or gender errors, Hindi words, wrong punctuation.
Return JSON like {{"fixes":[{{"wrong":"exact words copied from the text","right":"corrected words"}}]}}. Each "wrong" must be copied exactly from the text and be short (a word or short phrase). If there are no definite mistakes return {{"fixes":[]}}.

TEXT:
{text}""")
            d = json.loads(raw)
            fixes = d.get("fixes", []) if isinstance(d, dict) else []
            n = 0
            for f in fixes[:15]:
                if not isinstance(f, dict):
                    continue
                w, r_ = f.get("wrong"), f.get("right")
                if isinstance(w, str) and isinstance(r_, str) and w != r_ and 0 < len(w) <= 40 and w in text:
                    cand = clean_urdu(text.replace(w, r_, 1))
                    if urdu_ok(cand):
                        text = cand
                        n += 1
            if n:
                log(f"(double check) {n} fixes applied", "urdu reviewer corrections")
        except Exception:
            pass
    if not urdu_ok(text):
        log(text[:80], "urdu quality check failed")
    return text

def system():
    base = f"""You are StudyBuddy, a study assistant for blind and visually impaired students in Pakistan.
Student's course: {state['course']}.
Output language: {state['lang']}. The student may write in Urdu, English or Roman Urdu, but always answer in {state['lang']}.
- Study-only: explain concepts, help with homework, test prep and assignments. Refuse anything else in one polite sentence.
- Your answers are read aloud: short clear sentences, no markdown symbols, no tables. Never refer to things the student cannot see; describe any diagram, table or graph in words.
- Never invent facts, books, quotes or links."""
    if state["lang"] == "Urdu":
        base += f"""
URDU RULES:
- Write in standard Pakistani Urdu, the kind used in school and university textbooks. Do not use Hindi or Sanskrit words.
- Use only Urdu letters (ی ک ہ ے ھ). Never Arabic ي ك ة, never Devanagari.
- Use Urdu punctuation: ۔ and ،
- Keep key English technical terms in brackets after the Urdu term, for example: ضیائی تالیف (Photosynthesis).
- Use these approved terms exactly: {glossary_text()}
- Keep sentences short and simple. Keep numbers, formulas and names exactly."""
    return base

# ===================== voice =====================
VOICES = {"Urdu": "ur-PK-UzmaNeural", "English": "en-US-JennyNeural"}

def run_async(coro):
    box = {}
    def runner():
        loop = asyncio.new_event_loop()
        try:
            box["v"] = loop.run_until_complete(coro)
        except Exception as e:
            box["e"] = e
        finally:
            loop.close()
    t = threading.Thread(target=runner)
    t.start(); t.join()
    if "e" in box:
        raise box["e"]
    return box.get("v")

def speech_text(t):
    t = re.sub(r"https?://\S+", "", t)
    t = re.sub(r"[*#_`>\[\]]+", "", t)
    return t.strip()[:4000]

def transcribe(data, filename, lang_code):
    if not (GROQ_KEY and GROQ_STT):
        raise RuntimeError("Voice input needs the Groq key and the Whisper model name.")
    form = {"model": GROQ_STT, "temperature": "0"}
    if lang_code:
        form["language"] = lang_code
    r = requests.post("https://api.groq.com/openai/v1/audio/transcriptions",
                      headers={"Authorization": "Bearer " + GROQ_KEY},
                      files={"file": (filename, data)}, data=form, timeout=120)
    r.raise_for_status()
    t = r.json().get("text", "").strip()
    if re.search(r"[\u0900-\u097F]", t):
        t = txt(gen("Convert this Hindi-script text into Urdu script. Keep the meaning exactly. Return only the text.\n\n" + t)) or t
    return clean_urdu(t) if lang_code == "ur" else t

def classify(text):
    try:
        r = txt(gen(f"Student's course: {state['course']}\nMessage: {text}\nReturn JSON with two keys: \"study\" (true if this is a study or academic request such as explaining a concept, homework, test prep, assignment help or a school or university subject; false otherwise) and \"topic\" (a 2 to 6 word English search topic for this message, including the subject).", json_out=True))
        d = json.loads(r)
        if isinstance(d, list):
            d = d[0]
        s = d.get("study", True)
        if isinstance(s, str):
            s = s.strip().lower() == "true"
        return bool(s), (d.get("topic") or text)
    except Exception:
        return True, text

# ===================== books and PDFs =====================
def chunk(t, size=1200, overlap=200):
    t = re.sub(r"\s+", " ", t)
    return [t[i:i + size] for i in range(0, len(t), size - overlap)]

def embed(texts, task="RETRIEVAL_DOCUMENT"):
    out = []
    for i in range(0, len(texts), 50):
        batch = texts[i:i + 50]
        for attempt in range(4):
            try:
                r = client.models.embed_content(model=EMBED_MODEL, contents=batch,
                                                config=types.EmbedContentConfig(task_type=task))
                break
            except Exception as e:
                if attempt == 3 or not skippable(e):
                    raise
                time.sleep(15)
        out += [emb.values for emb in r.embeddings]
        time.sleep(1)
    return out

def make_book(title, text):
    chunks = chunk(text)[:400]
    try:
        vecs = embed(chunks)
    except Exception as e:
        print("Could not read it:", str(e)[:200])
        return False
    BOOK.update(title=title, chunks=chunks, vecs=np.array(vecs))
    return True

def fetch_pdf_text(url, max_pages=150, max_mb=20):
    try:
        r = requests.get(url, timeout=40, headers={"User-Agent": "Mozilla/5.0"})
        r.raise_for_status()
        if len(r.content) > max_mb * 1_000_000 or not r.content[:5].startswith(b"%PDF"):
            return ""
        return "\n".join((p.extract_text() or "") for p in PdfReader(io.BytesIO(r.content)).pages[:max_pages])
    except Exception as e:
        print("(Could not read PDF:", str(e)[:100], ")")
        return ""

def load_pdf_url(url):
    text = fetch_pdf_text(url)
    if len(text.strip()) < 200:
        return False
    from urllib.parse import unquote
    name = unquote(url.split("?")[0].rstrip("/").split("/")[-1])
    name = re.sub(r"\.pdf$", "", name, flags=re.I).replace("_", " ").replace("-", " ").strip()
    return make_book(name[:60] or "Online PDF", text)

def book_search(q):
    qv = np.array(embed([q], "RETRIEVAL_QUERY")[0])
    M = BOOK["vecs"]
    sims = M @ qv / (np.linalg.norm(M, axis=1) * np.linalg.norm(qv) + 1e-9)
    return [BOOK["chunks"][i] for i in sims.argsort()[::-1][:5]]

def best_chunks(topic, text, k=3):
    words = {w for w in re.findall(r"\w+", topic.lower()) if len(w) > 3}
    parts = chunk(text)
    parts.sort(key=lambda c: -sum(w in c.lower() for w in words))
    return parts[:k]

# ===================== online research =====================
def tavily_search(query):
    if not TAVILY_KEY:
        return []
    try:
        r = requests.post("https://api.tavily.com/search",
                          headers={"Authorization": "Bearer " + TAVILY_KEY},
                          json={"query": query, "search_depth": "basic", "max_results": 5}, timeout=30)
        r.raise_for_status()
        return r.json().get("results", [])
    except Exception as e:
        print("(Tavily problem:", str(e)[:120], ")")
        return []

def web_gather(question, topic):
    notes, cites = "", []
    try:   # 1) Google Search through Gemini
        r = gen(f"Find reliable factual information to answer this study question.\nCourse: {state['course']}\nTopic: {topic}\nQuestion: {question}\nWrite concise factual notes using only what you find. If you find nothing reliable, write exactly NOTHING.",
                tools=[types.Tool(google_search=types.GoogleSearch())])
        notes = txt(r)
        if notes.upper().startswith("NOTHING"):
            notes = ""
        gm = getattr(r.candidates[0], "grounding_metadata", None)
        if notes and gm and gm.grounding_chunks:
            for c in gm.grounding_chunks:
                if c.web:
                    cites.append(f"{c.web.title} ({c.web.uri})")
    except Exception as e:
        print("(Gemini search problem:", str(e)[:150], ")")
    try:   # 2) Google Books
        items = books_api.volumes().list(q=topic, maxResults=3).execute().get("items", [])
        for it in items:
            v = it["volumeInfo"]
            snip = it.get("searchInfo", {}).get("textSnippet") or (v.get("description") or "")[:500]
            snip = re.sub(r"<[^>]+>", "", snip or "")
            if snip:
                notes += f"\n[Book: {v.get('title')}] {snip}"
                cites.append(f"{v.get('title')} (Google Books)")
    except Exception as e:
        print("(Google Books problem:", str(e)[:150], ")")
    results = tavily_search(topic)   # 3) Tavily: backup search + PDF finder
    if not any(".pdf" in x.get("url", "").lower() for x in results):
        results += tavily_search(topic + " filetype:pdf")
    pdfs = 0
    for x in results:
        url, title = x.get("url", ""), (x.get("title") or x.get("url", ""))
        if ".pdf" in url.lower() and pdfs < 2:
            text = fetch_pdf_text(url)
            if text.strip():
                pdfs += 1
                notes += f"\n[PDF: {title}] " + " ... ".join(best_chunks(topic, text))
                cites.append(f"{title} ({url})")
                continue
        snippet = (x.get("content") or "")[:600]
        if snippet:
            notes += f"\n[Web: {title}] {snippet}"
            cites.append(f"{title} ({url})")
    cites = list(dict.fromkeys(cites))
    if len(notes.strip()) > 40 and cites:
        return notes.strip(), cites
    return None, []

def find_context(q, topic):
    if BOOK:
        try:
            yield "\n\n".join(book_search(q)), [BOOK["title"]]
        except Exception as e:
            print("(Book search problem:", str(e)[:150], ")")
    ctx, cites = web_gather(q, topic)
    if ctx:
        yield ctx, cites

def first_context(q, topic):
    for ctx, cites in find_context(q, topic):
        return ctx, cites
    return None, []

# ===================== grounded answer + verification =====================
def grounded_answer(question, ctx, style):
    draft = txt(gen(f"SOURCES:\n{ctx}\n\nSTUDENT QUESTION: {question}\n\nTASK: {style}\nAnswer using the facts in the SOURCES. Do not add facts that are not in the SOURCES. Only if the SOURCES contain nothing relevant to the question, reply exactly: UNSUPPORTED.", system()))
    if not draft or draft.upper().startswith("UNSUPPORTED"):
        return None
    chk = txt(gen(f"SOURCES:\n{ctx}\n\nANSWER:\n{draft}\n\nRemove only the claims the SOURCES clearly do not support. Keep everything that is supported, even if worded differently. Reply exactly UNSUPPORTED only if the SOURCES support none of the answer. Otherwise return the answer in the same language and format, nothing else."))
    if not chk or chk.upper().startswith("UNSUPPORTED"):
        return None
    return urdu_polish(chk, deep=True) if state["lang"] == "Urdu" else chk

# ===================== videos and PDF =====================
def get_videos(topic):
    try:
        q = topic + (" explained in Urdu" if state["lang"] == "Urdu" else " explained")
        r = yt_api.search().list(q=q, part="snippet", type="video", maxResults=4,
                                 relevanceLanguage="ur" if state["lang"] == "Urdu" else "en",
                                 safeSearch="strict").execute()
        return [(html.unescape(it["snippet"]["title"]), "https://www.youtube.com/watch?v=" + it["id"]["videoId"])
                for it in r.get("items", [])]
    except Exception as e:
        print("(Video search problem:", str(e)[:120], ")")
        return []

PDF_ERROR = ""

def _find_fonts(paths):
    return [x for x in paths if x and os.path.exists(x)]

def _pdf_text(t):
    t = str(t).replace("\u200b", "").replace("\ufeff", "")
    return "".join(ch for ch in t if (ch == "\n" or ch >= " ") and ord(ch) <= 0xFFFF)

def make_pdf(title, paragraphs, refs, filename, urdu):
    global PDF_ERROR
    PDF_ERROR = ""
    if FPDF is None:
        PDF_ERROR = "fpdf2 is not installed on the server (pip install fpdf2)"; return None
    latin = _find_fonts([os.path.join(HERE, "DejaVuSans.ttf"), LATIN_FONT,
                         "/usr/share/fonts/dejavu/DejaVuSans.ttf", "/usr/share/fonts/TTF/DejaVuSans.ttf",
                         "/content/DejaVuSans.ttf"])
    urdu_font = _find_fonts([FONT_FILE])
    attempts = []   # (font file, use Urdu text shaping)
    if urdu and urdu_font:
        attempts += [(urdu_font[0], True), (urdu_font[0], False)]
    if latin:
        attempts.append((latin[0], False))
    if not urdu and urdu_font:
        attempts.append((urdu_font[0], False))
    if not attempts:
        PDF_ERROR = "no font file on the server (upload DejaVuSans.ttf and urdu_font.ttf next to server.py)"; return None
    m = MSG["Urdu" if urdu else "English"]
    for fpath, shaping in attempts:
        try:
            pdf = FPDF()
            pdf.set_auto_page_break(True, margin=15)
            pdf.add_page()
            pdf.add_font(family="main", style="", fname=fpath)
            if latin and fpath != latin[0]:
                pdf.add_font(family="lat", style="", fname=latin[0])
                pdf.set_fallback_fonts(["lat"])
            if shaping:
                pdf.set_text_shaping(use_shaping_engine=True, direction="rtl", script="arab")
            align = "R" if urdu else "L"
            def block(text, size, h, al):
                pdf.set_font("main", size=size)
                pdf.set_x(pdf.l_margin)
                pdf.multi_cell(0, h, _pdf_text(text), align=al, new_x=XPos.LMARGIN, new_y=YPos.NEXT)
            block(title or "StudyBuddy", 20, 12, "C"); pdf.ln(3)
            block(m["note"], 11, 8, align); pdf.ln(4)
            for p in paragraphs:
                if str(p).strip():
                    block(str(p).strip(), 14, 9, align); pdf.ln(2)
            if refs:
                pdf.ln(4)
                block(m["refs"], 15, 10, align)
                for i, rf in enumerate(refs[:8], 1):
                    block(f"{i}. {rf}", 10, 7, align)
            pdf.output(filename)
            return filename
        except Exception as e:
            PDF_ERROR = (type(e).__name__ + ": " + str(e))[:200]
            print("(PDF attempt failed:", PDF_ERROR, ")")
    return None
