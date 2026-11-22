# StudyBuddy (Godot app + backend)

Folders
- godot/       the app (open this in Godot 4.2 or newer)
- backend/     the server that does the AI work (run it in Colab)
- colab_test/  the Colab test notebook
- design/      the old Stitch screens (for reference)

## Run it (5 steps)
1. Start the backend: open backend/StudyBuddy_Server.ipynb in Colab, upload studybuddy_core.py, server.py and urdu_font.ttf, set APP_PASSWORD in Step 3, run it, and copy the address it prints (https://....trycloudflare.com).
2. Open Godot 4.2 or newer. Import godot/project.godot and wait for the first import to finish.
3. Press F5 (Run).
4. In the app tap Settings (bottom right) > Connection. Paste the address and your password, then tap Test connection.
5. Allow the microphone when asked. Tap Speak once to start recording and again to stop.

## Phone (Android)
1. Godot: Editor > Manage Export Templates > download. Install the Android SDK and JDK as Godot asks (Editor Settings > Export > Android).
2. Project > Export > Add Android. Tick the permissions INTERNET and RECORD_AUDIO.
3. Plug in the phone (USB debugging on) and click the Android icon at the top right of Godot to run on it, or export an APK.
4. In the app Settings paste the address and password again.

## Notes
- The Colab address changes every time the server restarts. Paste the new one in Settings.
- Urdu text in the app needs review by an Urdu teacher (see scripts/i18n.gd).
- PDFs: on a PC they open in your PDF viewer. On Android they are copied to the Download folder if the phone allows it.
- Godot does not give TalkBack the way a normal Android app does. The app is built to be used by voice: the big Speak button, spoken answers and voice commands (see Settings > Voice commands).
