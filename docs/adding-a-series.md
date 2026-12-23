# Adding a series

How a new set of observations goes from iNaturalist to Commons to the book. Scripts are in [`scripts/`](../scripts/).

## 1. The iNaturalist notes

### Format
The field note comes first, as written. Then the link blocks, in this order, each label on its own line, a blank line
between blocks:

```
Field note.

Time series: visit 2 of 3.

Before:
https://www.inaturalist.org/observations/404863900 (Coral tooth, 2026-09-30)

After:
https://www.inaturalist.org/observations/407929200 (Coral tooth, 2026-10-11)

Same day:
https://www.inaturalist.org/observations/406439825 (Bear's head tooth, 2026-10-06)
```

| Label | Links to | The other note says |
|---|---|---|
| `Before:` / `After:` | other visits to the same individual or patch | `After:` / `Before:` |
| `Host:` | the tree it grows on or with | `Hosting:` |
| `Same day:` | something else in the same place, same day | `Same day:` |
| `Same site:` | something else in the same place, another day | `Same site:` |
| `Compare:` | the same kind of organism somewhere else | `Compare:` |

Every link goes both ways. The text in brackets is the common name, then the date of the observation linked to.

### Weather
A note gets a weather line when it says something about the weather, or when the weather explains what changed since the
last visit. Not otherwise. It goes after the field note and before the link blocks, always in this form:

```
Weather: 0.26 in of rain on Oct 26 and 0.42 in on Oct 27, after only 0.09 in from Oct 4 to Oct 22.
National Weather Service, St. Cloud Regional Airport, about 15 miles east: https://www.weather.gov/media/mpx/Climate/STC/oct2026.pdf
```

- One station throughout: St. Cloud Regional Airport (KSTC). Inches to two decimals, °F to the whole degree.
- Numbers only. Say what fell and how warm it was, not that it caused anything. Any claim beyond the numbers carries its
  own source on its own line.
- In the book, the `Weather:` line prints with the note; the link prints once, with the sources at the back. Openers use
  the same station and units. Rain is drawn above the time map on series of three weeks or more (branch `rain-lines`).

### Changing many notes at once
[`update-inat-notes.ps1`](../scripts/update-inat-notes.ps1) uses the iNaturalist API.

1. Put `update-inat-notes.ps1` and `update-inat-notes.cmd` in a folder of their own. For a new series, first put its
   observation numbers in the `$Obs` list at the top of the `.ps1`.
2. Double-click the `.cmd`. With no `inat-notes.json` in the folder it only reads: the notes go to
   `inat-pull\observations.json`, with iNaturalist's copies of the photos.
3. Write the changes to `inat-notes.json`, in the same folder:
   `[{"id": "403983794", "old": "the note now, exactly", "new": "the note after"}]`
4. Check them: `python check-inat-links.py inat-pull/observations.json inat-notes.json`
5. Double-click the `.cmd` again. It shows old and new and opens your API token page
   (<https://www.inaturalist.org/users/api_token>): copy everything on it, go back and press Enter. It changes one, waits for you to look at it, then does the rest.
   At the end it reads everything back into `inat-pull\`, to check against.
   To move a date or pin, add to that entry
   `"set": {"latitude": 45.58144, "longitude": -94.39454, "observed_on_string": "2026-11-03 14:48:26"}`.
6. To go back: `-Step Undo -Backup "inat-notes-backup-....json"`

It changes notes, and a date or pin only where `set` asks for it. An API update without `ignore_photos` can remove an observation's photos; the script always
sends it, and stops if the photo list looks different afterwards. A note edited since step 2 is skipped. The token is
never saved: don't put it in a file, a chat or this repository.

## 2. Full-resolution photos to Commons
In order: `verify-originals.ps1`, `scrub-for-commons.ps1`, `tag-for-commons.ps1`, `upload-to-commons.ps1 -DryRun`, then
`upload-to-commons.ps1`, then `link-inat-to-commons.ps1`.

- **Before uploading, have the full `upload-batch.csv` and `upload-log.csv`, old series included.** The upload script
  rewrites the Commons index page from those two files. With only the new series in them, the index of every series
  becomes a list of one. They are not in this repository yet; `photos.csv` has what is needed to rebuild them.
- `pull-timeseries.ps1` and `match-phone.ps1` each hold their own list of observations. Add the new ones to both.
- Observations that are not research grade get a genus category only.

## 3. The book
The book and iNaturalist carry the same notes and the same cross-links; iNaturalist is the master copy. After any change
to the notes, pull them (step 1) and run, in `book/build/`:

`python sync-notes.py inat-pull/observations.json`

It copies the notes into `index.html` and the links into `notes.json`; `build.py` prints them in the footer, as page
numbers. Never edit a note in `index.html` by hand. Where iNaturalist holds a tidied note, `his-notes.json` has his
own wording and the book prints that. Never tidy, shorten or extend his notes.

| File | What to add |
|---|---|
| `index.html` | the observations (`O`) and the series (`S`) |
| `book/build/S.js` | the series, with its section |
| `book/photo-picks.csv` | which photos, and their sources |
| `book/build/stories.json` | the opener text |
| `book/build/layout.json` | full-bleed photos, plates |
| `book/build/blips.json` | cited notes, if any |

A series that all happened on one day is shown by date and clock time, with no day count. Keep the number of pages added before an old section
even, so old pages stay on their side of the spread; `v5-pages.json` holds their photos in place. `layout.json` explains its
other switches (`hand`, `cover`, `rain`). `ice.json` and `temps.json` make the last page of Thin ice.

Then `prep.py`, `grades.py`, `build.py`, `check_pdf.py`. Update the counts in `README.md`, `notes.md` and the book's
introduction and colophon.

## What the book claims
Only what the record shows. Field notes print as written. Weather comes from a station record, naming the station and
its distance. An identification that others dispute goes in at the level everyone agrees on.

## Voice and order
- Openers and section pages: "he", what happened, short. Field notes: "I", his own words. Cited notes: no person, only facts.
- Ordering lines ("the first", "the last", "the shortest") go stale when a series is added. Search `stories.json` for them.
- v6 order: **After the rain** (`ant-flight`: 403397836; `chicken-of-the-woods`: 403371636, 403973288; `fallen-tree`: 403980005,
  403981218, 403983794, one morning), Pholiota, Peak fall colors 2026, Stinky dick, **Thin ice**
  (`velvet-foot`: 417311126, 419429111, 421266314), About the author.
