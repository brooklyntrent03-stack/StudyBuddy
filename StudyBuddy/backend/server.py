# ===================== StudyBuddy API server =====================
# The Android app talks to this file. It uses studybuddy_core.py for all AI work.
import os, io, json, uuid
from fastapi import FastAPI, UploadFile, File, Form, Header, HTTPException
from fastapi.responses import FileResponse
from pydantic import BaseModel
from pypdf import PdfReader
import studybuddy_core as sb

app = FastAPI(title="StudyBuddy API")
PER_Q = 2   # marks per quiz question
TUTOR_STYLE = "Write ONE clear paragraph (6 to 10 short sentences) that explains the answer to a student, with one simple example. Plain text only."
NOTES_STYLE = "Make short revision notes: 6 to 10 numbered points covering the key ideas, one short sentence each. Plain text only, no markdown symbols, easy to listen to."


def guard(token):
    """The app must send the password in the 'x-token' header."""
    pw = os.environ.get("APP_TOKEN")
    if pw and token != pw:
        raise HTTPException(401, "Wrong token")


def setup(lang, course):
    sb.state["lang"] = "Urdu" if lang == "Urdu" else "English"
    sb.state["course"] = course or "general studies"


def refuse(kind, q):
    m = sb.MSG[sb.state["lang"]]
    if kind == "off":
        sb.log(q, "off-topic")
        return {"status": "off_topic", "message": m["off"]}
    sb.log(q, "unverified")
    return {"status": "unverified", "message": m["fail"]}


class Ask(BaseModel):
    question: str
    lang: str = "English"
    course: str = "general studies"

class GradeReq(BaseModel):
    question: str
    reference: str
    answer: str
    lang: str = "English"
    course: str = "general studies"

class DraftReq(BaseModel):
    topic: str
    ideas: list[str]
    lang: str = "English"
    course: str = "general studies"

class ReviseReq(BaseModel):
    draft: str
    change: str
    lang: str = "English"
    course: str = "general studies"

class PdfReq(BaseModel):
    title: str
    paragraphs: list[str]
    sources: list[str] = []
    lang: str = "English"

class SpeakReq(BaseModel):
    text: str

class UrlReq(BaseModel):
    url: str


@app.get("/")
def home():
    return {"ok": True, "name": "StudyBuddy"}


@app.post("/tutor")
def tutor(a: Ask, x_token: str = Header(None)):
    guard(x_token); setup(a.lang, a.course)
    ok, topic = sb.classify(a.question)
    if not ok:
        return refuse("off", a.question)
    for ctx, cites in sb.find_context(a.question, topic):
        ans = sb.grounded_answer(a.question, ctx, TUTOR_STYLE)
        if ans:
            vids = [{"title": t, "url": u} for t, u in sb.get_videos(topic)]
            return {"status": "ok", "answer": ans, "videos": vids, "sources": cites[:6]}
    return refuse("unverified", a.question)


@app.post("/study")
def study(a: Ask, x_token: str = Header(None)):
    guard(x_token); setup(a.lang, a.course)
    ok, topic = sb.classify(a.question)
    if not ok:
        return refuse("off", a.question)
    ctx, cites, notes = None, [], None
    for c_ctx, c_cites in sb.find_context(a.question, topic):   # textbook first, then the web
        notes = sb.grounded_answer(a.question, c_ctx, NOTES_STYLE)
        if notes:
            ctx, cites = c_ctx, c_cites
            break
    if not notes:
        return refuse("unverified", a.question)
    pts = [x.strip().lstrip("0123456789.)-: ") for x in notes.splitlines() if x.strip()]
    vids = [{"title": t, "url": u} for t, u in sb.get_videos(topic)]
    quiz = []
    try:
        prompt = f"""SOURCES:
{ctx}

Write 5 quiz questions about '{topic}' that can be answered using ONLY the SOURCES. Return a JSON object with one key "questions": a list of objects, each with "q" (the question) and "a" (a short reference answer). Write both in {sb.state['lang']}."""
        d = json.loads(sb.txt(sb.gen(prompt, sb.system(), json_out=True)))
        for x in (d["questions"] if isinstance(d, dict) else d)[:5]:
            if isinstance(x, dict) and (x.get("q") or x.get("question")):
                q = x.get("q") or x.get("question")
                if sb.state["lang"] == "Urdu":
                    q = sb.urdu_polish(q, deep=False)
                quiz.append({"q": q, "a": x.get("a") or x.get("answer") or ""})
    except Exception:
        pass
    return {"status": "ok", "notes": pts, "videos": vids, "sources": cites[:6], "quiz": quiz}


@app.post("/grade")
def grade(g: GradeReq, x_token: str = Header(None)):
    guard(x_token); setup(g.lang, g.course)
    if not g.answer.strip() or g.answer.strip().lower() == "skip":
        return {"verdict": "WRONG", "marks": 0, "feedback": g.reference}
    r = sb.txt(sb.gen(f"""Question: {g.question}
Reference answer: {g.reference}
Student answer: {g.answer}
The first line of your reply must be exactly one English word: CORRECT, PARTLY or WRONG. Then give one or two sentences of feedback in {sb.state['lang']}, explaining any mistake.""", sb.system()))
    first, _, rest = r.partition(chr(10))
    f1 = first.strip().upper()
    verdict = "CORRECT" if f1.startswith("CORRECT") else "PARTLY" if f1.startswith("PARTLY") else "WRONG"
    fb = rest.strip() or first
    if sb.state["lang"] == "Urdu":
        fb = sb.urdu_polish(fb, deep=False)
    marks = {"CORRECT": PER_Q, "PARTLY": PER_Q / 2, "WRONG": 0}[verdict]
    return {"verdict": verdict, "marks": marks, "feedback": fb}


