Here’s a well-structured README.md that accurately represents your current Rails app (mvot), its Sanskrit digital philology goals, architecture, and setup instructions for collaborators and deployment.

⸻

mvot — Digital Sanskrit Philology & Textual Criticism Platform

mvot (short for Mālinīvijayottaratantra) is a full-stack Ruby on Rails 8 application for digital Sanskrit textual analysis, variant collation, and interactive philological study.
It provides a modern web interface for reading, decomposing, and analyzing Sanskrit texts—particularly Tantrasāra and Mālinīvijayottaratantra—with a structure inspired by Ambuda.org and WisdomLib, but extended for critical-apparatus-driven research.

⸻

✦ Overview

mvot enables scholars to:
	•	View Sanskrit texts in Devanāgarī with precise font rendering (Sanskrit 2003).
	•	Toggle between original and decomposed (padaccheda) modes with animated transitions.
	•	Explore per-word grammatical and semantic data in an interactive sidebar panel or bottom sheet (mobile).
	•	Query word details from embedded dictionary sources (Ambuda / WisdomLib integration).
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
	•	Decomposed view — split tokens with hoverable / clickable metadata.

⸻

✦ Interface & Interaction

Main Reading Interface
	•	Each verse (line card) toggles between original and decomposed views.
	•	Clicking a token reveals grammatical and semantic details in the sidebar.
	•	On smaller screens, the sidebar becomes a bottom slide-up panel.

Sidebar & Modal
	•	Displays word details (form, lemma, pos, gram, gloss) dynamically.
	•	Fetches extended definitions in a modal overlay (/words/:iast).
	•	Dismissible via Esc key or close button.
	•	Hides verse translations while word details are shown, and restores translation when cleared.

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

⸻

✦ Tech Stack

Layer	Technology
Backend	Ruby 3.3 / Rails 8.0
Database	PostgreSQL (AWS RDS)
Frontend	Stimulus + Hotwire + ESM
Styles	Plain CSS (no framework), Devanāgarī-optimized typography
AI Integration	rbai gem + OpenAI API
Hosting	Ubuntu 22.04 / Caddy reverse proxy


⸻

✦ Local Development

1. Clone and install

git clone git@github.com:toeinriver/mvot.git
cd mvot
bundle install
yarn install --check-files

2. Database setup

rails db:create db:migrate

For AWS RDS, configure in .env or config/database.yml:

production:
  adapter: postgresql
  url: <%= ENV["DATABASE_URL"] %>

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
    line_card_controller.js     # toggles verse view & sends word details
    word_sidebar_controller.js  # sidebar + modal logic
  views/lines/
    index.html.erb     # reading interface
    show.html.erb      # per-line detailed view
  assets/stylesheets/
    application.css     # typography, layout, responsive & modal styling


⸻

✦ Frontend Interaction Summary

Interaction	Behavior
Click verse	toggles between original and decomposed forms
Click word	sends word data via CustomEvent("word:show")
Sidebar shows	word details (form, lemma, pos, gloss, etc.)
Click lemma (IAST)	opens modal with fetched dictionary entry
Press Escape	closes modal if open, otherwise restores original view


⸻

✦ Deployment Notes (AWS EC2 + RDS)
	1.	SSH into server and install dependencies:

sudo apt update
sudo apt install -y build-essential libpq-dev nodejs yarn caddy


	2.	Set environment variables in .env:

export OPENAI_API_KEY=...
export DATABASE_URL="postgresql://mvot:password@db-host/mvot_production"


	3.	Run Rails in production mode:

RAILS_ENV=production bundle exec rails db:migrate
RAILS_ENV=production bundle exec rails assets:precompile
RAILS_ENV=production bundle exec puma -C config/puma.rb


	4.	Configure Caddy as HTTPS reverse proxy:

{
  "apps": {
    "http": {
      "servers": {
        "mvot": {
          "listen": [":443"],
          "routes": [
            {
              "handle": [
                {
                  "handler": "reverse_proxy",
                  "upstreams": [{ "dial": "localhost:3000" }]
                }
              ]
            }
          ]
        }
      }
    }
  }
}



⸻

✦ Development Notes
	•	Stimulus controllers auto-detect new targets — no manual re-binding needed.
	•	Font embedding: Sanskrit 2003 is bundled via @font-face for consistent glyph shaping.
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

