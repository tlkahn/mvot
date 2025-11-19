# Readings Scaffold - Implementation Summary

## Overview

A complete scaffold for managing manuscript readings (textual variants) for philological study and critical editions in the MVOT application. The implementation follows TEI P5 critical apparatus guidelines and integrates with the existing Works, Lines, and Manuscripts models.

## Conceptual Model

### What is a Reading?

A **Reading** represents a manuscript's witness of a **specific text fragment** (lemma position) within a line. It captures variant readings from different manuscripts that differ from the adopted/lemma text.

### Key Principles:

1. **Variant-only storage**: Only variant readings are stored in the database. Agreement with the lemma is implied by the absence of a Reading record.
2. **Fragment-based**: Readings are tied to specific text fragments (lemmas) within a line, not entire lines.
3. **Position disambiguation**: `lemma_occurrence` field (0-indexed) distinguishes multiple occurrences of the same lemma text.
4. **TEI alignment**: Follows Text Encoding Initiative standards for critical apparatus (@cert, @hand, @resp, etc.).

### Example:

For line: `vidyānubhavarūpā yā tayā mucyanti jantavaḥ`

Critical apparatus entry:
```
vidyānubhava°] N1, vidyāyābhava° N2
```

- **Lemma**: `vidyānubhava`
- **N1**: Agrees with lemma (no Reading record needed)
- **N2**: Has variant `vidyāyābhava` (Reading record created)

## Database Schema

### Table: `readings`

**Core Columns:**
- `manuscript_id` - Foreign key to manuscripts (required)
- `line_id` - Foreign key to lines (required)
- `lemma_text` - The base text being witnessed/varied (required)
- `reading_text` - What this manuscript actually has (the variant, required)
- `lemma_occurrence` - 0-indexed occurrence number (nullable, only when lemma repeats)
- `certainty` - Enum: `certain`, `probable`, `uncertain`, `illegible` (default: `certain`)
- `witness_type` - Enum: `primary`, `corrected`, `marginal`, `interlinear` (default: `primary`)
- `folio_reference` - Specific folio location (e.g., "12r", "45v-46r")

**JSONB Columns:**
- `scripts` - Different script representations: `{iast: "...", sharada: "...", lemma_iast: "..."}`
- `lemma_context` - Position/context info:
  ```json
  {
    "preceding_text": "rūpā yā ",
    "following_text": "° mucyanti",
    "pada_position": "1a",
    "word_boundaries": {"start_char": 0, "end_char": 12}
  }
  ```
- `textual_features` - TEI-style attributes:
  ```json
  {
    "hand": "first_hand|second_hand|corrector",
    "resp": "scribe|corrector|editor_identifier",
    "type": "orthographic|substantive|scribal_error|correction"
  }
  ```
- `apparatus_notes` - Editorial observations:
  ```json
  {
    "paleographic_notes": "akṣaras unclear due to damage",
    "scribal_corrections": {
      "original": "deleted text",
      "corrected": "replacement text",
      "correction_type": "immediate|later|marginal"
    },
    "lacunae": {
      "type": "physical_damage|deliberate_omission",
      "extent": "partial_word|full_word|pada|verse"
    }
  }
  ```
- `collation_data` - Stemmatic relationships:
  ```json
  {
    "variant_type": "orthographic|lexical|syntactic|omission|addition",
    "significance": "major|minor|scribal",
    "agreement_group": ["S1", "S2", "K"]
  }
  ```
- `images` - Links to manuscript images:
  ```json
  {
    "urls": ["https://...", "..."],
    "iiif_manifest": "https://..."
  }
  ```
- `pdf_link` - Skim deep link for direct PDF navigation:
  ```json
  {
    "url": "skim:///path/to/file.pdf",
    "page": 1,
    "point": [455, 515]
  }
  ```

**Indexes:**
- Composite: `line_id, lemma_text, lemma_occurrence, manuscript_id`
- Composite: `manuscript_id, line_id`
- GIN trigram: `reading_text`, `lemma_text`
- Single: `certainty`, `witness_type`
- GIN: `collation_data`

## Model Associations