@app.post("/assignment/draft")
def draft(d: DraftReq, x_token: str = Header(None)):
    guard(x_token); setup(d.lang, d.course)
    ideas = chr(10).join(d.ideas)
    _, topic = sb.classify(d.topic)
    ctx, cites = sb.first_context(d.topic, topic)
    src = ctx or "NO VERIFIED SOURCES. Do not add any facts that the student did not say. Only organise and polish their wording."
    text = sb.txt(sb.gen(f"""TOPIC: {d.topic}
STUDENT'S OWN IDEAS (dictated):
{ideas}

SOURCES:
{src}

TASK: Write a well-organised assignment draft in {sb.state['lang']}, built on the student's own ideas: a title on the first line, a short introduction, 2 to 4 body paragraphs and a conclusion. Keep the student's ideas and viewpoint as the backbone. You may add supporting facts ONLY from the SOURCES. Plain text only, no markdown symbols, no bullet points.""", sb.system()))
    if not text:
        return {"status": "failed", "message": sb.MSG[sb.state["lang"]]["fail"]}
    text = sb.txt(sb.gen(f"""STUDENT IDEAS:
{ideas}

SOURCES:
{src}

DRAFT:
{text}

Remove any factual claim in the DRAFT that is in neither the STUDENT IDEAS nor the SOURCES. Keep everything else, including the first-line title. Return only the corrected draft.""")) or text
    if sb.state["lang"] == "Urdu":
        text = sb.urdu_polish(text, deep=True)
    return {"status": "ok", "draft": text, "sources": (cites or [])[:6]}


@app.post("/assignment/revise")
def revise(r: ReviseReq, x_token: str = Header(None)):
    guard(x_token); setup(r.lang, r.course)
    new = sb.txt(sb.gen(f"""DRAFT:
{r.draft}

STUDENT'S CHANGE REQUEST: {r.change}

Apply only this change. Do not add new facts. Return the full corrected draft only.""", sb.system()))
    if new and sb.state["lang"] == "Urdu":
        new = sb.urdu_polish(new, deep=True)
    return {"status": "ok", "draft": new or r.draft, "sources": []}


@app.post("/transcribe")
def transcribe(file: UploadFile = File(...), lang_code: str = Form("en"), x_token: str = Header(None)):
    guard(x_token)
    return {"text": sb.transcribe(file.file.read(), file.filename or "voice.m4a", lang_code)}


@app.post("/speak")
def speak(s: SpeakReq, x_token: str = Header(None)):
    guard(x_token)
    text = sb.speech_text(s.text)
    urdu = sum(1536 <= ord(c) <= 1791 for c in text) > 10   # counts Urdu/Arabic letters
    path = f"/tmp/{uuid.uuid4().hex}.mp3"
    try:
        if not sb.edge_tts:
            raise RuntimeError("edge-tts not installed")
        sb.run_async(sb.edge_tts.Communicate(text, sb.VOICES["Urdu" if urdu else "English"]).save(path))
    except Exception:
        sb.gTTS(text=text, lang="ur" if urdu else "en").save(path)
    return FileResponse(path, media_type="audio/mpeg")


@app.post("/pdf")
def pdf(p: PdfReq, x_token: str = Header(None)):
    guard(x_token)
    try:
        out = sb.make_pdf(p.title, p.paragraphs, p.sources, f"/tmp/{uuid.uuid4().hex}.pdf", p.lang == "Urdu")
    except Exception as e:
        raise HTTPException(500, "PDF failed: " + (type(e).__name__ + ": " + str(e))[:150])
    if not out:
        raise HTTPException(500, "PDF failed: " + (sb.PDF_ERROR or "unknown error"))
    return FileResponse(out, media_type="application/pdf", filename="studybuddy.pdf")


@app.get("/book/status")
def book_status(x_token: str = Header(None)):
    guard(x_token)
    return {"ok": True, "has_book": bool(sb.BOOK), "title": sb.BOOK.get("title", "")}


@app.post("/book/remove")
def book_remove(x_token: str = Header(None)):
    guard(x_token)
    sb.BOOK.clear()
    return {"ok": True}


@app.post("/book")
def book(file: UploadFile = File(...), x_token: str = Header(None)):
    guard(x_token)
    text = chr(10).join((p.extract_text() or "") for p in PdfReader(io.BytesIO(file.file.read())).pages)
    if len(text.strip()) < 200:
        return {"ok": False, "text": "This PDF has no readable text."}
    name = (file.filename or "Book").rsplit(".", 1)[0]
    ok = sb.make_book(name, text)
    return {"ok": ok, "text": "Ready" if ok else "Could not read it", "title": name if ok else ""}


@app.post("/book/url")
def book_url(u: UrlReq, x_token: str = Header(None)):
    guard(x_token)
    ok = sb.load_pdf_url(u.url)
    return {"ok": bool(ok), "text": "Ready" if ok else "Could not read this PDF", "title": sb.BOOK.get("title", "") if ok else ""}
