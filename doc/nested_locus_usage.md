# Nested Locus System Usage

This document demonstrates how to use the nested locus system for Sanskrit works with commentaries.

## Overview

The system supports hierarchical citation formats where commentaries reference their root texts:

- Root text: `VSpk 1.1` (Spandakārikā, chapter 1, verse 1)
- Commentary: `VSpkC 1.1:1` (Commentary on VSpk 1.1, line 1)
- Commentary: `VSpkC 1.1:2` (Commentary on VSpk 1.1, line 2)

## Helper Methods

The `Line` model provides several helper methods for working with nested loci:

### `commentary?`

Check if a line is a commentary (contains a colon-separated index):

```ruby
line = Line.find_by(locus: "VSpkC 1.1:2")
line.commentary?  # => true

root_line = Line.find_by(locus: "VSpk 1.1")
root_line.commentary?  # => false
```

### `root_locus`

Get the root text locus that a commentary refers to:

```ruby
line = Line.find_by(locus: "VSpkC 1.1:2")
line.root_locus  # => "VSpk 1.1"

line = Line.find_by(locus: "AbhTsC 5.2:15")
line.root_locus  # => "AbhTs 5.2"
```

### `commentary_index`

Get the sequential index of a commentary line within its root verse:

```ruby
line = Line.find_by(locus: "VSpkC 1.1:2")
line.commentary_index  # => 2

line = Line.find_by(locus: "VSpkC 1.1:15")
line.commentary_index  # => 15
```

### `work_abbreviation`

Extract the work abbreviation from any locus:

```ruby
line = Line.find_by(locus: "VSpk 1.1")
line.work_abbreviation  # => "VSpk"

commentary = Line.find_by(locus: "VSpkC 1.1:2")
commentary.work_abbreviation  # => "VSpkC"
```

### `verse_reference`

Get the verse reference without the work abbreviation:

```ruby
line = Line.find_by(locus: "VSpk 1.1")
line.verse_reference  # => "1.1"

commentary = Line.find_by(locus: "VSpkC 1.1:2")
commentary.verse_reference  # => "1.1:2"
```

### `chapter`

Extract the chapter number (works with both root texts and commentaries):

```ruby
line = Line.find_by(locus: "VSpk 1.1")
line.chapter  # => 1

commentary = Line.find_by(locus: "VSpkC 1.1:2")
commentary.chapter  # => 1
```

## Example Queries

### Find all commentaries for a specific root verse

```ruby
root_line = Line.find_by(locus: "VSpk 1.1")
root_locus = root_line.locus

# Find all lines whose root_locus matches
commentaries = Line.where("locus REGEXP ?", "^VSpkC #{root_locus.split.last}:").order(:locus)
```

Or using a more flexible approach:

```ruby
# Find all lines that are commentaries on "VSpk 1.1"
work = Work.find_by(slug: "spandakarika")
target_root = "VSpk 1.1"

commentaries = work.lines.select { |line| line.root_locus == target_root }
```

### Group lines by root verse

```ruby
work = Work.find_by(slug: "spandakarika")

grouped = work.lines.group_by do |line|
  line.commentary? ? line.root_locus : line.locus
end

# Result:
# {
#   "VSpk 1.1" => [root_line, commentary_1, commentary_2],
#   "VSpk 1.2" => [root_line, commentary_1]
# }
```

### Display commentary hierarchy

```ruby
work = Work.find_by(slug: "spandakarika")

work.lines.where(locus: ["VSpk 1.1", "VSpkC 1.1:1", "VSpkC 1.1:2"]).each do |line|
  if line.commentary?
    puts "  #{line.locus} (commentary #{line.commentary_index} on #{line.root_locus})"
  else
    puts "#{line.locus} (root text)"
  end
end

# Output:
# VSpk 1.1 (root text)
#   VSpkC 1.1:1 (commentary 1 on VSpk 1.1)
#   VSpkC 1.1:2 (commentary 2 on VSpk 1.1)
```

## Importing Works with Commentaries

When importing markdown files, use the standard format with the colon separator:

```markdown
# Spandakārikā with Commentary

### Prathamo niḥṣyandaḥ

yasyonmeṣanimeṣābhyāṃ jagataḥ pralayodayau // VSpk 1.1

śam upaśāntāśeṣopatāpaparamānandādvayamaya... // VSpkC 1.1:1
bahuvacanam anugrahadṛṣṭikaṭākṣitāśeṣānugrāhyābhedaprathanāya // VSpkC 1.1:2
```

The MarkdownImporter will:
- Preserve these locus values as-is in the database
- Automatically detect commentary format (`:` separator)
- Log commentary information during import for verification
- All helper methods will work automatically after import

### Testing the Import

A sample commentary markdown file is available at `doc/sample_commentary_import.md`.

To test the import functionality:

```bash
bin/rails runner doc/test_commentary_import.rb
```

This will demonstrate:
- Parsing and previewing mixed root text and commentary
- Using all the helper methods on imported lines
- Finding commentaries for a specific root verse

## Migration Notes

This implementation:
- ✅ Requires no schema changes
- ✅ Works with existing data
- ✅ Compatible with existing chapter navigation
- ✅ Easy to extend for different citation formats
- ✅ Maintains backward compatibility with non-commentary works