```ruby
# app/models/reading.rb
belongs_to :manuscript
belongs_to :line

# app/models/manuscript.rb
has_many :readings, dependent: :destroy

# app/models/line.rb
has_many :readings, dependent: :destroy
has_many :witnessed_by_manuscripts, through: :readings, source: :manuscript
```

## Enums

Following TEI @cert and witness classification:

```ruby
enum :certainty, {
  certain: "certain",
  probable: "probable",
  uncertain: "uncertain",
  illegible: "illegible"
}, default: :certain

enum :witness_type, {
  primary: "primary",           # Main text (ante correctionem)
  corrected: "corrected",       # Post correctionem
  marginal: "marginal",         # Marginal annotation
  interlinear: "interlinear"    # Interlinear gloss
}, default: :primary
```

## Helper Methods

### `Reading#siglum`
Generates manuscript siglum with witness type markers:
- Primary: `S1`
- Corrected: `S1²` (superscript 2)
- Marginal: `S1ᵐ` (superscript m)
- Interlinear: `S1ⁱ` (superscript i)

### `Reading#certainty_symbol`
Returns TEI-style certainty indicators:
- Certain: `""` (no symbol)
- Probable: `"(?)"`
- Uncertain: `"(?!)"`
- Illegible: `"†"`

### `Reading#apparatus_entry`
Formats for critical apparatus display:
```ruby
"N2 vidyāyābhava°"
"S1² sarvam(?)"
```

### `Reading#skim_url`
Generates full Skim deep link URL:
```ruby
"skim:///Users/.../manuscript.pdf#page=1&point=455,515"
```

### `Reading#set_pdf_link(url:, page:, x:, y:)`
Helper to set PDF link data:
```ruby
reading.set_pdf_link(
  url: "skim:///path/to/file.pdf",
  page: 1,
  x: 455,
  y: 515
)
```

### `Reading#lemma_position_in_line`
Finds character offset of lemma in line text, respecting `lemma_occurrence`.

## Routes

```ruby
resources :lines do
  resources :readings, shallow: true
end
```

**Available Routes:**
- `GET /lines/:line_id/readings` - List readings for a line
- `GET /lines/:line_id/readings/new` - New reading form
- `POST /lines/:line_id/readings` - Create reading
- `GET /readings/:id` - Show reading
- `GET /readings/:id/edit` - Edit reading form
- `PATCH/PUT /readings/:id` - Update reading
- `DELETE /readings/:id` - Delete reading

## Controller: ReadingsController

**Actions:**
- `index` - Lists readings (scoped by line or all)
- `show` - Display reading details
- `new` - New reading form
- `edit` - Edit reading form
- `create` - Create new reading
- `update` - Update existing reading
- `destroy` - Delete reading

**Strong Parameters:**
All core columns plus JSONB fields are permitted.

## Views

### Index View (`index.html.erb`)

**Features:**
- Groups readings by lemma text
- Shows line context (Devanagari + IAST)
- Table format with columns: Siglum, Reading, Manuscript, Certainty, Folio, Actions
- PDF link icon (📄) when available
- Certainty badges (color-coded)
- Empty state with call-to-action

**Line-specific vs Global:**
- Can view all readings: `/readings`
- Or scoped to line: `/lines/:id/readings`

### Show View (`show.html.erb`)

**Organized Sections:**
1. **Apparatus Display** - Formatted critical apparatus entry at top
2. **Line Context** - Full line text, locus, IAST, lemma occurrence
3. **Manuscript** - Manuscript title, siglum, folio reference
4. **Reading Data** - Lemma, variant, certainty, witness type
5. **Scripts** - Alternative script representations (if present)
6. **PDF Link** - Skim deep link with page number (if present)
7. **Textual Features** - TEI attributes (if present)
8. **Apparatus Notes** - Editorial observations (if present)
9. **Collation Data** - Stemmatic relationships (if present)

**Actions:**
- Edit, Back to Line, Delete

### Form Partial (`_form.html.erb`)

