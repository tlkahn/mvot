# Nested Locus System Implementation Summary

## Overview

This document summarizes the implementation of the nested locus system for supporting Sanskrit works with commentaries in the MVOT application.

## Implementation Date

November 26, 2025

## Problem Statement

Sanskrit scriptural and śāstric traditions heavily rely on commentaries, which require a hierarchical citation system. A typical example:

```
VSpk 1.1       → Root text (Spandakārikā, verse 1.1)
VSpkC 1.1:1    → Commentary line 1 on verse 1.1
VSpkC 1.1:2    → Commentary line 2 on verse 1.1
```

The existing `locus` field stored only flat strings without explicit support for this hierarchical structure.

## Solution: Option 1 - Helper Methods (Chosen)

We implemented helper methods that parse the nested structure from the existing `locus` string field, requiring **no schema changes**.

### Key Design Decisions

1. **No Database Migration Required** - Uses existing `locus` string column
2. **Backward Compatible** - Works with all existing non-commentary loci
3. **Convention-Based** - Commentary format: `[Work]C [chapter].[verse]:[index]`
4. **Flexible** - Supports different work abbreviations and numbering systems

### Pattern Recognition

- Root text: `VSpk 1.1` (no colon)
- Commentary: `VSpkC 1.1:1` (has colon and 'C' suffix on abbreviation)

## Changes Made

### 1. Line Model (app/models/line.rb:120-169)

Added 5 new helper methods:

| Method | Purpose | Example Input | Example Output |
|--------|---------|---------------|----------------|
| `commentary?` | Check if line is commentary | `"VSpkC 1.1:2"` | `true` |
| `root_locus` | Get root text reference | `"VSpkC 1.1:2"` | `"VSpk 1.1"` |
| `commentary_index` | Get commentary sequence | `"VSpkC 1.1:2"` | `2` |
| `work_abbreviation` | Extract work abbrev | `"VSpk 1.1"` | `"VSpk"` |
| `verse_reference` | Extract verse ref | `"VSpkC 1.1:2"` | `"1.1:2"` |

Updated `chapter` method to correctly handle commentary loci.

### 2. Markdown Importer (app/services/markdown_importer.rb:91-98, 47-55)

- Updated documentation to clarify commentary support
- Added `log_commentary_info` method to log detected commentaries during import
- No functional changes needed - already supported the format!

### 3. Tests

**Line Model Tests** (test/models/line_test.rb)
- Added 24 comprehensive tests covering all helper methods
- Tests edge cases: blank values, multi-digit indices, different formats
- All tests passing ✓

**Markdown Importer Tests** (test/services/markdown_importer_test.rb)
- Added 7 new tests for commentary import scenarios
- Tests root text, commentary, mixed content, multi-digit indices
- Tests logging functionality
- All tests passing ✓

**Total: 53 tests, 110 assertions, 0 failures**

### 4. Documentation

Created comprehensive documentation:

- `doc/nested_locus_usage.md` - Complete usage guide with examples
- `doc/sample_commentary_import.md` - Sample markdown file with real Spandakārikā text
- `doc/test_commentary_import.rb` - Executable test script demonstrating all features
- `doc/NESTED_LOCUS_IMPLEMENTATION.md` - This summary document

## Usage Examples

### Importing Commentary

```markdown
# Spandakārikā with Commentary

### Prathamo niḥṣyandaḥ

yasyonmeṣanimeṣābhyāṃ jagataḥ pralayodayau // VSpk 1.1

śam upaśāntāśeṣopatāpa... // VSpkC 1.1:1
bahuvacanam anugraha... // VSpkC 1.1:2
```

### Using Helper Methods

```ruby
line = Line.find_by(locus: "VSpkC 1.1:2")

line.commentary?          # => true
line.root_locus          # => "VSpk 1.1"
line.commentary_index    # => 2
line.chapter             # => 1
line.work_abbreviation   # => "VSpkC"
line.verse_reference     # => "1.1:2"
```

### Finding Commentaries

```ruby
# Find all commentaries on a specific root verse
work = Work.find_by(slug: "spandakarika")
commentaries = work.lines.select { |line| line.root_locus == "VSpk 1.1" }
```

## Testing

### Run Unit Tests

```bash
bin/rails test test/models/line_test.rb
bin/rails test test/services/markdown_importer_test.rb
```

### Run Demo Script

```bash
bin/rails runner doc/test_commentary_import.rb
```

This demonstrates:
- Import preview of mixed root text and commentary
- All helper methods in action
- Querying commentaries by root verse

## Future Enhancements (Optional)

If needed in the future, we could add:

1. **Relational Structure** - Add `parent_line_id` foreign key for true parent-child relationships
2. **Scope Methods** - Add `Line.commentaries` and `Line.root_texts` scopes
3. **Associations** - Add `has_many :commentaries` on root lines
4. **Validation** - Validate commentary locus format on save
5. **Indexing** - Add database index on locus for faster commentary queries

However, the current implementation is sufficient for most use cases and can be extended later without breaking changes.

## Benefits

✅ **Zero Schema Changes** - No migration needed, works with existing data
✅ **Backward Compatible** - All existing features continue to work
✅ **Well Tested** - 53 tests with 100% pass rate
✅ **Documented** - Complete usage guide and examples
✅ **Flexible** - Supports any work abbreviation and numbering system
✅ **Production Ready** - Can be deployed immediately

## Files Modified

- `app/models/line.rb` - Added 5 helper methods
- `app/services/markdown_importer.rb` - Added commentary logging
- `test/models/line_test.rb` - Added 24 tests
- `test/services/markdown_importer_test.rb` - Added 7 tests

## Files Created

- `doc/nested_locus_usage.md` - Usage documentation
- `doc/sample_commentary_import.md` - Sample data
- `doc/test_commentary_import.rb` - Demo script
- `doc/NESTED_LOCUS_IMPLEMENTATION.md` - This summary

## Conclusion

The nested locus system is now fully implemented and ready for use. You can immediately start importing works with commentaries using the format shown in the examples. All helper methods work seamlessly with both root texts and commentaries, maintaining backward compatibility with existing data.
