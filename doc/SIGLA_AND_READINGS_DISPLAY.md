# Sigla and Readings Display System

## Overview

This document provides comprehensive documentation about the siglum system used in MVOT for manuscript identification and how readings are displayed in the critical apparatus interface. It covers siglum generation, folio reference formatting, PDF deep links, and the ReadingVariant grouping system.

## Table of Contents

1. [Siglum System](#siglum-system)
2. [Reading Model](#reading-model)
3. [ReadingVariant Value Object](#readingvariant-value-object)
4. [Display Patterns](#display-patterns)
5. [PDF Deep Links (Skim Integration)](#pdf-deep-links-skim-integration)
6. [Folio References](#folio-references)
7. [Adopted Variants System](#adopted-variants-system)
8. [Text of a Witness](#text-of-a-witness)
9. [View Helpers](#view-helpers)
10. [Usage Examples](#usage-examples)

---

## Siglum System

### What is a Siglum?

A **siglum** (plural: sigla) is a manuscript identifier used in critical apparatus notation. In MVOT, sigla identify specific manuscripts and their variant states (corrected, marginal, interlinear).

### Siglum Generation on Manuscript

**File:** `/Users/toeinriver/Desktop/mvot/app/models/manuscript.rb`

The base siglum is generated on the `Manuscript` model:

```ruby
def siglum
  find_identifier("siglum")&.dig("value") ||
    primary_identifier ||
    "MS#{id}"
end
```

**Fallback Logic:**
1. Looks for an identifier with `type: "siglum"` in the `identifiers` JSONB field
2. Falls back to `primary_identifier` (the first identifier value)
3. Falls back to `"MS#{id}"` (e.g., "MS42")

**Example:**
```ruby
manuscript.identifiers = {
  items: [
    { type: "siglum", value: "S. 617", source: nil },
    { type: "accession", value: "807", source: "ORL" }
  ]
}
manuscript.siglum # => "S. 617"
```

### Siglum Variants (LaTeX Formatting)

The Manuscript model also provides LaTeX-formatted versions:

```ruby
def sanitized_siglum
  sig = siglum
  return nil if sig.blank?
  sig.gsub(/[^a-zA-Z0-9]/, "")  # "S. 617" → "S617"
end

def latex_alias
  # Converts digits to words for LaTeX commands
  # "NS617" → "NSsixoneseven"
end

def latex_display
  # LaTeX subscript format
  # "\textrm{NS$_{617}$}\xspace"
end
```

**Use Case:** These methods enable export to LaTeX critical editions where special characters and subscripting are required.

---

## Reading Model

### Siglum with Witness Type Markers

**File:** `/Users/toeinriver/Desktop/mvot/app/models/reading.rb:28-41`

The `Reading` model enhances the base siglum with **witness type markers** using Unicode superscripts:

```ruby
def siglum
  base = manuscript.siglum

  case witness_type
  when "corrected"
    "#{base}²"  # Superscript 2 (post correctionem)
  when "marginal"
    "#{base}ᵐ"  # Superscript m
  when "interlinear"
    "#{base}ⁱ"  # Superscript i
  else
    base        # Primary witness (ante correctionem)
  end
end
```

**Witness Types (enum):**
- `primary` - Main text (ante correctionem if corrections exist)
- `corrected` - Post correctionem (text after scribal correction)
- `marginal` - Marginal annotation
- `interlinear` - Interlinear gloss

**Examples:**
```ruby
# Primary witness
reading.witness_type = "primary"
reading.siglum # => "S. 617"

# Corrected reading
reading.witness_type = "corrected"
reading.siglum # => "S. 617²"

# Marginal note
reading.witness_type = "marginal"
reading.siglum # => "S. 617ᵐ"

# Interlinear gloss
reading.witness_type = "interlinear"
reading.siglum # => "S. 617ⁱ"
```

### Certainty Symbols

Readings also have certainty indicators following TEI standards:

```ruby
def certainty_symbol
  case certainty
  when "certain" then ""
  when "probable" then "(?)"
  when "uncertain" then "(?!)"
  when "illegible" then "†"
  end
end
```

### Apparatus Entry Format

Combines siglum with reading text and certainty:

```ruby
def apparatus_entry
  "#{siglum} #{reading_text}#{certainty_symbol}"
end
```

**Example:**
```ruby
reading.siglum # => "S. 617²"
reading.reading_text # => "vidyāyābhava°"
reading.certainty # => "probable"
reading.apparatus_entry # => "S. 617² vidyāyābhava°(?)"
```

---

## ReadingVariant Value Object

**File:** `/Users/toeinriver/Desktop/mvot/app/models/reading_variant.rb`

A **ReadingVariant** is a value object that groups multiple `Reading` records with the same lemma/reading combination. This is essential for critical apparatus display where multiple manuscripts share the same variant.

### Structure

```ruby
class ReadingVariant
  attr_reader :lemma_text, :reading_text, :readings, :line

  def initialize(lemma_text:, reading_text:, readings:, line: nil)
    @lemma_text = lemma_text
    @reading_text = reading_text
    @readings = readings
    @line = line
  end
end
```

### Key Methods

```ruby
# Get all sigla for manuscripts with this variant
def sigla
  readings.map(&:siglum).join(", ")
end

# Count of manuscripts with this variant
def witness_count
  readings.size
end

# Is this the adopted reading for this lemma?
def adopted?
  return false if line.nil?
  line.variant_adopted?(lemma_text, reading_text)
end

# Collect editorial notes from all readings
def editorial_notes
  readings.map(&:editorial_notes).compact.join("\n\n")
end

# Get first certainty value (if all same)
def certainty
  readings.first&.certainty
end

# Get certainty symbol for display
def certainty_symbol
  readings.first&.certainty_symbol
end
```

### Usage in Views

**File:** `/Users/toeinriver/Desktop/mvot/app/views/readings/index.html.erb:11-19`

```ruby
# Group readings by lemma and reading text
variants = @readings.group_by { |r| [r.lemma_text, r.reading_text] }
                   .map do |(lemma_text, reading_text), readings|
  ReadingVariant.new(
    lemma_text: lemma_text,
    reading_text: reading_text,
    readings: readings,
    line: @line
  )
end
```

**Example:**

Given these readings:
```ruby
# Reading 1: NS1 has "vidyāyābhava°"
# Reading 2: NS2 has "vidyāyābhava°"
# Reading 3: K has "vidyānubhava°"
```

This creates 2 ReadingVariants:
```ruby
variant1 = ReadingVariant.new(
  lemma_text: "vidyānubhava°",
  reading_text: "vidyāyābhava°",
  readings: [reading1, reading2]
)
variant1.sigla # => "NS1, NS2"

variant2 = ReadingVariant.new(
  lemma_text: "vidyānubhava°",
  reading_text: "vidyānubhava°",
  readings: [reading3]
)
variant2.sigla # => "K"
```

---

## Display Patterns

### Siglum#Folio Display

**File:** `/Users/toeinriver/Desktop/mvot/app/views/readings/_variant_row.html.erb:9-19`

The "Siglum#Folio" column displays the manuscript siglum combined with its folio reference:

```erb
<td class="reading-siglum-folio">
  <% variant.readings.each_with_index do |reading, index| %>
    <% if index > 0 %> <% end %>
    <% siglum_folio = reading.folio_reference.present? ? "#{reading.siglum}##{reading.folio_reference}" : reading.siglum %>
    <% if (url = safe_skim_url(reading)) %>
      <a href="<%= url %>" class="pdf-link"><%= siglum_folio %></a>
    <% else %>
      <%= siglum_folio %>
    <% end %>
  <% end %>
</td>
```

**Display Logic:**
1. If `folio_reference` is present: `"siglum#folio"` (e.g., "S. 617#23r")
2. If `folio_reference` is nil/blank: just the siglum (e.g., "S. 617")
3. If Skim URL available: entire text becomes a clickable link
4. Multiple readings in a variant are space-separated

**Examples:**
```
S. 617#23r          # Primary witness with folio
S. 617²#23v         # Corrected reading with folio
NS1 NS2             # Two manuscripts, no folios
K#12r               # Single manuscript with folio
```

### Readings Index Table

**File:** `/Users/toeinriver/Desktop/mvot/app/views/readings/index.html.erb:40-46`

The table displays:
- **ID** - Reading record IDs (links to edit)
- **Siglum#Folio** - As described above
- **Lemma** - The base text (highlighted for grouping)
- **Reading** - The variant text with certainty symbol
- **Diff** - Character-level diff between lemma and reading
- **Editorial Notes** - Inline editable notes for each reading
- **Adopt** - Button to mark as editor's choice

---

## PDF Deep Links (Skim Integration)

### Skim URL Format

**Skim** is a macOS PDF reader that supports deep linking to specific pages and coordinates.

**URL Format:**
```
skim://url#page=N&point=x,y
```

### PDF Link Storage

**Database Field:** `readings.pdf_link` (JSONB)

**Structure:**
```json
{
  "url": "skim:///Users/username/path/to/manuscript.pdf",
  "page": 1,
  "point": [455, 515]
}
```

### Reading Model Methods

**File:** `/Users/toeinriver/Desktop/mvot/app/models/reading.rb:59-93`

#### `reading.skim_url`

Generates the full Skim deep link URL:

```ruby
def skim_url
  return nil if pdf_link.blank?

  # Handle double-encoded JSON (pdf_link stored as string instead of hash)
  link_data = pdf_link.is_a?(String) ? JSON.parse(pdf_link) : pdf_link

  return nil if link_data["url"].blank?

  base_url = link_data["url"]

  # If URL already contains page/point parameters, return as-is
  return base_url if base_url.include?("#page=")

  # Otherwise, build URL from separate page/point fields
  page = link_data["page"]
  point = link_data["point"] # [x, y]

  if page && point.is_a?(Array) && point.size == 2
    "#{base_url}#page=#{page}&point=#{point[0]},#{point[1]}"
  elsif page
    "#{base_url}#page=#{page}"
  else
    base_url
  end
end
```

#### `reading.set_pdf_link(url:, page:, x:, y:)`

Helper to set PDF link data:

```ruby
def set_pdf_link(url:, page: nil, x: nil, y: nil)
  self.pdf_link = {
    "url" => url,
    "page" => page,
    "point" => (x && y) ? [x, y] : nil
  }.compact
end
```

**Example Usage:**
```ruby
reading.set_pdf_link(
  url: "skim:///Users/scholar/manuscripts/sharada_617.pdf",
  page: 23,
  x: 455,
  y: 515
)
reading.save!

reading.skim_url
# => "skim:///Users/scholar/manuscripts/sharada_617.pdf#page=23&point=455,515"
```

### Safe URL Helper

**File:** `/Users/toeinriver/Desktop/mvot/app/helpers/readings_helper.rb:7-15`

To prevent XSS attacks, URLs are sanitized before display:

```ruby
SAFE_SKIM_PROTOCOLS = %w[skim].freeze

def safe_skim_url(reading)
  url = reading.skim_url
  return nil if url.blank?

  uri = URI.parse(url)
  uri.scheme&.downcase&.in?(SAFE_SKIM_PROTOCOLS) ? url : nil
rescue URI::InvalidURIError
  nil
end
```

**Security:** Only `skim://` protocol URLs are allowed. HTTP(S) and JavaScript URLs are rejected.

---

## Folio References

### Storage

**Database Field:** `readings.folio_reference` (string, nullable)

**Purpose:** Records the specific folio or page location within a manuscript where the reading occurs.

### Common Formats

```
23r              # Folio 23 recto
23v              # Folio 23 verso
23r-24v          # Range from folio 23 recto to 24 verso
12               # Page 12 (for paginated manuscripts)
f. 23r           # Explicit folio notation
23rv             # Folio 23 recto-verso (both sides)
```

### Display Integration

When displayed in the "Siglum#Folio" column, the folio is appended with a `#` separator:

```
S. 617#23r
NS²#45v-46r
K#f. 12r
```

This makes the reference visually distinct while keeping it compact.

---

## Adopted Variants System

### Purpose

Editors can mark specific variants as "adopted" for the critical edition. This represents the editor's choice when multiple readings exist.

### Database Storage

**Field:** `lines.adopted_variants` (JSONB)

**Structure:**
```json
{
  "vidyānubhava°": "vidyāyābhava°",
  "mucyanti": "mocyanti"
}
```

**Key:** Lemma text
**Value:** Adopted reading text

### Line Model Methods

**File:** `/Users/toeinriver/Desktop/mvot/app/models/line.rb`

```ruby
def variant_adopted?(lemma_text, reading_text)
  adopted_variants[lemma_text] == reading_text
end

def adopt_variant!(lemma_text, reading_text)
  self.adopted_variants = adopted_variants.merge(lemma_text => reading_text)
  save!
end

def unadopt_variant!(lemma_text)
  self.adopted_variants = adopted_variants.except(lemma_text)
  save!
end
```

### Routes

**File:** `/Users/toeinriver/Desktop/mvot/config/routes.rb`

```ruby
resources :lines do
  member do
    post 'adopt_variant'
    delete 'unadopt_variant'
  end
end
```

### View Integration

**File:** `/Users/toeinriver/Desktop/mvot/app/views/readings/_variant_row.html.erb:73-87`

Each variant row shows an adopt/unadopt button:

```erb
<td class="reading-adopt">
  <% if variant.adopted? %>
    <%= button_to "✘", unadopt_variant_line_path(line, lemma_text: variant.lemma_text),
          method: :delete,
          class: "btn btn-sm btn-outline-secondary adopt-btn",
          title: "Remove as editor's choice" %>
  <% else %>
    <%= button_to "✔", adopt_variant_line_path(line, lemma_text: variant.lemma_text, reading_text: variant.reading_text),
          method: :post,
          class: "btn btn-sm btn-outline-primary adopt-btn",
          title: "Mark as editor's adopted reading" %>
  <% end %>
</td>
```

**Visual Indicator:**
- Adopted variants have a checkmark badge: `✓`
- Row has `adopted-variant` CSS class for highlighting
- Title shows "Editor's adopted reading"

### IAST Line Replacement

**File:** `/Users/toeinriver/Desktop/mvot/app/helpers/readings_helper.rb:38-46`

When displaying the IAST line, adopted variants automatically replace the lemma text:

```ruby
if line.adopted_variants.present?
  line.adopted_variants.each do |lemma_text, reading_text|
    # Replace the lemma_text with reading_text in the IAST
    # Allow flexible whitespace matching between words in the lemma
    lemma_words = lemma_text.split(/\s+/)
    pattern = lemma_words.map { |w| Regexp.escape(w) }.join('\s*')
    text = text.sub(/#{pattern}/, reading_text)
  end
end
```

This shows the editor's critical text directly in the line display.

---

## Text of a Witness

The menu in the header of the list of verses, of a verse and of its readings has "Edition" and the manuscripts with a reading in the work (`Work#witnesses`). The choice is a part of the address, for example `?witness=B28`. An unknown siglum shows the edition. Links to other verses and chapters keep the choice (`witness_choice` in `app/controllers/concerns/witness_choice.rb`).

`Line#text_of_witness(manuscript)` returns a `WitnessText` (`app/models/witness_text.rb`). MVOT records only where a manuscript differs from the edition. The other words are therefore those of the edition, and nothing is known about them.

```ruby
text = line.text_of_witness(manuscript)
text.pieces    # the verse in parts. Where the manuscript differs, a part has the words of the edition and later corrections
text.unplaced  # readings that are not in the verse, because their place is not clear
text.recorded? # false: "No reading recorded for B28"
text.missing?  # the whole verse lies in a gap of the manuscript: "Missing in B28", without a text
text.gaps      # gaps that touch the verse: "Gap: 1.14c-1.15b"
```

### Where a Reading Goes

- All places are found in the IAST text of the edition before anything is replaced. Whitespace between the words of a lemma does not matter.
- If the lemma occurs more than once, the reading is placed only if `lemma_occurrence` says which one is meant (0 is the first). Otherwise the page lists it: "Not placed: kiṃ vā → kiṃ". A later reading is named there as well: "(corrected)", "(in the margin)", "(between the lines)".
- Of two lemmas that overlap, the first one in the verse is placed, and the longer one if both begin at the same place. The other one is listed.
- The text is the first writing. Corrected, marginal and interlinear readings are named at the word. If only a correction is recorded, the words of the edition stay and are marked.
- A reading that is not certain has its mark (see [Certainty Symbols](#certainty-symbols)) after the word in the verse, and in the list of readings that are not placed.
- Adopted variants do not enter the text of a witness.

### Missing Verses

`Lacuna#covers?(first, last)` is true if everything between two padas is missing, `Lacuna#touches?` if something is. The padas of a verse come from `Line#padas`: a to d, a to f with three halves, or those in the locus, such as `VBT 1.7ab`. If a verse is split into `VBT 1.7ab` and `VBT 1.7`, the second line begins with c. A gap that names its words, or begins after or before some (post, ante), never covers a verse. Stale gaps do not count. A line without a locus is missing if the lines before and after it are missing in the same gap. A verse with a recorded reading is never missing.

### What Stays the Edition

Word analysis, translation and decomposition are those of the edition. The script buttons and the IAST editor are off while a witness is shown, because they belong to the text of the edition.

---

## View Helpers

### `lemma_highlight_color_class(lemma_text, unique_lemmas)`

**File:** `/Users/toeinriver/Desktop/mvot/app/helpers/readings_helper.rb:18-21`

Assigns a consistent color class to each lemma for visual grouping:

```ruby
def lemma_highlight_color_class(lemma_text, all_unique_lemmas)
  index = all_unique_lemmas.index(lemma_text) || 0
  "lemma-color-#{index % 12}"
end
```

**CSS:** 12 color classes (`lemma-color-0` through `lemma-color-11`) provide distinct backgrounds for different lemmas in the same line.

### `render_iast_with_lemma_highlights(line, readings)`

**File:** `/Users/toeinriver/Desktop/mvot/app/helpers/readings_helper.rb:25-143`

Renders the IAST line with:
1. Adopted variant replacements
2. Colored highlighting for lemmas with readings
3. Overlap resolution for multi-word lemmas

**Example Output:**
```html
<span class="lemma-highlight lemma-color-0">vidyāyābhava</span>°
rūpā yā tayā
<span class="lemma-highlight lemma-color-1">mucyanti</span>
jantavaḥ
```

### `text_diff(lemma_text, reading_text)`

**File:** `/Users/toeinriver/Desktop/mvot/app/helpers/readings_helper.rb:147-179`

Generates a character-level diff using `Diff::LCS`:

```ruby
def text_diff(lemma_text, reading_text)
  return lemma_text if lemma_text == reading_text

  require "diff/lcs"

  lemma_chars = lemma_text.chars
  reading_chars = reading_text.chars

  diffs = Diff::LCS.sdiff(lemma_chars, reading_chars)

  # ... builds HTML with spans:
  # <span class="diff-unchanged">...</span>
  # <span class="diff-deleted">...</span>
  # <span class="diff-added">...</span>
end
```

**Example:**
```
Input:  vidyānubhava → vidyāyābhava
Output: vidyā[+y][ā-nu]bhava
        (with color styling)
```

---

## Usage Examples

### Creating a Reading with Full Metadata

```ruby
work = Work.find_by(name: "Vijñānabhairava")
line = work.lines.find_by(locus: "VB 1.1ab")
manuscript = Manuscript.find_by(siglum: "S. 617")

reading = Reading.create!(
  manuscript: manuscript,
  line: line,
  lemma_text: "vidyānubhava°",
  reading_text: "vidyāyābhava°",
  lemma_occurrence: 0,
  certainty: :certain,
  witness_type: :primary,
  folio_reference: "23r",

  scripts: {
    iast: "vidyāyābhava",
    lemma_iast: "vidyānubhava"
  },

  pdf_link: {
    url: "skim:///Users/scholar/manuscripts/sharada_617.pdf",
    page: 23,
    point: [455, 515]
  }
)

# Access computed values
reading.siglum              # => "S. 617"
reading.apparatus_entry     # => "S. 617 vidyāyābhava°"
reading.skim_url           # => "skim://...#page=23&point=455,515"
```

### Creating a Corrected Reading

```ruby
corrected_reading = Reading.create!(
  manuscript: manuscript,
  line: line,
  lemma_text: "mucyanti",
  reading_text: "mocyanti",
  witness_type: :corrected,  # Post correctionem
  folio_reference: "23v"
)

corrected_reading.siglum  # => "S. 617²"
```

### Grouping Readings into Variants

```ruby
# Get all readings for a line
readings = line.readings.includes(:manuscript)

# Group by lemma and reading text
variants = readings.group_by { |r| [r.lemma_text, r.reading_text] }
                  .map do |(lemma_text, reading_text), readings|
  ReadingVariant.new(
    lemma_text: lemma_text,
    reading_text: reading_text,
    readings: readings,
    line: line
  )
end

# Display apparatus
variants.each do |variant|
  puts "#{variant.lemma_text}] #{variant.sigla} #{variant.reading_text}"
end

# Output:
# vidyānubhava°] S. 617, NS1 vidyāyābhava°
# mucyanti] K mocyanti
```

### Adopting a Variant

```ruby
# Mark a variant as the editor's choice
line.adopt_variant!("vidyānubhava°", "vidyāyābhava°")

# Check if adopted
line.variant_adopted?("vidyānubhava°", "vidyāyābhava°")  # => true

# View adopted variants
line.adopted_variants
# => {"vidyānubhava°" => "vidyāyābhava°"}

# Remove adoption
line.unadopt_variant!("vidyānubhava°")
```

### Querying by Siglum Components

```ruby
# Find all primary readings
Reading.where(witness_type: :primary)

# Find all corrected readings
Reading.where(witness_type: :corrected)

# Find readings by manuscript siglum
manuscript = Manuscript.find_by("identifiers @> ?",
  { items: [{ type: "siglum", value: "S. 617" }] }.to_json)
manuscript.readings

# Find readings with folio references
Reading.where.not(folio_reference: nil)

# Find readings with PDF links
Reading.where.not(pdf_link: {})
```

### Setting PDF Links Programmatically

```ruby
# Using the helper method
reading.set_pdf_link(
  url: "skim:///path/to/manuscript.pdf",
  page: 23,
  x: 455,
  y: 515
)
reading.save!

# Direct JSONB assignment
reading.pdf_link = {
  "url" => "skim:///path/to/manuscript.pdf",
  "page" => 23,
  "point" => [455, 515]
}
reading.save!

# Retrieve the URL
reading.skim_url  # => "skim://...#page=23&point=455,515"
```

---

## Architecture Decisions

### Why Unicode Superscripts for Witness Types?

**Decision:** Use Unicode superscripts (²ᵐⁱ) instead of plain text suffixes.

**Rationale:**
- Matches traditional philological notation
- Compact and readable
- No ambiguity (e.g., "S1m" could mean "S1m" or "S1ᵐ")
- Searchable (can search for "S. 617²" specifically)
- Works in plain text, HTML, and PDF exports

**Alternative considered:** Suffix notation (S1_corr, S1_marg) - rejected as verbose and non-traditional.

### Why JSONB for PDF Links?

**Decision:** Store PDF link data as JSONB instead of separate columns.

**Rationale:**
- Flexible structure (url, page, point coordinates)
- Easy to add fields (e.g., zoom level, rotation)
- NULL-safe (empty JSONB `{}` instead of multiple NULL columns)
- Queryable with PostgreSQL JSON operators
- Future-proof for other PDF viewers or formats

### Why ReadingVariant Value Object?

**Decision:** Create a non-persisted value object instead of querying grouped readings repeatedly.

**Rationale:**
- Encapsulates grouping logic
- Provides clean API for views (`variant.sigla`, `variant.adopted?`)
- Reduces database queries (group once, use many times)
- Testable without database
- Keeps views clean and declarative

### Why Siglum#Folio Format?

**Decision:** Use `siglum#folio` notation (e.g., "S. 617#23r") instead of `siglum folio` or `siglum (folio)`.

**Rationale:**
- Compact single-unit display
- Visually distinct separator (`#`)
- Common in digital scholarship (similar to URL fragments)
- Easy to parse programmatically
- No ambiguity with spaces or parentheses in sigla

---

## Related Documentation

- **READINGS_SCAFFOLD.md** - Complete Reading model documentation
- **MANUSCRIPTS_SCAFFOLD.md** - Manuscript model and identifier system
- **reading_usage_example.rb** - Code examples for working with readings
- **manuscript_usage_example.rb** - Code examples for working with manuscripts

---

## Summary

The MVOT siglum and readings display system provides:

1. **Flexible Manuscript Identification**: Base sigla from identifiers with fallbacks
2. **TEI-Compliant Witness Notation**: Unicode superscripts for corrected/marginal/interlinear readings
3. **Folio Integration**: Display format `siglum#folio` for precise manuscript locations
4. **PDF Deep Links**: Skim integration for direct manuscript navigation
5. **Variant Grouping**: ReadingVariant value object for critical apparatus display
6. **Editor Adoption**: Track editor's chosen readings with IAST line integration
7. **Visual Aids**: Color-coded lemma highlighting and character-level diffs
8. **Text of a Witness**: Each verse as one manuscript reads it

This system supports scholarly workflows for critical edition preparation, collation, and manuscript study within the MVOT application.
