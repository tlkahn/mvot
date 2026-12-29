# Nested Locus System - Visual Guide

## Structure Overview

```
┌─────────────────────────────────────────────────────┐
│              Spandakārikā (Root Text)               │
├─────────────────────────────────────────────────────┤
│                                                     │
│  VSpk 1.1  →  yasyonmeṣanimeṣābhyāṃ...             │
│               [ROOT TEXT VERSE]                     │
│               │                                     │
│               ├─→ VSpkC 1.1:1  (Commentary line 1) │
│               ├─→ VSpkC 1.1:2  (Commentary line 2) │
│               ├─→ VSpkC 1.1:3  (Commentary line 3) │
│               ├─→ VSpkC 1.1:4  (Commentary line 4) │
│               └─→ VSpkC 1.1:5  (Commentary line 5) │
│                                                     │
│  VSpk 1.2  →  na kevalaṃ sakala...                 │
│               [ROOT TEXT VERSE]                     │
│               │                                     │
│               ├─→ VSpkC 1.2:1  (Commentary line 1) │
│               └─→ VSpkC 1.2:2  (Commentary line 2) │
│                                                     │
└─────────────────────────────────────────────────────┘
```

## Locus Format Breakdown

### Root Text Format
```
VSpk 1.1
│    │ │
│    │ └─── Verse number
│    └───── Chapter number
└────────── Work abbreviation
```

### Commentary Format
```
VSpkC 1.1:2
│     │ │ │
│     │ │ └─── Commentary line index (sequential)
│     │ └───── Verse number
│     └─────── Chapter number
└───────────── Work abbreviation + "C" suffix
```

## Real World Example: Spandakārikā

```
Work Structure:
├── VSpk 1.1 (Root: Opening maṅgala verse)
│   ├── VSpkC 1.1:1 (Commentary: Explanation of "śam")
│   ├── VSpkC 1.1:2 (Commentary: Explanation of plural "stumaḥ")
│   ├── VSpkC 1.1:3 (Commentary: Analysis of "yasya")
│   ├── VSpkC 1.1:4 (Commentary: Introduction to next line)
│   └── VSpkC 1.1:5 (Commentary: Explanation of śakti-cakra)
│
├── VSpk 1.2 (Root: Continuation)
│   ├── VSpkC 1.2:1 (Commentary on 1.2)
│   └── VSpkC 1.2:2 (Commentary on 1.2)
│
└── VSpk 1.3 (Root: Next verse)
    └── VSpkC 1.3:1 (Commentary on 1.3)
```

## How Helper Methods Parse the Locus

Given a commentary line with locus `"VSpkC 1.1:2"`:

```ruby
line = Line.find_by(locus: "VSpkC 1.1:2")

# Method: commentary?
# Pattern: Check for ":" in locus
# Result: true
line.commentary?  # => true

# Method: root_locus
# Pattern: Remove "C" from abbrev, remove ":digit" from end
# "VSpkC 1.1:2" → "VSpk 1.1"
line.root_locus  # => "VSpk 1.1"

# Method: commentary_index
# Pattern: Extract digit after ":"
# "VSpkC 1.1:2" → 2
line.commentary_index  # => 2

# Method: work_abbreviation
# Pattern: Extract text before first space
# "VSpkC 1.1:2" → "VSpkC"
line.work_abbreviation  # => "VSpkC"

# Method: verse_reference
# Pattern: Extract text after first space
# "VSpkC 1.1:2" → "1.1:2"
line.verse_reference  # => "1.1:2"

# Method: chapter
# Pattern: Extract first digit before "."
# "VSpkC 1.1:2" → 1
line.chapter  # => 1
```

## Database Storage

The beauty of this approach is that everything is stored in a single string field:

