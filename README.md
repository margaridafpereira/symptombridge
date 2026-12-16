# SymptomBridge

**The right questions at the right time, and the whole story in front of the doctor.**

Some diagnoses take months or years, not because anyone gets it wrong, but because the story is scattered: a little tiredness at one visit, headaches at the next, a rash months later. No single consultation looks alarming. Doctors can't hold every past visit in mind, and patients don't know which details matter.

SymptomBridge captures the patient's story, before the visit or by listening during it, and turns it into what the clinician needs: red flags, hypotheses to consider, the next questions to ask, tests and treatment to consider, and the pattern across visits.

**▶ [Try the demo](https://margaridafpereira.github.io/symptombridge/?demo&lang=en)** (made-up patients, one tap to sign in as a clinician) · [em português](https://margaridafpereira.github.io/symptombridge/?demo)

![SymptomBridge end to end: a pre-visit typed in, sent to the doctor, the clinician's panel with a pattern over time, the visit going on, the report and the timeline](docs/walkthrough.gif)

In a hurry? [The seven steps in 25 seconds](docs/demo.gif).

## Before, during and across visits

**Before the visit.** At home or in the waiting room, the patient answers a short interview by voice or text. Safety questions come first, and the patient never sees a diagnosis: if something is urgent, they're told what to do, never why. The clinician receives it ahead of time, with the most urgent cases at the top.

**During the visit.** One view, so no detail is missed: red flags highlighted, every symptom in the patient's own words, and for each hypothesis what supports it, what argues against it, which questions to ask next and the tests and treatment to consider. The app keeps listening, and the panel follows the conversation.

**Across visits.** Every pre-visit and report goes into a history that follows the patient, with a symptom timeline coloured by body system. When complaints keep coming back, or keep crossing body systems over months, the clinician sees it: *consider a common cause, such as autoimmune disease, and referral.* That's the question slow diagnoses are waiting for.

## Why it's different

- **Nothing to take on trust.** Every finding shows the exact words it came from.
- **Safety by design.** Red flags come from simple, auditable clinical rules. The AI model can add what the rules missed, never remove what they found, and every addition must quote the transcript.
- **Private by default.** Names, health numbers, phones and other identifiers are stripped on the device before anything reaches the AI model.
- **Any model.** The language model sits behind a single interface. The demo runs on Gemini's free tier; it's built to run on stronger, specialised clinical models.
- **Ready for the record.** Reports export as HL7 FHIR R4, with findings coded in SNOMED CT, and print as PDF.
- **Voice first, in European Portuguese and English.** Speech recognition, an ElevenLabs voice agent for the pre-visit, and Scribe to transcribe a whole consultation.
- **Measured honestly.** It's tested against cases written to break it, and the results are published, misses included.

## Try it in two minutes

1. Open the [demo](https://margaridafpereira.github.io/symptombridge/?demo&lang=en) and tap **Demo: sign in**.
2. Open any patient waiting. Emergencies come first; **Inês Ferreira** shows the pattern over time, after thirteen months of scattered complaints.
3. Tap **History** to see the patient's timeline, then open a report and export it as FHIR.
4. Back on the home screen, start a pre-visit, or tap **Demo** to watch a made-up patient answer by themselves.

## Where it stands

A working prototype, not a medical device. Clinical rules cover the most common presenting complaints, with red flags drawn from widely taught discriminators.

## From prototype to hospital

Health data asks for more than a demo needs. What's already in place, and what a real deployment would add:

| | In the demo today | In a real deployment |
|---|---|---|
| **What the AI model sees** | Only the clinical story. Names, health and tax numbers, phones, emails, dates and postcodes are stripped on the device before every model call ([engine/lib/src/privacy.dart](engine/lib/src/privacy.dart)); the rules on the device still read everything. | A model under a data processing agreement, hosted in the EU or in the institution's own cloud, with no training on patient data and no retention. |
| **Anonymisation** | Identifiers stay off the model, as above. | Pseudonymous patient IDs end to end: the identity lives only in the clinical record. De-identified data for evaluation and improvement. |
| **Who sees which patient** | A shared demo code. | Institutional single sign-on with two factors. Role-based access: each clinician sees the patients under their care (their service, their appointments), patients only their own data, and emergency "break-glass" access always logged. |
| **Traceability** | Not recorded. | An audit log of every read, change and export: who, when, which patient. Every model call logged with the model version, the size of the request and its cost, per clinician and per service, with alerts on unusual access. |
| **Database** | The browser, on one device. | A server-side database in the EU, encrypted at rest and in transit, separated per institution, with backups, retention rules and the GDPR rights (access, correction, erasure). |
| **Clinical record** | Reports export as FHIR R4, with SNOMED CT codes. | FHIR APIs into SClínico and hospital systems. |
| **Regulation** | Not a medical device. | Classification and certification under the EU Medical Device Regulation, a data protection impact assessment, and monitoring after launch. |
| **The model** | Gemini's free tier. | A stronger clinical model, evaluated on how patients actually talk. |

## Under the hood

- **Engine** ([engine/](engine)), pure Dart: findings, red flags, hypotheses, tests and treatment, and the pattern over time, from rules and an explicit knowledge base.
- **App** ([app/](app)), Flutter Web: the pre-visit, the clinician's panel, history, reports and FHIR export.
- **Worker** ([worker/worker.js](worker/worker.js)), Cloudflare: keeps the Gemini and ElevenLabs keys off the browser. Voice setup is in [docs/voice-agent.md](docs/voice-agent.md).

```bash
cd engine && dart test            # rules, evaluation sets, report in eval/report.md
cd ../app && flutter run -d chrome
```
