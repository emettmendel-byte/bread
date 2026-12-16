# Task 2: Reflect

**Yours:** `Views/ReflectView.swift`, plus new files. **Mockup:** `Reflect.dc.html`.

This is the feature that sets bRead apart: a voice note of about 30 seconds becomes a short dated note.

- **Record** to `VoiceNoteStore.newRecordingURL()`, with a live level meter, a timer and re-record. 30 seconds is a guide; pick a sensible hard limit. Handle interruptions such as phone calls.
- **Transcribe on device** with Apple's Speech framework, live if practical. Check the current API in Apple's docs, including downloading the language model. Never fall back to server recognition without asking the user.
- **Summarize on device** with Foundation Models and guided generation: a short title and 1 to 4 points, addressed to the reader as "you". Put the model behind a small protocol so tests can use a fake.
- **Hard rule:** summarize only what the reader said. Never add facts, plot or quotes from the book, even if the model knows it. Don't put the book's title in the prompt unless it is needed to spell names. Say very little when the reader said very little.
- **When Apple Intelligence is unavailable** (old device, turned off, model downloading), still save the recording and transcript. Use the first words of the transcript as the title and leave `points` empty. No cloud AI and no API keys.
- Let the reader check and edit the title, points and transcript before Done. Then save one `SessionNote`.
- Skip saves nothing and deletes the recording. So does re-record for the old file. If there is a recording, confirm before discarding it. Don't lose a recording when transcription fails.
- If microphone or speech access is denied, explain it, link to Settings and let the reader type instead.

Don't build search, playback in the Notes tab, or chat with notes.

**Tests:** the fallback title, the note built from a fake summarizer, the unavailable-model path, and cleanup on Skip and re-record. Say plainly which parts the Simulator couldn't check.
