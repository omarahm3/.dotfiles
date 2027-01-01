# iPhone bank text and Apple Pay capture

## Where each part lives

- Trigger and word filter: inside two iCloud shortcuts, not in the repo. The app only links to them
  (`packages/mobile/src/features/sms-ingest/shortcutLinks.ts`).
- Capture: `CaptureExpenseIntent` (Swift) appends the raw text to a queue file on the phone. It does not parse or send.
- Reading: `features/ingest/` drains the queue in JS and posts to `/api/voice/parse`. A general language model reads the
  text; there are no bank-specific rules. "Does it support bank X" therefore has three answers: dedicated code, Apple Pay
  tap, and text that passes the filter.
- Android has no shortcut. Its path is Share > Tanda (`shareCapture.ts`, `app/share.tsx`).

## Read the published shortcut before describing it

Comments and guide text drift from the live link. The record is public:

1. `curl https://www.icloud.com/shortcuts/api/records/<id from the link>`
2. Download `fields.shortcut.value.downloadURL` (replace `${f}` with any name) and parse it with `plistlib`. It is the
   unsigned plist: `WFWorkflowTriggers` holds the filter, `WFWorkflowActions` the steps.

## Shortcuts limits that shape a design

- "Message Contains" takes one phrase, and several criteria on one trigger must all match. A word list goes in a Match
  Text + If step after a one-space trigger, so non-matching texts stop inside Shortcuts.
- iOS 27 can stack several triggers in one shortcut. That gives OR, at the price of one trigger per word.
- Sharing a shortcut with its automation is new in iOS 27, and it arrives switched off. On iOS 26 and older the link comes
  without the automation, and the person builds it by hand. Check the guide text against both.
- A shortcut that a hand-built automation runs has no trigger of its own, so its actions must read Shortcut Input, not
  the trigger's output. Never tell anyone to wire a one-space trigger straight into Capture Expense: every text would
  reach the app.
- The import sheet (seen on iOS 27.4 with the Apple Pay link) lists only the Siri phrase, "Can Run When Locked" and Add
  Shortcut: no automation and no warning. It proves neither that the automation came along nor that it did not. Apple
  documents a "not reviewed by Apple" warning; label it, and any other prompt, "from docs" until seen on an iPhone.
- Phone test to ask for, all in one message: iOS version, the import sheet, anything that pops up after Add Shortcut, then
  the shortcut opened with ••• (trigger present, on or off). Ask first whether he already has a Tanda automation, because
  two log the same payment twice. The Apple Pay link does not prove the bank text link; test each.
- Use regex syntax that JavaScript and ICU both support, so the tested pattern is the shipped one. Generate the plist from
  the repo's word data and test the plist.

## Filter rules

- Word lists for all ten app languages, all active at once: the bank's language is not always the app's.
- Require a payment word and an amount with decimals or a currency mark. A bare digit lets "see you at 7" through.
- Exclude one-time codes, declined payments, refunds and money received. A wider filter turns these into false expenses.
- Turkish dotted and dotless i, accents, capitals, Arabic prefixes and Arabic-Indic digits each need a sample.
- Mark samples you wrote yourself as written, and ask for wording checked against published bank texts.

## Privacy path to check on every change

Trace a text from the shortcut to the last place it is stored or logged:

- One-time codes: `isOneTimeCodeText` must run for every source (queue, `/ingest` link, Android share), before the parse,
  the review inbox, the parked copy and the dedupe marker. Check whether it still depends on `privateText`.
- `privateText` also clears the note. In Full Privacy with no model the note holds the only copy of the text, so do not
  switch it on for the iPhone just to get the code filter.
- Server debug previews (`getDebugPreview` in `packages/server/src/lib/expenseParser.ts`) and the `/ingest?text=` URL in
  Sentry breadcrumbs are the two places to check for a text reaching a log.
- Personal expenses sync their transcript in Standard mode, so the bank text is backed up with the entry.
- "What left this phone" shows only what calls the recorder in `services/privacy/activityLog.ts`. Any path that posts text
  must record at the send (`cloudParse` in `ingestRunner.ts` for captures), before the answer, because a failed request
  has still sent the text. Otherwise the page says nothing left when something did.

## Delivery

- Filter change: no store build, but a person must publish the new shortcut from an iPhone or Mac. Put the new link, its
  guide text and its setup steps behind one constant that stays null until then, so they go live together over the air.
  Changing the text first describes the old shortcut.
- People who already added the shortcut keep the old filter until they add the new one. Say so.
- Any edit to the Swift intent, a plugin or a target makes it a store build.
