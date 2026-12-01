StudyBuddy

Study by voice. Learn at your pace.

StudyBuddy is a voice-first study assistant in Urdu and English, built for blind and visually impaired students in Pakistan. A student speaks a question and hears a verified answer, studies notes and videos, takes a quiz with marks, and dictates ideas to get a finished assignment PDF.

• University: Kinnaird College for Women University (KCWU)
• Course / Instructor: Artificial Intelligence/ Dr. Sidra Zafar.
• Group members: Zainab Sarwar, Afsheen Irshad, Fatima Hassan 

1. Project description

Problem. Blind and visually impaired students in Pakistan have few Urdu-ready study tools, and general AI tools often give unverified answers and do not read well in Urdu.

Solution. A mobile app with a voice-first interface. Every answer comes only from found sources, and a second check removes any claim the sources do not support. If an answer cannot be verified, the app says so.

2. Features

Feature
What it does
Tutor
Ask any study question by voice or text. Get a short spoken answer with one simple example, listed sources and related videos. Off-topic questions are politely refused.
Study + Quiz
Read or listen to revision notes, watch suggested videos, then take a 5-question quiz by voice or text. Each answer is marked correct, partly correct or wrong. Result: marks out of 10, percentage, grade and a review of every answer. Notes can be saved as a PDF.
Assignment writing
Dictate ideas in parts and check the text after each part. The app organises them into a title, introduction, body and conclusion, reads the draft aloud, accepts change requests and exports a PDF in Urdu or English.
Textbook upload
Add a PDF or a PDF link. Tutor, Study and Assignment use it first, then fall back to the web. The PDF name is shown in the app and it can be removed.
Accessibility
Voice input and output, large buttons, high contrast, adjustable text size with whole-app panning when magnified, voice commands.
Urdu support
Urdu and English voice, right-to-left layout and right-to-left Urdu PDFs.

3. Technologies

• App: Godot 4.2 (GDScript), exported to Android
• Backend: Python, FastAPI, uvicorn (run in Google Colab, exposed with a Cloudflare tunnel)
• AI and data services: Google Gemini (answers, notes, quiz, grading, embeddings), Groq Whisper (speech to text), Tavily (web search), Google Books API, YouTube Data API
• Voice output: edge-tts, with gTTS as fallback
• PDF: pypdf (read), fpdf2 and uharfbuzz (create, including Urdu)
• Textbook search: text chunks and Gemini embeddings compared with numpy (RAG)

4. Repository structure

godot/        the app (open this folder in Godot 4.2 or newer)
  scripts/      app code (main.gd, screens/, api.gd, store.gd, i18n.gd, ...)
  scenes/       main scene
  fonts/        app fonts
backend/      the server that does the AI work
  server.py             API endpoints
  studybuddy_core.py    AI, search, voice and PDF logic
  StudyBuddy_Server.ipynb   Colab notebook that starts the server
  requirements.txt
colab_test/   Colab test notebook
design/       design screens (reference)

5. Setup instructions

Requirements

• A Google account (Colab) and API keys for Gemini, Google (Books + YouTube), Groq and Tavily
• Godot 4.2 or newer
• For a phone build: Android SDK, JDK and Godot export templates

Step 1: Start the backend

1. Open backend/StudyBuddy_Server.ipynb in Google Colab.
2. In Colab Secrets (key icon) add: GEMINI_API_KEY, GOOGLE_API_KEY, GROQ_API_KEY, TAVILY_API_KEY.
3. Upload studybuddy_core.py, server.py, urdu_font.ttf and DejaVuSans.ttf from backend/ into the Colab /content folder.
4. Run the cells one by one. In Step 3 choose a password (APP_PASSWORD).
5. Copy the address it prints (https://....trycloudflare.com).

Step 2: Run the app

1. Open Godot, import godot/project.godot and wait for the first import.
2. Press F5 to run on the computer.
3. In the app open Settings > Connection, paste the address and password, then tap Test connection.
4. Allow the microphone when asked.

Step 3 (optional): Android phone

1. Godot: Editor > Manage Export Templates > Download, then set up the Android SDK and JDK in Editor Settings > Export > Android.
2. Project > Export > Add Android, tick INTERNET and RECORD_AUDIO.
3. Connect the phone (USB debugging on) and run from Godot, or export an APK.
4. Paste the address and password again in the app Settings.

6. How to use

1. Choose Urdu or English.
2. Enter your course (by voice or text) and optionally add a textbook PDF or link.
3. On Home choose Tutor, Study + Quiz or Assignment. Tap Speak once to record and again to stop.
4. Use Change course / textbook on Home to change the course or add or remove a PDF.

7. Notes and limitations

• The Colab address changes every time the server restarts, so paste the new one in Settings. A restart also clears the uploaded textbook.
• Scanned PDFs without selectable text cannot be read (no OCR).
• The server keeps one language and course at a time, so it is designed for one user at a time.
• Urdu text in the app should be reviewed by an Urdu speaker (see godot/scripts/i18n.gd).
• Never commit API keys. Keep them in Colab Secrets.