**Sections:**
1. **Basic Information**
   - Manuscript selector (dropdown)
   - Lemma text (Devanagari textarea)
   - Variant reading (Devanagari textarea)
   - Lemma occurrence (number field, optional)
   - Certainty (dropdown)
   - Witness type (dropdown)
   - Folio reference (text field)

2. **Scripts** (JSONB textarea)
3. **Context & Features** (JSONB textareas)
   - Lemma context
   - Textual features
   - Apparatus notes
   - Collation data

4. **PDF Link** (JSONB textarea)
5. **Images** (JSONB textarea)

**Features:**
- Pretty-printed JSON for existing data
- Helpful placeholders and hints
- Validation error display
- Devanagari class for appropriate fields
- Monospace font for JSON fields

### New/Edit Views
Simple wrappers with contextual information:
- New: Shows line text and locus
- Edit: Shows line and manuscript links

## JSON API Views (Jbuilder)

All endpoints support JSON:
- `_reading.json.jbuilder` - Partial with all fields + manuscript/line references
- `show.json.jbuilder` - Single reading
- `index.json.jbuilder` - Array of readings

**Additional Computed Fields in JSON:**
- `siglum`
- `apparatus_entry`
- `skim_url`
- Full manuscript object (id, title, primary_identifier, url)
- Full line object (id, locus, raw_line, iast, url)

## Styling (`readings.css`)

**Comprehensive CSS includes:**
- Index view: Reading groups, tables, badges
- Show view: Sections, info grids, apparatus display
- Form: Sections, fields, JSON textareas
- Buttons: Primary, secondary, danger
- Badges: Certainty indicators (certain/probable/uncertain/illegible)
- Responsive breakpoints
- Dark mode support

**Design System Integration:**
- Uses global CSS variables: `--bg`, `--ink`, `--accent`, `--rule`
- Consistent with Works, Lines, and Manuscripts styling
- Devanagari text sizing
- Monospace JSON displays

## Usage Example

```ruby
# Find work, line, manuscript
work = Work.find_by(name: "Vijñānabhairava")
line = work.lines.find_by(locus: "VB 1.1ab")
manuscript = work.manuscripts.find_by(title: "vijnanabhairava")

# Create a reading for orthographic variant
reading = Reading.create!(
  manuscript: manuscript,
  line: line,
  lemma_text: "श्रुतं",
  reading_text: "श्रुतम्",
  certainty: :certain,
  witness_type: :primary,
  folio_reference: "1r",
  scripts: {
    iast: "śrutam",
    lemma_iast: "śrutaṃ"
  },
  lemma_context: {
    preceding_text: "श्रीदेवी उवाच | ",
    following_text: " देव मया"
  },
  collation_data: {
    variant_type: "orthographic",
    significance: "minor"
  },
  pdf_link: {
    url: "skim:///Users/.../manuscript.pdf",
    page: 1,
    point: [455, 515]
  }
)

# Access helpers
reading.siglum              # => "S. 617"
reading.apparatus_entry     # => "S. 617 श्रुतम्"
reading.skim_url           # => "skim://...#page=1&point=455,515"
```

## Querying Examples

```ruby
# Find all readings for a line
line.readings.includes(:manuscript)

# Find readings by lemma
line.readings.where(lemma_text: "vidyānubhava")

# Find uncertain/illegible readings
Reading.where(certainty: [:uncertain, :illegible])

# Find corrected readings
Reading.where(witness_type: :corrected)

# Find all manuscripts that witness a line
line.witnessed_by_manuscripts.distinct

# Find all readings from a manuscript
manuscript.readings.includes(:line).order("lines.locus")

# Group readings by lemma for apparatus display
line.readings.group_by(&:lemma_text)

# Find readings with scribal corrections
Reading.where("apparatus_notes->>'scribal_corrections' IS NOT NULL")

# Find readings by variant type
Reading.where("collation_data->>'variant_type' = ?", "orthographic")
```

## Integration with Critical Apparatus

The Reading model complements the existing `critical_apparatus_data` JSONB field on Line:

- **Reading records** = Raw witness data (what manuscripts actually say)
- **critical_apparatus_data** = Analyzed apparatus (structured for display/analysis)

