# Manuscripts Scaffold - Implementation Summary

## Overview

A complete styled scaffold for managing Sanskrit manuscript metadata in the MVOT application. The implementation follows Rails 8 best practices and integrates seamlessly with the existing Works model.

## Database Schema

### Table: `manuscripts`

**Core Columns (Structured Data):**
- `work_id` - Foreign key to works table (required)
- `title` - Manuscript title
- `folios_count` - Number of folios (integer)
- `pages_count` - Number of pages (integer)
- `completeness` - Enum: complete/incomplete
- `condition` - Enum: good/fair/poor
- `material` - Material type (paper, palm-leaf, birch-bark, etc.)

**JSONB Columns (Flexible Metadata):**
- `identifiers` - Array of identification numbers from various cataloging systems
- `physical_attributes` - Size, color, missing portions, illustrations
- `institution_info` - Institution name, location, contact details
- `content_notes` - Subject, author, commentary, remarks
- `preservation_notes` - Condition details, cataloging source, manuscript date

**Features:**
- GIN index on `identifiers` for efficient JSONB queries
- All JSONB fields default to `{}`
- Timestamps (created_at, updated_at)

## Model Associations

```ruby
# app/models/work.rb
has_many :manuscripts, dependent: :destroy

# app/models/manuscript.rb
belongs_to :work
```

**Enums:**
```ruby
enum completeness: { complete: "complete", incomplete: "incomplete" }
enum condition: { good: "good", fair: "fair", poor: "poor" }
```

**Helper Methods:**
- `add_identifier(type:, value:, source:)` - Add a new identifier
- `find_identifier(type)` - Find identifier by type
- `primary_identifier` - Returns the first identifier value

## Routes

```ruby
resources :works do
  resources :manuscripts, shallow: true
end
```

**Available Routes:**
- `GET /works/:work_id/manuscripts` - List manuscripts for a work
- `GET /works/:work_id/manuscripts/new` - New manuscript form
- `POST /works/:work_id/manuscripts` - Create manuscript
- `GET /manuscripts/:id` - Show manuscript
- `GET /manuscripts/:id/edit` - Edit manuscript form
- `PATCH/PUT /manuscripts/:id` - Update manuscript
- `DELETE /manuscripts/:id` - Delete manuscript

## Controller: ManuscriptsController

**Actions:**
- `index` - Lists manuscripts (scoped by work or all)
- `show` - Display manuscript details
- `new` - New manuscript form
- `edit` - Edit manuscript form
- `create` - Create new manuscript
- `update` - Update existing manuscript
- `destroy` - Delete manuscript

**Strong Parameters:**
All core columns plus JSONB fields are permitted.

## Views

### Index View (`index.html.erb`)
- Card-based grid layout
- Displays key metadata: title, identifiers, physical stats
- Condition badges (color-coded: good/fair/poor)
- Quick actions: View, Edit
- Responsive design (stacks on mobile)
- Empty state with call-to-action

### Show View (`show.html.erb`)
- Organized into sections:
  - Work Information
  - Identifiers (table format)
  - Physical Characteristics
  - Institution Information
  - Content Notes
  - Preservation Notes
- Expandable Raw JSON data viewer
- Edit and Delete actions
- Navigation breadcrumbs

### Form Partial (`_form.html.erb`)
- Basic information fields (title, folios, pages, condition, etc.)
- JSON textarea fields for flexible metadata
- Helpful placeholders and format hints
- Pre-populated with formatted JSON for editing
- Validation error display
- A Submit button. The back button in the header leaves the form

### New/Edit Views
- Simple wrappers around the form partial
- Contextual headers with work name

## JSON API Views (Jbuilder)

All standard CRUD endpoints support JSON:
- `_manuscript.json.jbuilder` - Partial with all fields + work reference
- `show.json.jbuilder` - Single manuscript
- `index.json.jbuilder` - Array of manuscripts

## Styling (`manuscripts.css`)

**Comprehensive CSS includes:**
- Index/List view styles (grid, cards, badges)
- Detail view styles (sections, tables, info rows)
- Form styles (inputs, textareas, sections)
- Button styles (primary, secondary, danger)
- Badge styles (condition indicators)
- Responsive breakpoints
- Dark mode support (uses CSS custom properties from global.css)

**Design System Integration:**
- Uses global CSS variables: `--bg`, `--ink`, `--ink-muted`, `--accent`, `--rule`
- Consistent with Works and Lines styling
- Smooth transitions and hover effects

## Usage Example

