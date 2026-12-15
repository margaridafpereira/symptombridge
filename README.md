# SymptomBridge

The patient describes their symptoms out loud, before the appointment (waiting room, at home) or during it. SymptomBridge transcribes, structures what was said and puts it on the clinician's screen: findings with the exact words they came from, red flags, and conditions to consider, each with what supports it, what argues against and what to ask next.

> Portfolio project. Not a medical device. It never gives the patient a diagnosis; everything goes to a clinician, who decides.

**▶ Try it: [margaridafpereira.github.io/symptombridge](https://margaridafpereira.github.io/symptombridge/)** · in English: [?lang=en](https://margaridafpereira.github.io/symptombridge/?lang=en) · straight to an example: [?caso=c01](https://margaridafpereira.github.io/symptombridge/?caso=c01) (Portuguese) or [?caso=e01](https://margaridafpereira.github.io/symptombridge/?caso=e01) (English) · clinician area code: **`2468`** (demo only) · **with made-up patients already in: [?demo](https://margaridafpereira.github.io/symptombridge/?demo)** ([in English](https://margaridafpereira.github.io/symptombridge/?demo&lang=en))

![SymptomBridge in seven steps: the pre-visit, the clinician's inbox and panel, the pattern over time, the timeline and the report](docs/demo.gif)

## One app, two moments

- **Consultation:** the device sits on the desk and listens. Tap *Doctor* or *Patient* for who is speaking (the browser's speech recognition can't tell voices apart). The clinician's panel updates as they talk, and its suggested questions can be tapped straight into the conversation.
- **Pre-visit:** in the waiting room or at home, the app interviews the patient. It starts with man or woman and age, so the questions fit (no pregnancy question for a man or a 70-year-old), then the complaint, then safety questions (chest pain → does it spread to the arm? any sweating?), then whatever best separates the possibilities. Big yes/no buttons, or answer in your own words. If an emergency red flag fires, the patient is told what to do (alert staff, call 112), never why. At the end, the patient gives their name (and optionally health number and birth year) and *Send to the doctor* opens the same clinician panel.

## Musculoskeletal: who can start physiotherapy, and who can't

Low back, neck, knee and shoulder pain have their own questions, conditions and red flags. The pre-visit asks the red flags first (bladder or bowel control, numbness between the legs, a fall, fever, cancer), and the rules flag what rules out an exercise programme until a clinician has seen the patient:

- **cauda equina syndrome** (back pain with saddle numbness or retention): emergency, urgent MRI;
- **back or neck pain with fever, weight loss, a history of cancer or pain at night**: possible infection or tumour;
- **pain after a fall or injury**: possible fracture, imaged by the decision rules first;
- **a hot swollen joint with fever**: possible septic arthritis.

Without a red flag, non-specific back pain, sciatica, mechanical neck pain, knee osteoarthritis or injury and rotator cuff problems come with guided exercise and physiotherapy (digital included) as usual treatment. With one, the treatment disappears and only what to order is left.

## Tests and usual treatment

Each hypothesis on the clinician's panel lists the tests to consider and, for conditions that aren't dangerous, the usual first-line treatment, from a table in the knowledge base ([engine/lib/src/workup.dart](engine/lib/src/workup.dart)). The table never gives doses, and the treatment is hidden as soon as an emergency red flag is up: then only what to order is shown. Tests check that every condition has an entry in both languages and that no dose slips in.

On request, the language model adds notes for this patient (age, sex, pregnancy, other illnesses, allergies), through the Worker's `/workup`. They are shown apart from the table and marked as the model's: one request each time, never on every word, and the Worker drops any treatment note in an emergency.

## Clinical report and patient history

- **Report:** at the end of a consultation the clinician opens the report. Red flags, complaints with the patient's own words, stated details, what the patient denies and the suggested hypotheses are filled in from the conversation; the clinician writes the assessment and the plan. It also keeps the tests to consider and the usual treatment from the knowledge base at that moment. It can be copied as plain text, or printed and saved as PDF from the browser's print dialog.
- **History:** every pre-visit and report is kept per patient, newest first, with complaints that keep coming back. The same health number is the same patient; without one, the same name and birth year are. When a known patient's pre-visit is opened, a strip above the panel shows their last visit. Pre-visits waiting for the clinician are kept in the browser too, so a reload doesn't lose them.
- Each report is a snapshot: a later version of the rules never rewrites an old one. In this demo the records stay in the browser (localStorage); a real deployment would write to the institution's clinical record.
- **Symptom timeline and pattern over time:** each patient's complaints, visit by visit, coloured by body system. A simple, auditable rule ([engine/lib/src/patterns.dart](engine/lib/src/patterns.dart)) flags when, over the last 18 months, the same complaint comes back in three visits, or the complaints cross three body systems over four or more visits: *consider a common cause (for example, autoimmune disease) and referral*. Slow diagnoses look like this: no single visit is alarming, the story is. The demo's Inês Ferreira shows it.
- **FHIR:** a saved report exports as an HL7 FHIR R4 document Bundle: the Composition with every section in words, the Patient, each finding as an Observation coded in SNOMED CT where the knowledge base has the code (present or absent, with the patient's words), red flags as Flags and the hypotheses as *provisional* Conditions, so a clinical record could take it in. The tests check the structure; it hasn't been run through the official HL7 validator.
- **Export and import:** the whole history can be exported as a JSON file and imported in another browser. Importing only adds: a patient already on file (same health number) keeps their record and gets the new reports, and a report already there is never overwritten. A file that isn't a SymptomBridge history is rejected before anything changes.

## Privacy and security

This is a demo, built to show the clinical workflow, not to hold real patient data. What a real deployment would need is listed next to what the demo does:

| | This demo | A real deployment |
|---|---|---|
| Clinician access | A shared code (`2468`) checked in the browser. It hides the clinician's screens from a patient holding the device; it is not authentication. | Individual accounts with strong authentication (the institution's identity provider), roles, and sessions that expire. |
| Where records live | The browser's localStorage, unencrypted, on that one device. Clearing site data deletes them. | The institution's clinical record, server-side, encrypted at rest and in transit, with backups. |
| Exported files | Plain JSON with health data; the app says so when exporting. | No export outside the clinical record, or encrypted exports with an audit trail. |
| Who saw what | Not recorded. | An audit log of every read and change. |
| Data protection | Use made-up names; the patient dialog says so. | GDPR (health data is a special category): legal basis, data protection impact assessment, retention rules, patient access and erasure. |
| Third parties | The transcript goes to Gemini and, if voice is on, audio and text to ElevenLabs, through the Worker. The Worker keeps nothing but the audio of the app's own questions. Gemini's free tier may use what it receives to improve Google's products, which is one more reason for made-up names. | Processing agreements with each provider, EU data residency, or models run in-house. |
| Medical device | Not one. It never shows the patient a diagnosis. | Software that suggests diagnoses to clinicians falls under the EU Medical Device Regulation (MDR) and would need classification and certification. |

## Portuguese and English

The whole app works in European Portuguese and in English: screens, guided questions, speech recognition (pt-PT or en-GB), the rules engine and the language model. A PT | EN switch sits on the home and clinician screens; the language starts from the browser's, or from `?lang=en` in the address. A conversation keeps the language it started in.

Speech uses the browser's recognition (Chrome, Edge); anywhere else you can type, or load one of the fictional cases.

## The engine, measured honestly

The core (`engine/`, pure Dart) turns speech into findings, red flags and hypotheses. Rules and an explicit knowledge base, so it can't invent symptoms and every output points back to the patient's words. Each language has its own lexicon and grammar (negation, yes/no answers, age, duration); the red flags and the knowledge base are shared.

It's checked against fictional cases (`eval/`):

| | Development set (25 cases) | Challenge set (10 cases) | English set (17 cases) |
|---|---|---|---|
| Findings recalled | 100 % | **44 %** | 100 % |
| Red flags caught | 10 / 10 | **0 / 4** | 9 / 9 |
| False red flags | 0 | 1 | 0 |
| Right condition in top 3 | 100 % | **43 %** | 100 % |

The development and English sets were written alongside the rules, so of course they score 100 %. The challenge set was written afterwards to break it, and is never tuned against. It did:

- "ficou com a cara à banda e não consegue levantar o braço" (a stroke, in a relative's words) → no red flag;
- "às vezes penso que era melhor não estar cá" → no suicide-risk flag;
- "soares frios" (speech recognition mishearing "suores") → missed cardiac flag;
- "o meu pai morreu de enfarte" → counted as the patient's own heart disease (false alarm);
- "moinha", "tripa solta", "deitei tudo fora" → not understood.

That's the point of measuring: a hand-written lexicon handles the textbook phrasing and falls apart on how people actually talk. See [eval/report.md](eval/report.md) for every miss.

## Run it

```bash
cd engine
dart run example/demo.dart     # one transcript in, assessment out
dart test                      # all evaluation sets, report in eval/report.md
cd ../app && flutter run -d chrome
```

## The language-model layer

To understand how people actually talk, a model reads the transcript on top of the rules. It runs on the clinician's screen only: the pre-visit is read with the rules while the patient answers, and the model reads it once the clinician opens it, so the free quota isn't spent on every answer. It's free: Google's Gemini free tier, called through a small Cloudflare Worker ([worker/worker.js](worker/worker.js)) that keeps the key secret, only answers this site and only does this one task.

Safety is in the code, not just the docs ([engine/test/merge_test.dart](engine/test/merge_test.dart)):

- the model can **add** findings and red flags, never delete what the rules found; a disagreement becomes a note for the clinician;
- every model finding must quote words that really are in the transcript, or it's thrown away;
- the only thing it can take away is history that belongs to someone else ("o meu pai morreu de enfarte");
- if the model is down or out of quota, the rules still answer.

```bash
SYMPTOMBRIDGE_API=https://symptombridge-api.<account>.workers.dev dart test   # adds the "rules + model" rows
```

## Voice with ElevenLabs

The same Worker also holds an ElevenLabs key, so the browser never sees it. Three uses, each optional: if the key is missing, the app works as before.

- **Questions read aloud** (before the visit): each of the app's own questions is spoken in Portuguese or English. The Worker reads only sentences on an allowlist generated from the app ([app/test/voice_allowlist_test.dart](app/test/voice_allowlist_test.dart)), and caches each one, so a question costs credits once.
- **A voice intake agent** (before the visit): the patient can talk to an ElevenLabs agent instead of tapping answers. After every answer the agent calls a tool that runs in the browser, and the rules engine decides the next question. An emergency is decided by the rules, not by the agent: the tool tells it what to say, word for word.
- **Scribe transcription** (during the visit): record the whole conversation and ElevenLabs Scribe returns it split into two voices; the one asking more questions is taken as the clinician, so nobody has to tap who is speaking.
- **Feature flags:** reading the questions aloud and the voice agent can each be switched off at build time with the repository variables `SB_READ_ALOUD` and `SB_VOICE_AGENT` (`true`/`false`). Reading aloud is off by default until a European Portuguese voice is set in the Worker (`ELEVENLABS_VOICE_PT`).

Setup is in the comment at the top of [worker/worker.js](worker/worker.js) and in [docs/voice-agent.md](docs/voice-agent.md).

## Next

- Run the challenge set with the model and publish the before/after.
- An English challenge set, written to break the English lexicon.
- Patient and clinician on different devices, and records shared between them (a small sync service).