```
┌──────────┬────────────┬──────────────────────────────┐
│ id       │ locus      │ raw_line                     │
├──────────┼────────────┼──────────────────────────────┤
│ 1        │ VSpk 1.1   │ yasyonmeṣanimeṣābhyāṃ...    │
│ 2        │ VSpkC 1.1:1│ śam upaśāntāśeṣopatāpa...    │
│ 3        │ VSpkC 1.1:2│ bahuvacanam anugraha...      │
│ 4        │ VSpkC 1.1:3│ yasyeti yathā kasyacid...    │
│ 5        │ VSpk 1.2   │ na kevalaṃ sakala...         │
└──────────┴────────────┴──────────────────────────────┘
```

**No schema changes needed!** The helper methods parse the string at runtime.

## Query Patterns

### Find all commentaries for a root verse

```ruby
root_locus = "VSpk 1.1"
commentaries = Line.where("locus REGEXP ?", "^VSpkC #{root_locus.split.last}:")
                   .order(:locus)

# Result:
# [
#   #<Line locus: "VSpkC 1.1:1">,
#   #<Line locus: "VSpkC 1.1:2">,
#   #<Line locus: "VSpkC 1.1:3">,
#   ...
# ]
```

### Group by root verse

```ruby
work = Work.find_by(slug: "spandakarika")
grouped = work.lines.group_by { |line|
  line.commentary? ? line.root_locus : line.locus
}

# Result:
# {
#   "VSpk 1.1" => [root_line, comm1, comm2, comm3, ...],
#   "VSpk 1.2" => [root_line, comm1, comm2],
#   ...
# }
```

### Display with hierarchy

```ruby
work.lines.each do |line|
  if line.commentary?
    indent = "  " * 2  # Indent commentaries
    marker = "[#{line.commentary_index}]"
    puts "#{indent}#{marker} #{line.locus}"
  else
    puts "#{line.locus} (Root Text)"
  end
end

# Output:
# VSpk 1.1 (Root Text)
#     [1] VSpkC 1.1:1
#     [2] VSpkC 1.1:2
#     [3] VSpkC 1.1:3
# VSpk 1.2 (Root Text)
#     [1] VSpkC 1.2:1
```

## Markdown Import Format

```markdown
# Spandakārikā with Kṣemarāja's Commentary

### Prathamo niḥṣyandaḥ

yasyonmeṣanimeṣābhyāṃ jagataḥ pralayodayau /
taṃ śakticakravibhavaprabhavaṃ śaṃkaraṃ stumaḥ // VSpk 1.1

śam upaśāntāśeṣopatāpaparamānanda... // VSpkC 1.1:1

bahuvacanam anugrahadṛṣṭikaṭākṣitā... // VSpkC 1.1:2

yasyeti yathā kasyacid bhaṭṭārakasya... // VSpkC 1.1:3
```

**Key Points:**
- Use `//` to separate text from locus
- Root text uses format: `VSpk 1.1`
- Commentary uses format: `VSpkC 1.1:1` (note the `:` separator)
- The "C" suffix on abbreviation indicates commentary work

## Supported Work Formats

The system works with any work abbreviation:

```
VSpk    / VSpkC     (Spandakārikā)
AbhTs   / AbhTsC    (Abhinavagupta's Tantrāloka)
BhG     / BhGC      (Bhagavad Gītā)
YS      / YSC       (Yoga Sūtras)
etc.
```

## Flexibility

The system is flexible enough to handle:

- ✅ Different numbering systems (1.1, 15.23, etc.)
- ✅ Multi-digit chapters and verses
- ✅ Multi-digit commentary indices (1.1:100)
- ✅ Any work abbreviation pattern
- ✅ Mixed root text and commentary in same document
- ✅ Multiple works in same import
- ✅ Multiple commentaries on same root verse

## Summary

This nested locus system provides:

1. **Hierarchical Structure** - Clear parent-child relationships
2. **Simple Storage** - Just a string field
3. **Powerful Queries** - Easy to find and group commentaries
4. **Backward Compatible** - Works with existing non-commentary loci
5. **Import Ready** - Markdown importer handles format automatically
