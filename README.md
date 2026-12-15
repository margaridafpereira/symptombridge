# SymptomBridge

**The right questions at the right time, and the whole story in front of the doctor.**

Some diagnoses take months or years, not because anyone gets it wrong, but because the story is scattered: a little tiredness at one visit, headaches at the next, a rash months later. No single consultation looks alarming. Doctors can't hold every past visit in mind, and patients don't know which details matter.

SymptomBridge captures the patient's story, before the visit or by listening during it, and turns it into what the clinician needs: red flags, hypotheses to consider, the next questions to ask, tests and treatment to consider, and the pattern across visits.

**▶ [Try the demo](https://margaridafpereira.github.io/symptombridge/?demo&lang=en)** (made-up patients, one tap to sign in as a clinician) · [em português](https://margaridafpereira.github.io/symptombridge/?demo)

![SymptomBridge in seven steps: the pre-visit, the clinician's inbox and panel, the pattern over time, the timeline and the report](docs/demo.gif)

## Before, during and across visits

**Before the visit.** At home or in the waiting room, the patient answers a short interview by voice or text. Safety questions come first, and the patient never sees a diagnosis: if something is urgent, they're told what to do, never why. The clinician receives it ahead of time, with the most urgent cases at the top.

**During the visit.** One view, so no detail is missed: red flags highlighted, every symptom in the patient's own words, and for each hypothesis what supports it, what argues against it, which questions to ask next and the tests and treatment to consider. The app keeps listening, and the panel follows the conversation.

**Across visits.** Every pre-visit and report goes into a history that follows the patient, with a symptom timeline coloured by body system. When complaints keep coming back, or keep crossing body systems over months, the clinician sees it: *consider a common cause, such as autoimmune disease, and referral.* That's the question slow diagnoses are waiting for.

## Why it's different

- **Nothing to take on trust.** Every finding shows the exact words it came from.
- **Safety by design.** Red flags come from simple, auditable clinical rules. The AI model can add what the rules missed, never remove what they found, and every addition must quote the transcript.
- **Any model.** The language model sits behind a single interface. The demo runs on Gemini's free tier; it's built to run on stronger, specialised clinical models.
- **Ready for the record.** Reports export as HL7 FHIR R4, with findings coded in SNOMED CT, and print as PDF.
- **Voice first, in European Portuguese and English.** Speech recognition, an ElevenLabs voice agent for the pre-visit, and Scribe to transcribe a whole consultation.
- **Measured honestly.** It's tested against cases written to break it, and the results are published, misses included.

## Try it in two minutes

1. Open the [demo](https://margaridafpereira.github.io/symptombridge/?demo&lang=en) and tap **Demo: sign in**.
2. Open **Inês Ferreira**: thirteen months of scattered complaints, and the pattern over time at the top of the panel.
3. Tap **History** to see her timeline, then open a report and export it as FHIR.
4. Back on the home screen, start a pre-visit, or tap **Demo** to watch a made-up patient answer by themselves.

## Where it stands

A working prototype, not a medical device. Clinical rules cover the common presenting complaints (chest, head, breathing, abdomen, urinary, musculoskeletal), with red flags drawn from widely taught discriminators. A real deployment would need:

- **integration** with the clinical record (FHIR is the first step; SClínico and hospital systems next);
- **certification** under the EU Medical Device Regulation, since it suggests hypotheses to clinicians;
- **data protection** for health data: institutional sign-in, encrypted storage, an audit log and processing agreements (this demo keeps everything in the browser);
- **a stronger model**, evaluated on real-world phrasing.

## How well it works today

| | Development set (25 cases) | Challenge set (10 cases) | English set (17 cases) |
|---|---|---|---|
| Findings recalled | 100 % | **44 %** | 100 % |
| Red flags caught | 10 / 10 | **0 / 4** | 9 / 9 |
| Right condition in top 3 | 100 % | **43 %** | 100 % |

The rules alone handle textbook phrasing and miss how people actually talk ("ficou com a cara à banda" for a stroke, "soares frios" misheard for "suores frios"). That's what the model layer is for, and why the challenge set exists. Every miss is in [eval/report.md](eval/report.md).

## Under the hood

- **Engine** ([engine/](engine)), pure Dart: findings, red flags, hypotheses, tests and treatment, and the pattern over time, from rules and an explicit knowledge base.
- **App** ([app/](app)), Flutter Web: the pre-visit, the clinician's panel, history, reports and FHIR export.
- **Worker** ([worker/worker.js](worker/worker.js)), Cloudflare: keeps the Gemini and ElevenLabs keys off the browser. Voice setup is in [docs/voice-agent.md](docs/voice-agent.md).

```bash
cd engine && dart test            # rules, evaluation sets, report in eval/report.md
cd ../app && flutter run -d chrome
```

## Next

- Run the challenge set with the model and publish the before and after.
- Patient and clinician on different devices, with records shared between them.
- A first integration with a clinical record system.
