# SymptomBridge

**An AI assistant for clinicians: the patient's whole story, organised, before and during the visit.**

> **It assists, it doesn't diagnose.** SymptomBridge organises what the patient says and suggests what the clinician may want to look at. It never gives a diagnosis and never decides: every clinical decision stays with the healthcare professional.

Some diagnoses take months or years, not because anyone gets it wrong, but because the story is scattered: a little tiredness at one visit, headaches at the next, a rash months later. No single consultation looks alarming. Doctors can't hold every past visit in mind, and patients don't know which details matter.

SymptomBridge captures the patient's story, before the visit or by listening during it, and lays it out for the clinician: red flags to look at, hypotheses to consider, questions that could rule things out, tests and treatment to consider, and the pattern across visits. Suggestions, for the clinician to accept or set aside.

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

## Why now

The research of the last few months points the same way:

- **AI is only as good as the story it gets.** In a 2026 study, a large language model recognised primary immunodeficiency in 96 % of histories written by physicians, but in only 33 % when patients described their own symptoms ([PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC13648762)). Vague, scattered, autoimmune-type complaints are exactly where it fails. SymptomBridge turns the patient's words into a structured story, and keeps it across visits.
- **AI can spot slow diagnoses earlier.** In *Nature Medicine* (December 2026), an open reasoning model for rare diseases ranked the final diagnosis in its top five before clinicians had documented any suspicion of it in 61 % of retrospective cases, and improved physicians' accuracy in a randomised trial ([RaDaR](https://www.nature.com/articles/s41591-026-04765-0)).
- **The pre-visit works.** Google tested its conversational AI, AMIE, as a pre-visit history taker: physicians found it helpful to prepare the visit in 33 of 44 cases ([overview](https://glassboxmedicine.com/2026/12/01/bleeding-edge-clinical-ai-agents-avatars-and-replacing-doctors/)). Hospitals in Shanghai already use AI pre-consultation, with doctors required to verify every suggestion ([PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC13398553/)).
- **Private, capable models are here.** Google's open MedGemma 2 (December 2026) runs on a single GPU in a hospital's own servers, or on a laptop or phone with no connection at all ([Google](https://research.google/blog/introducing-medgemma-2-our-most-capable-open-model-for-health-ai-developers/)).

## Try it in two minutes

1. Open the [demo](https://margaridafpereira.github.io/symptombridge/?demo&lang=en) and sign in as the **family doctor**, or as the **rheumatologist**, who only sees the patients in his care.
2. Open any patient waiting. Emergencies come first; **Inês Ferreira** shows the pattern over time, after thirteen months of scattered complaints.
3. Tap **History** to see the patient's timeline, then open a report and export it as FHIR.
4. Back on the home screen, start a pre-visit, or tap **Demo** to watch a made-up patient answer by themselves.

## From prototype to hospital

Health data asks for more than a prototype needs. Here, the clinicians, the access rules and the audit log run in the browser to show the design; they are not security. What a real deployment needs behind it is laid out below and in [db/schema.sql](db/schema.sql): a server-side database in the EU, institutional sign-in, access enforced by the database itself, an append-only audit log and a model that never sees who the patient is.

| | Today | In a real deployment |
|---|---|---|
| **What the AI model sees** | Only the clinical story. Names, health and tax numbers, phones, emails, dates and postcodes are stripped on the device before every model call ([engine/lib/src/privacy.dart](engine/lib/src/privacy.dart)); the rules on the device still read everything. | A model under a data processing agreement, hosted in the EU or in the institution's own cloud, with no training on patient data and no retention. |
| **Anonymisation** | Identifiers stay off the model, as above. | Pseudonymous patient IDs end to end: the identity lives only in the clinical record. De-identified data for evaluation and improvement. |
| **Who sees which patient** | Two made-up clinicians, a family doctor and a rheumatologist, each seeing only the patients in their care. Emergency access opens all of them, with a reason, and is logged. | Institutional single sign-on with two factors. Role-based access: each clinician sees the patients under their care (their service, their appointments), patients only their own data, and emergency "break-glass" access always logged. |
| **Traceability** | An access log in the app: who opened, saved, printed or exported what, and every call to the AI model with its size, per clinician. Kept in the browser, so it can be cleared. | An audit log of every read, change and export: who, when, which patient. Every model call logged with the model version, the size of the request and its cost, per clinician and per service, with alerts on unusual access. |
| **Database** | The browser, on one device. The real schema, with access rules and the audit log, is in [db/schema.sql](db/schema.sql). | A server-side database in the EU, encrypted at rest and in transit, separated per institution, with backups, retention rules and the GDPR rights (access, correction, erasure). |
| **Clinical record** | Reports export as FHIR R4, with SNOMED CT codes. | FHIR APIs into SClínico and hospital systems. |
| **Regulation** | Not a medical device (see the disclaimer at the end). | Classification and certification under the EU Medical Device Regulation, a data protection impact assessment, and monitoring after launch. |
| **The model** | Gemini's free tier. | MedGemma 2 inside the institution (see below), evaluated on how patients actually talk. |

## Next steps and ideas

**Next: MedGemma 2, so no patient data leaves the hospital.** The model sits behind a single interface ([engine/lib/src/understanding.dart](engine/lib/src/understanding.dart)), so swapping Gemini for MedGemma 2 is one new implementation:

- **in the hospital:** the 26B model on the institution's own servers (one GPU), behind the same Worker-style API;
- **on the device:** the small E4B model on a tablet in the waiting room, so the pre-visit works offline and nothing leaves it;
- **both measured** on the same evaluation sets, including the one written to break it, before and after.

**Next: an API and a real database.** An API between the app and a server-side database ([db/schema.sql](db/schema.sql)), with the institution's sign-in, so the access rules and the log are enforced where they can't be bypassed, and records can be shared between devices.

**Wishes and ideas:**

- **A second look when the pattern fires.** When complaints cross body systems over months, ask a rare-disease reasoning model, such as the open RaDaR, for what to rule out, shown apart and marked as a suggestion.
- **Tests in order of value.** Rank the tests to consider by what they would change and what they cost, as sequential-diagnosis research does ([MAI-DxO](https://ainewsround.com/blog/microsoft-ai-diagnosis-study-mai-dxo-beat-doctors-83-to-36-on-hard-cases-what-it-does-and-doesnt-prove)).
- **SClínico.** FHIR APIs into the Portuguese national clinical record, so the report lands where the next doctor will read it.
- **The story in the patient's hands.** A patient view of their own timeline, to bring to any doctor.

## Under the hood

- **Engine** ([engine/](engine)), pure Dart: findings, red flags, hypotheses, tests and treatment, and the pattern over time, from rules and an explicit knowledge base.
- **App** ([app/](app)), Flutter Web: the pre-visit, the clinician's panel, history, reports and FHIR export.
- **Worker** ([worker/worker.js](worker/worker.js)), Cloudflare: keeps the Gemini and ElevenLabs keys off the browser. Voice setup is in [docs/voice-agent.md](docs/voice-agent.md).

```bash
cd engine && dart test            # rules, evaluation sets, report in eval/report.md
cd ../app && flutter run -d chrome
```

## Disclaimer

SymptomBridge is a portfolio prototype. It is not a medical device and must not be used with real patients or real health data: every patient in it is made up. Its suggestions are decision support for qualified healthcare professionals, who remain responsible for every clinical decision.
