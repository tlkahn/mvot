# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Development Commands

**Setup:**
- `bin/setup` - Complete development environment setup (installs dependencies, prepares database, starts server)
- `bin/setup --skip-server` - Setup without starting the server

**Server:**
- `bin/dev` - Start development server
- `bin/rails server` - Start Rails server directly
- `lib/transliteration_api/start.sh` - Start Python transliteration API service (required for markdown imports with IAST text)

**Database:**
- The data is one SQLite file outside the checkout: `~/Library/Application Support/mvot/mvot.sqlite3`. Development and production (the desktop app) both use it, and it is the only copy. Set `MVOT_DATABASE` to work on another file
- `bin/rails db:migrate` - Run migrations. Makes a backup in the `backups` folder next to the data first
- `bin/rails db:backup` - Back up the data, also while mvot runs. Do not copy the file by hand
- `bin/rails db:setup` - Make a new database with an example. Refuses if there is data
- `bin/rails db:test:prepare` - Prepare test database

**Testing:**
- `bin/rails test` - Run unit/integration tests
- `bin/rails test:system` - Run system tests
- `bin/rails test test:system` - Run all tests
- Run the system tests, and any other Selenium run, in the background (`run_in_background`), not in the foreground with a timeout. A run that is killed midway leaves its `chromedriver` and headless Chrome running for hours. Where `test/support/stranded_chrome.rb` exists (#103), the next run of the system tests stops them, deletes their profile and prints one line saying so. It leaves Chrome's crash handlers and an empty `org.chromium.Chromium.scoped_dir.*` folder in `$TMPDIR`. When the kill took Chrome down too (for example when a whole task tree is stopped), nothing is left running to find, and the profiles (a few MB each, one per test worker) stay in `$TMPDIR`

**Code Quality:**
- `bin/rubocop` - Run RuboCop linter (uses omakase Ruby styling)
- `bin/rubocop -f github` - Run RuboCop with GitHub Actions format
- `bin/brakeman` - Run security scanner

**Security:**
- `bin/importmap audit` - Audit JavaScript dependencies for vulnerabilities

## Architecture Overview

This is a Rails 8 application for Sanskrit text analysis, featuring AI-powered decomposition of Sanskrit verses into morphological components.

**Core Models:**
- `Work` - Sanskrit literary works (has many lines)
- `Line` - Individual verses/lines from works (belongs to work, has many originals)
- `Original` - Sandhi segments from decomposed lines (belongs to line, has many items)
- `Item` - Individual morphological components (form, lemma, POS, grammar, gloss)
- `Lemma` - Dictionary entries for Sanskrit words

**Key Features:**
- AI-powered Sanskrit verse decomposition using OpenAI (via rbai gem)
- Morphological analysis with detailed grammatical information
- Integration with sanskrit_web_scraper for external data
- REST API with JSON views for all resources

**AI Integration:**
The `Line#analyze` method uses the rbai gem to call OpenAI for Sanskrit text decomposition. The `Line#ingest_analysis!` method processes the JSON response to create database records for originals and items.

**Important:** When using `GenaiClient` from the rbai gem, you MUST use `stream: true`. The `stream: false` option returns empty responses. This applies to all services using GenaiClient:
- `SanskritAnalyzer` - for verse decomposition
- `PhilologicalNotesWriter` - for editorial notes generation
- Any future AI-powered features

Example:
```ruby
# Correct - always use stream: true
client = GenaiClient.new(provider: :openai, stream: true)
client.generate_content(prompt) { |chunk| response += chunk }

# WRONG - returns empty response
client = GenaiClient.new(provider: :openai, stream: false)
```

**Transliteration Service:**
A Python Flask API service (`lib/transliteration_api/`) provides script conversion using the aksharamukha library. When importing markdown texts via `MarkdownImporter`:
- Automatically detects the input script (IAST, Devanagari, Sharada, etc.)
- If text is NOT in Devanagari, transliterates it to Devanagari and saves to `raw_line` field
- Original text (if IAST or other romanization) is saved to the `iast` field
- Service must be running on port 5001 (configurable via `TRANSLITERATION_API_URL` env var)
- If the service does not answer, or fails for a verse, nothing is imported: `run` raises `MarkdownImporter::ImportError`. The dry run (`run(dry_run: true)`) only warns

**Line Model - IAST Sync Behavior:**
The `Line` model has a `before_validation` callback that automatically syncs scripts from IAST:
- When `iast` field changes (including on create), the callback transliterates IAST → Devanagari (`raw_line`) and IAST → Sharada (`sharada`)
- This means IAST is the canonical source for editing; users edit IAST in the form and other scripts are auto-generated
- The transliteration service must be running, or save will fail with an error
- To bypass this behavior (e.g., in imports or tests), set `skip_iast_sync = true` before saving:
```ruby
line = Line.new(work: w, raw_line: "किं वा", iast: "kiṃ vā")
line.skip_iast_sync = true
line.save!
```
- Creating a line with only `raw_line` (no `iast`) does NOT trigger the callback

**External Dependencies:**
- rbai (AI client, provides `GenaiClient`) is vendored as a path gem in `vendor/gems/rbai` (the former tlkahn/rbai repo is archived). Edit it there directly. sanskrit_web_scraper is no longer in the Gemfile
- SQLite. Its `LIKE` ignores case for ASCII only and it sorts by bytes, so use the functions `contains`, `REGEXP` and `sort_key` from `config/initializers/sqlite_functions.rb`. Missing values sort first unless the query says `NULLS LAST`
- Hotwire (Turbo + Stimulus) for frontend interactivity
- Python transliteration API service using aksharamukha for script conversion (IAST → Devanagari, etc.)

**Routes Structure:**
- Nested routes: works > lines (shallow: true)
- Special route: `/words/:lemma` for word lookup
- Standard CRUD for all resources
- Custom `POST /lines/:id/ingest` for AI analysis ingestion
- Authentication routes: `/login`, `/logout`, `/signup`, `/password_reset`, `/verify_email/:token`
- Admin routes: `/admin/versions`, and `/admin/transliterate_text` and `/admin/transliterate_file` for scripts. New texts are imported from the console with `MarkdownImporter`, see the README

**Authentication & Authorization:**
The application uses custom authentication with bcrypt (`has_secure_password`). See `docs/authentication.md` for full documentation.

User roles (enum):
- `guest` (0) - Default for new users
- `verified` (1) - Email-verified users
- `premium_user` (2) - Premium content access
- `admin` (3) - Full administrative access

Key helpers available in controllers and views:
- `current_user` - Returns logged-in User or nil
- `logged_in?` - Returns true if user is logged in
- `admin?` - Returns true if user is admin
- `require_login!` - Before action to require authentication
- `require_admin!` - Before action to require admin role

Most modification actions (create, edit, update, destroy) on content resources require admin access.

**Ruby Version:**
Requires Ruby 3.3.14 (see .ruby-version)

## Working in the Cloud (GitHub Copilot)

This section is for agents in a GitHub Actions session, prepared by `.github/workflows/copilot-setup-steps.yml`. It does not apply to work on the owner's Mac.

- Start the transliteration service before running tests or saving a `Line` with `iast`. The packages are already installed:
```sh
(cd lib/transliteration_api && nohup python src/transliteration_api/app.py > /tmp/transliteration_api.log 2>&1 &)
curl --silent --show-error --fail --retry 30 --retry-delay 1 --retry-all-errors http://127.0.0.1:5001/health
```
- The real data is not here, and must not be. For example data, run `export MVOT_DATABASE=storage/cloud.sqlite3`, then `bin/rails db:setup`. Tests use their own file, `storage/test.sqlite3`
- Before finishing, run what CI runs: `bin/rails db:test:prepare test test:system`, `bin/rubocop`, `bin/brakeman --no-pager --no-prism --no-exit-on-error` and `bin/importmap audit`. If one cannot run here, say so in the pull request
- There are no AI keys here. Do not set `USE_REAL_GENAI`
- Files ignored by git are missing, among them `docs/plans`, `lib/bibliography` and most of `stemmatology`. If a task needs one, say so instead of making up its content
- The macOS build of the desktop app (`src-tauri`) cannot be checked here. Say so in the pull request if a change touches it
- A session ends after at most 59 minutes and can open one pull request. Commit in small steps
- Do not add `Co-Authored-By` trailers or "Generated with" footers to commits and pull requests
