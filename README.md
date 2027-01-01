# mvot — Digital Sanskrit Philology & Textual Criticism Platform

mvot (short for Mālinīvijayottaratantra) is a full-stack Ruby on Rails 8 application for digital Sanskrit textual analysis, variant collation, and interactive philological study.
It provides a modern web interface for reading, decomposing, and analyzing Sanskrit texts—particularly Tantrasāra and Mālinīvijayottaratantra—with a structure inspired by Ambuda.org and WisdomLib, but extended for critical-apparatus-driven research.

⸻

✦ Overview

mvot enables scholars to:
	•	View Sanskrit texts in Devanāgarī with precise font rendering (Sanskrit 2003).
	•	Toggle between original and decomposed (padaccheda) modes with animated transitions.
	•	Read the grammar and the meaning of each word below the verse, and write notes on words.
	•	Look up words of a search analysis in embedded dictionary sources (Ambuda / WisdomLib integration).
	•	Manage multi-work corpora with relational models (Work, Line, Original, Item).
	•	Automatically parse and populate sandhi groups using an LLM integration pipeline (GenaiClient via rbai).

⸻

✦ Data Model

Model	Purpose	Key Fields / Associations
Work	A Sanskrit text or treatise	name, slug, author
Line	A verse or segment	raw_line, translation_en, belongs_to Work
Original	A sandhi segment within a line	original, seq, belongs_to Line
Item	A de-sandhied lexical entry	form, lemma, pos, gram, gloss, belongs_to Original

Each Line can be toggled between:
	•	Original view — continuous verse text.
	•	Decomposed view — split words. Words with a note are highlighted.

⸻

✦ Interface & Interaction

Main Reading Interface
	•	Each verse (line card) toggles between original and decomposed views.
	•	The analysis next to the verse, or below it in a narrow window, gives each word in the chosen script, with its part of speech, grammar and gloss. A word with an adopted variant is green.

Notes on Words
	•	Words with a note are highlighted. Hold Cmd (Ctrl on other systems) and point at one to read its note. Enter or a tap on the word opens it too, and Enter again edits it.
	•	The icon in the note turns it into an editor. Drag its corner to make it larger. Ctrl+Enter or Cmd+Enter saves, Esc cancels.
	•	Hold Cmd and click on any word to start a note. An empty note is deleted.
	•	Notes are Markdown. A block at the start can hold fields: sv (the word as in the verse) and testt (passages to compare).
	•	A new analysis of a verse deletes the notes on its words. mvot says so before it starts.

Dictionary
	•	The IAST lemma of a word in a search analysis opens its entry (/words/:lemma) in a window over the page. Esc or the close button closes it.

⸻

✦ LLM Integration

Lines can be analyzed via an LLM backend using the analyze method:

line.analyze

This method calls GenaiClient (OpenAI provider) through the rbai gem and returns structured JSON conforming to the schema:

[
  {
    "original": "जगदर्णवमग्नानां",
    "items": [
      { "form": "मग्नं", "lemma": "मग्न", "pos": "adj", "gram": "PPP √maj", "gloss": "immersed" },
      ...
    ]
  }
]

The parsed data populates Original and Item tables automatically.

The OpenAI key and the other local settings are on the Settings page (/settings). They are saved in .env.local. Variables from the shell win over them. bin/dev also reads .env, the desktop app does not.

⸻

✦ Desktop App

mvot runs in its own window on a Mac. The app is a window around this checkout: it needs Ruby in ~/.rubies and the gems. To build it (needs Rust and Node):

npx @tauri-apps/cli@2 build

Run this in the project folder, then move src-tauri/target/release/bundle/macos/mvot.app to Applications. After changes to the Rails code, press Cmd+Shift+R in the app (View > Reload mvot). It starts the servers again and opens the same page. Text that is not saved is lost. Build it again only after changes in src-tauri, or when the project folder has moved.

The app starts the servers and stops them when it is closed. If something goes wrong, the window says so, and log/desktop.log has the details. After an update with a new migration, run `bin/rails db:migrate`. It makes a backup first.

For development in a browser, use bin/dev as before.

⸻

✦ Data and Backups

All data is in one file: ~/Library/Application Support/mvot/mvot.sqlite3. Only the page images of imported manuscripts are outside it, in the folder "manuscripts" next to it. The desktop app and bin/dev use the same file. To use another one, set MVOT_DATABASE to its path.

bin/rails db:backup

This writes a copy to the folder "backups" next to the file, also while mvot runs. Use this and not the Finder: SQLite keeps the latest changes in a second file for a while, so a copy made in the Finder can miss them. Copy the backups to another disk from time to time.

The backups do not include the page images. mvot never changes an image, so copy the folder "manuscripts" to the other disk too, or run the import below again: it brings back the images that are missing.

To go back to a backup, close mvot, delete mvot.sqlite3, mvot.sqlite3-wal and mvot.sqlite3-shm, and copy the backup to mvot.sqlite3.

`db:drop`, `db:schema:load`, `db:fixtures:load` and similar commands refuse to touch this file. Tests use storage/test.sqlite3.

⸻

✦ Importing a Text

mvot has no page for new works and verses. They come from a Markdown file:

```
# Vijñānabhairava

### Dhāraṇā 1

adyāpi na nivṛtto me saṃśayaḥ parameśvara // VBT 1.2
```

The first heading is the name of the work, and ### starts a section. Each paragraph is a verse, with its locus after //. The locus can be left out.

