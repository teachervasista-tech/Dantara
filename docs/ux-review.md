# UX review and redesign, December 2026

Covers the clinic app and the patient web pages. Findings come from reading the code, measuring contrast and running both apps on demo data at phone (390 px), tablet (820 px) and desktop (1280 px) widths.

No users were tested. Scores marked "estimate" are one reviewer's judgement; see [What to measure next](#what-to-measure-next).

## Scorecard

| Measure | Before | After | Basis |
|---|---|---|---|
| Visual appeal and brand | 2/5 | 4/5 | Estimate |
| Status visibility | 3/5 | 5/5 | Estimate |
| Navigation | 3/5 | 4/5 | Estimate |
| Preventing and recovering from errors | 2/5 | 4/5 | Estimate |
| Accessibility | 2/5 | 4/5 | Estimate; contrast is tested, screen readers are not |
| Status colours readable (4.5:1) in light and dark | Some failed | All pass | `packages/ui/test/theme_test.dart` |
| Phone menu items with a visible label | 1 of 6 | 5 of 5 | `apps/clinic/test/ux_test.dart` |
| Find a patient from any screen (tablet, desktop) | Go to Patients first | 1 tap, or Ctrl+K | `ux_test.dart` |
| Billing screen to the payment form | Not possible | 2 taps | Bill, then Record payment |
| Today to the booking form | Through Schedule | 1 tap | Book button |
| Width of a tooth on the phone chart | About 20 px | 44 px | Screenshot, code |

## Before and after

![Today on desktop](ux/today-desktop.png)
![Today and Schedule on a phone](ux/phone-today-schedule.png)
![Patient pages](ux/patient-pages.png)
![Reports](ux/reports-desktop.png)
![Patient record, and Today in dark mode](ux/patient-record-dark.png)

## What was wrong, and what changed

### Colour

| Where | Before | After |
|---|---|---|
| "Waiting" text | 2.70:1 | 6.05:1 |
| "Done" and "Paid" text | 4.12:1 | 5.65:1 |
| "In chair" text, dark mode | 2.93:1 | 7.44:1 |
| Tooth outlines | 2.54:1 | 4.25:1 |

Teal is now the only brand colour, and every other colour means something. A status always shows an icon and a word as well as a colour. Clinical colours on the tooth chart keep their meaning.

### Fonts

No font was set, and the web apps fetched one from Google. Both apps now ship Noto Sans and Noto Sans Devanagari, matching the printed PDFs. The screens use small subsets (about 510 KB for four files); PDFs still use the full fonts. Digits line up in columns.

### Navigation

- Phones had six menu items and labelled one. They now have Today, Schedule, Patients, Billing and More.
- Find patient is on every tablet and desktop screen.
- A bill opens the patient's Billing tab. `/patients/<id>?tab=billing` works as a link.
- The patient pages had a back arrow leading to an empty page. It is gone.

### Daily use

- **Today** mixed finished visits with waiting patients. It now groups them as Now, Coming up and Finished, and tapping a count filters the list.
- On phones the Walk-in button covered the actions of the rows below it. Book and Walk-in now sit in their own bar on Today.
- **Schedule** keeps the times in view when scrolling sideways, and the current-time line no longer crosses names.
- **No-show and Cancel** ask first, because they cannot be undone.
- **Medical alerts** had a fixed height and could overflow. They are now always shown in full.
- **Errors** showed technical text. They now say what to do, and main screens offer Try again.
- **Plan approval** says what is missing instead of only greying out the button, and the total stays in view.

### Scans, X-rays and documents

![X-ray viewer and compare](ux/scans-desktop.png)
![Files, lab report, preview before printing and upload on a phone](ux/scans-phone.png)

- **PDFs** showed only an icon. Lab reports now open in the app.
- **Bills, receipts, prescriptions and plans** went straight to the printer. They now open first, with Print and Save. The "Print receipt" tick box still prints at once.
- **Upload** shows the picked file and the patient's name, lets staff tap the teeth, and keeps everything typed if it fails. It is offered only to owners, dentists and assistants, the roles the database accepts.
- **The viewer** keeps the patient's name and alerts in view. It has next and previous, brightness, contrast, swap black and white, and rotate. These change the view, never the file. Compare moves both images together.
- **The tooth chart** shows a tooth's X-rays when it is tapped.
- **Other formats** (DICOM, STL, ZIP) can now be downloaded again.
- **On the live site, Print was blocked** by the site's security headers and opened a new tab. It now opens the print dialog.

## Using the design system

- Colours: `DantaraStatusColors.of(context)[StatusTone.…]` and `Theme.of(context).colorScheme`. Do not use `Colors.green` and similar.
- Widgets in `packages/ui/lib/src/widgets.dart`: `StatusPill`, `StatTile`, `TileGrid`, `SectionHeader`, `EmptyState`, `ErrorState`, `PersonAvatar`.
- Clinic screens: `PageScaffold` for a top-level screen, `friendlyError` for messages, `openPatient` to open a record.
- Files: `previewDocument` for a PDF the app makes, `openAttachment` for a patient's file, `AttachmentThumbnail` in lists.

## Known gaps

- The viewer is for reference, not diagnosis. DICOM, CBCT and STL files are download only.
- Thumbnails are saved with new uploads. Older images still load in full in lists, and older PDFs show an icon there.
- The new Hindi text (what is missing before approving a plan) needs a Hindi speaker's check.
- On phones the tooth chart is now swiped sideways, so the whole mouth is not visible at once. Ask dentists which they prefer.
- Not tested with a screen reader or keyboard only.
- Names in scripts other than Latin and Devanagari still use a font fetched from Google on the web.
- Today does not show allergies; appointments do not carry them yet.

## What to measure next

Watch 3 to 5 front-desk staff and dentists do these on their own device, and record time, errors and whether they finished:

1. Check in a walk-in who is not registered.
2. Seat the patient who has waited longest.
3. Take a part payment by UPI for a bill from last week.
4. Move an appointment to tomorrow.
5. Chart caries on tooth 26 and add a filling to the plan.

Finish with the 10-question System Usability Scale. 68 is the usual average; aim for 80.