```ruby
work = Work.find_by(name: "Vijñānabhairava")

manuscript = Manuscript.create!(
  work: work,
  title: "vijnanabhairava",
  folios_count: 38,
  pages_count: 76,
  completeness: :incomplete,
  condition: :good,
  material: "Paper",

  identifiers: {
    items: [
      { type: "nmm_record", value: "DSO 00001 5630", source: "National Mission for Manuscripts" },
      { type: "accession", value: "807", source: "Oriental Research Library" },
      { type: "siglum", value: "S. 617", source: nil }
    ]
  },

  physical_attributes: {
    size: "17×10 cm",
    color: "cream / white",
    missing_portions: false,
    illustrations: false
  },

  institution_info: {
    name: "Oriental Research Library",
    location: "University Campus, Hazratbal, Srinagar",
    collection_type: "institutional"
  },

  content_notes: {
    subject: "Saiva",
    remarks: "good round and good handwriting"
  }
)
```

## Querying Examples

```ruby
# Find manuscript by identifier
Manuscript.where("identifiers @> ?",
  { items: [{ type: "accession", value: "807" }] }.to_json)

# Find by institution
Manuscript.where("institution_info->>'name' = ?", "Oriental Research Library")

# Find by condition
Manuscript.where(condition: :good)

# Using helper methods
manuscript.add_identifier(type: "custom_id", value: "XYZ-123")
accession = manuscript.find_identifier("accession")
```

## Integration Points

**Work Show Page:**
Added link to manuscripts with count:
```erb
<%= link_to "Manuscripts (#{@work.manuscripts.count})", work_manuscripts_path(@work) %>
```

## Files Created/Modified

**New Files:**
- `app/controllers/manuscripts_controller.rb`
- `app/models/manuscript.rb`
- `app/views/manuscripts/index.html.erb`
- `app/views/manuscripts/show.html.erb`
- `app/views/manuscripts/new.html.erb`
- `app/views/manuscripts/edit.html.erb`
- `app/views/manuscripts/_form.html.erb`
- `app/views/manuscripts/_manuscript.json.jbuilder`
- `app/views/manuscripts/show.json.jbuilder`
- `app/views/manuscripts/index.json.jbuilder`
- `app/assets/stylesheets/manuscripts.css`
- `db/migrate/20251119013437_create_manuscripts.rb`
- `doc/manuscript_usage_example.rb`

**Modified Files:**
- `app/models/work.rb` - Added `has_many :manuscripts`
- `config/routes.rb` - Added manuscript routes
- `app/views/works/show.html.erb` - Added manuscripts link
- `test/fixtures/manuscripts.yml` - Added example fixture

## Design Decisions

### 1. Flexible Identifier System
Instead of hardcoded columns for accession numbers, NMM records, etc., we use a JSONB array structure that can accommodate any cataloging system:

```json
{
  "items": [
    {"type": "nmm_record", "value": "...", "source": "..."},
    {"type": "accession", "value": "...", "source": "..."}
  ]
}
```

**Benefits:**
- No schema changes needed for new identifier types
- Supports multiple identifiers per manuscript
- Tracks the source/authority for each identifier
- GIN index enables fast queries

### 2. JSONB for Variable Metadata
Physical attributes, institution info, content notes, and preservation details vary widely across manuscripts and cataloging traditions. JSONB provides:
- Flexibility to capture diverse metadata
- No NULL columns for unused fields
- Easy to extend without migrations
- Queryable with PostgreSQL JSON operators

### 3. Enum for Controlled Vocabulary
`completeness` and `condition` use enums because:
- Limited, well-defined set of values
- Frequently queried/filtered
- Better database constraints
- Type safety in Ruby code

### 4. Shallow Routing
Following the pattern used for `lines`, manuscripts use shallow routing:
- Create under work context: `/works/:work_id/manuscripts/new`
- Show/edit/update/destroy are top-level: `/manuscripts/:id`
- Reduces URL nesting complexity

## Testing

A fixture is provided based on the NMM example:

```yaml
vijnanabhairava_manuscript:
  work: one
  title: vijnanabhairava
  folios_count: 38
  pages_count: 76
  # ... (see test/fixtures/manuscripts.yml)
```

## Next Steps (Optional Enhancements)

1. **Manuscript-Line Associations:** Link specific lines to manuscripts they appear in
2. **Image Uploads:** Add manuscript folio images using Active Storage
3. **Search/Filtering:** Advanced search by identifier, institution, condition
4. **Import Tool:** Bulk import from CSV or NMM XML exports
5. **Manuscript Comparison:** Compare different witnesses of the same work
6. **Collation Tool:** Track textual variants across manuscripts
7. **Admin/Permissions:** Restrict manuscript editing to authenticated users

## Conclusion

The manuscripts scaffold provides a complete, production-ready solution for managing manuscript metadata in the MVOT application. The flexible JSONB-based design accommodates diverse cataloging standards while maintaining queryability and performance. The implementation follows Rails conventions and integrates seamlessly with the existing codebase.