The verses go into the work with this name. If there is none, they go into the work whose slug fits the name, for example after the name was changed in mvot, and otherwise into a new work. A new work gets a slug only if its name is in Latin letters.

Every import needs the transliteration service, so start mvot or lib/transliteration_api/start.sh first. If the service does not answer, or fails for a verse, nothing is imported and the message says why.

Open the console with bin/rails console and look at what would be imported:

```
import = MarkdownImporter.new(File.read("text.md"))
puts JSON.pretty_generate(import.run(dry_run: true).slice(:warnings, :preview))
```

This saves nothing. The status of the work is `new` if the import would make a new work. If the text should go into a work that is there already, the first heading has to be the name of that work, for example because it was renamed in mvot.

The status of each verse says what the import would do:

Status	Meaning
new	The verse is added
in mvot	The verse is there already, with this locus and this text
other text in mvot	mvot has another text for this locus in the same section, for example because it was corrected. The verse is left out
repeated	The same verse with the same locus is further up in the file. It is added only once

A line without a locus, such as "śrīdevy uvāca", can be in a text many times. It is added as often as it is in the file. It counts as being in mvot already if it has the same text there and stands between the same verses, also if others were added around it. In a text without loci it has to be in the same section.

The console works on the real data, so make a backup first: bin/rails db:backup. Then import the text:

import.run.except(:logs)

This shows how many verses were added and how many were already there. The same file can be imported again, for example after verses were added to it: only the new ones are added, at their place in the text. A line without a locus whose text was changed counts as new.

⸻

✦ Manuscript Lines

[sharada-htr](https://github.com/tlkahn/sharada-htr) finds the lines of a scanned manuscript, reads them and says which verse each line holds. To bring a manuscript into mvot, name its folder there:

bin/rails "manuscripts:import_lines[../sharada-htr/witnesses/A9]"

This only shows what would change. To save it, put APPLY=yes in front. It makes a backup first, and it saves everything or nothing. Run it again after changes in sharada-htr: it updates what is different. If the files there do not fit together, for example because a step was not run again, it stops and says which step.

Each verse then has a page for this manuscript, /lines/<verse>/witnesses/<manuscript>. It shows the image with the lines of the verse outlined, what each line reads, and the text of the edition. A reading that nobody checked is marked as a machine draft, and it never becomes a reading of the edition. "View Manuscript" on a reading opens the same page as a panel over the readings. In a page of mvot, any link with data-turbo-frame="manuscript-panel" does that.

A verse without imported lines shows the old image of its page, with the spot that was placed by hand. The place in the scan is in `pdf_link` of the reading: the file, the page and the point. mvot no longer opens these scans in Skim. To check that every reading with such a link has an image, run

bin/rails manuscripts:link_images

It repairs damaged links, and gives a reading the image of another reading on the same page. If a page has no image yet, it names the command that makes it (this needs poppler and vips). It only shows what would change. To save it, put APPLY=yes in front. It makes a backup first.

⸻

✦ Tech Stack

Layer	Technology
Backend	Ruby 3.3 / Rails 8.1
Database	SQLite (one local file)
Frontend	Stimulus + Hotwire + ESM
Desktop	Tauri 2 (macOS)
Styles	Plain CSS (no framework), Devanāgarī-optimized typography
AI Integration	rbai gem + OpenAI API


⸻

✦ Local Development

1. Clone and install

git clone git@github.com:toeinriver/mvot.git
cd mvot
bundle install
yarn install --check-files

2. Database setup

bin/rails db:setup

This makes a new database with an example verse. Skip it if there is already data, see "Data and Backups". It never replaces data.

3. Start the app

./bin/dev

Then visit http://localhost:3000.

⸻

✦ File Structure Highlights

app/
  models/
    line.rb           # main model; handles LLM analysis & JSON parsing
    original.rb       # sandhi segment
    item.rb           # lexical element
  javascript/controllers/
    line_card_controller.js     # toggles verse view
    word_note_controller.js     # shows and edits the notes on words
    dictionary_controller.js    # dictionary window of the search
  views/lines/
    index.html.erb     # reading interface
    show.html.erb      # per-line detailed view
  assets/stylesheets/
    application.css     # typography, layout, responsive & modal styling


⸻

✦ Frontend Interaction Summary

Interaction	Behavior
Click verse	toggles between original and decomposed forms
Cmd + point at a word	shows its note, if it has one
Cmd + click a word	edits its note, or starts one
Click the IAST lemma of a word in a search analysis	opens its dictionary entry
Press Escape	closes the open window, note or editor, otherwise restores the original view


⸻

✦ Development Notes
	•	Stimulus controllers auto-detect new targets — no manual re-binding needed.
	•	Font embedding: Sanskrit 2003 (Devanāgarī) and Gentium (IAST, translation and notes; SIL Open Font License) are bundled via @font-face for consistent glyph shaping.
	•	Animations for toggling views are CSS-driven (smooth fade/scale).
	•	Decomposed mode font size is scaled independently (--decomp-size CSS var).

⸻

✦ Future Work
	•	Integrate parallel corpus alignment (MVT ↔ Tantrasāra).
	•	Add critical apparatus renderer with apparatus schema parsing.
	•	Extend AI analyzer to perform morphological tagging and compound segmentation.
	•	Support rich apparatus comparison via TEI-XML export.
	•	Add offline iOS client (Swift + SQLite) using shared schema.

⸻

✦ License

This project is released under the MIT License unless stated otherwise.