Future enhancement: Add `Line#generate_apparatus_from_readings` method to automatically build `critical_apparatus_data` from Reading records.

## Files Created/Modified

**New Files:**
- `db/migrate/20251119150000_create_readings.rb`
- `app/models/reading.rb`
- `app/controllers/readings_controller.rb`
- `app/views/readings/index.html.erb`
- `app/views/readings/show.html.erb`
- `app/views/readings/new.html.erb`
- `app/views/readings/edit.html.erb`
- `app/views/readings/_form.html.erb`
- `app/views/readings/_reading.json.jbuilder`
- `app/views/readings/show.json.jbuilder`
- `app/views/readings/index.json.jbuilder`
- `app/assets/stylesheets/readings.css`
- `doc/reading_usage_example.rb`
- `doc/READINGS_SCAFFOLD.md`

**Modified Files:**
- `app/models/manuscript.rb` - Added `has_many :readings`
- `app/models/line.rb` - Added `has_many :readings` and `has_many :witnessed_by_manuscripts`
- `config/routes.rb` - Added readings routes under lines

## Design Decisions

### 1. Variant-Only Storage

**Decision:** Only store variant readings; agreement implied by absence.

**Rationale:**
- Efficient storage (most manuscripts agree on most words)
- Simpler queries (no need to filter variants)
- Matches critical apparatus conventions (only variants are noted)
- Clear semantics: absence = agreement

### 2. Fragment-Based Model

**Decision:** Readings are tied to lemma fragments, not full lines.

**Rationale:**
- Matches actual philological practice
- One line can have multiple apparatus entries
- Supports precise collation at word/phrase level
- Enables detailed variant analysis

### 3. Nullable lemma_occurrence

**Decision:** `lemma_occurrence` is nullable; only set when ambiguous.

**Rationale:**
- Most lemmas appear once per line (no ambiguity)
- Cleaner data when field is null vs always requiring a value
- Can still search by lemma_text alone in most cases
- Explicit disambiguation only when needed

### 4. JSONB for Rich Metadata

**Decision:** Use JSONB for textual features, notes, and collation data.

**Rationale:**
- Flexible schema for diverse philological traditions
- TEI attributes vary by use case
- No NULL columns for unused fields
- Queryable with PostgreSQL JSON operators
- Easy to extend without migrations

### 5. Skim PDF Integration

**Decision:** Dedicated `pdf_link` JSONB field with helper methods.

**Rationale:**
- Direct manuscript navigation is crucial for philological work
- Skim deep links enable precise positioning
- JSONB allows structured data (url, page, coordinates)
- Helper method generates proper URL format
- Future-proof for other PDF viewers/formats

### 6. TEI Alignment

**Decision:** Follow TEI P5 critical apparatus standards.

**Rationale:**
- Industry standard for digital philology
- Interoperability with other tools
- Well-documented conventions
- Future export to TEI XML possible

## Next Steps (Optional Enhancements)

1. **Apparatus Generation:** `Line#generate_apparatus_from_readings` to auto-build critical apparatus from readings
2. **Bulk Import:** CSV/TSV import for batch reading entry
3. **Collation View:** Side-by-side comparison of multiple witnesses
4. **Stemmatic Analysis:** Visualize manuscript relationships based on agreement patterns
5. **Search:** Advanced search across readings by variant type, certainty, etc.
6. **Export:** Generate critical apparatus in various formats (TEI XML, LaTeX, Markdown)
7. **PDF Viewer Integration:** Embed PDF viewer with automatic positioning
8. **Apparatus Formatting:** Customizable apparatus notation styles (positive/negative apparatus, etc.)
9. **Reading Groups:** Support for composite witnesses (e.g., "all Kashmiri MSS")
10. **Paleographic Notes:** Rich text editor for detailed apparatus notes

## Conclusion

The Readings scaffold provides a complete, production-ready solution for managing textual variants in manuscript witnesses. The design follows TEI standards while maintaining flexibility through JSONB fields, enabling sophisticated philological work including collation, stemmatic analysis, and critical edition preparation. Integration with the existing Manuscripts and Lines models creates a comprehensive system for Sanskrit manuscript studies.
