# Services

## SanskritAnalyzer

A service for analyzing and translating Sanskrit text using LLM (currently OpenAI).

### Features

- **Analyze**: Decompose Sanskrit text into sandhi segments with morphological analysis
- **Translate**: Translate Sanskrit text to English (or other supported languages)
- **Parse**: Parse and validate LLM JSON responses

### Usage

#### Basic Analysis

```ruby
# Analyze any Sanskrit text (not just Line records)
analyzer = SanskritAnalyzer.new("जगदर्णवमग्नानां")
raw_json = analyzer.analyze

# Parse the response
parsed = analyzer.parse_analysis(raw_json)
# => [{"original" => "जगदर्णवमग्नानां", "items" => [...]}]
```

#### Translation

```ruby
analyzer = SanskritAnalyzer.new("तारकं तारकान्तकम्")
translation = analyzer.translate(lang: :en)
# => "The savior, destroyer of Tāraka"
```

#### Combined Analysis and Parsing

```ruby
analyzer = SanskritAnalyzer.new("धर्मक्षेत्रे कुरुक्षेत्रे")
parsed = analyzer.analyze_and_parse
# Returns parsed structure directly
```

#### Custom Provider

```ruby
# Use a different LLM provider (default is :openai)
analyzer = SanskritAnalyzer.new("नमः शिवाय", provider: :anthropic)
```

#### Streaming Support

```ruby
analyzer = SanskritAnalyzer.new("ॐ नमो भगवते वासुदेवाय")

# With streaming callback
analyzer.analyze(stream: true) do |chunk|
  print chunk
end

# Or translation with streaming
analyzer.translate(lang: :en, stream: true) do |chunk|
  print chunk
end
```

### Integration with Line Model

The `Line` model uses `SanskritAnalyzer` internally:

```ruby
line = Line.find(123)

# These methods delegate to SanskritAnalyzer
line.analyze              # Analyzes line.raw_line
line.translate!(lang: :en) # Translates and saves
line.analyze_and_ingest!  # Full workflow
```

### Error Handling

```ruby
# Invalid text
SanskritAnalyzer.new("")
# => ArgumentError: text cannot be blank

# Invalid JSON
analyzer.parse_analysis("not json")
# => JSON::ParserError

# Invalid structure
analyzer.parse_analysis('{"not": "an array"}')
# => ArgumentError: expected an array payload

# Unsupported language
analyzer.translate(lang: :fr)
# => ArgumentError: Unsupported language: fr
```

### Response Format

The analyzed text returns a structured JSON format:

```json
[
  {
    "original": "जगदर्णवमग्नानां",
    "items": [
      {
        "form": "जगत्",
        "lemma": "जगत्",
        "pos": "noun",
        "gram": "neuter noun",
        "gloss": "world; universe; all that exists"
      },
      {
        "form": "अर्णव",
        "lemma": "अर्णव",
        "pos": "noun",
        "gram": "masculine noun",
        "gloss": "ocean; sea"
      }
    ]
  }
]
```

## CriticalApparatusParser

A service for parsing markdown critical apparatus into structured JSON format.

### Expected Format

The parser expects markdown in the following structure:

```markdown
## MVT 1.1cd
### Lemma
- **Devanāgarī:** ...
- **IAST:** ...
- **Translation:** ...
### Variants
| Source | Devanāgarī | IAST | Translation |
...
### Notes
1. ...
### Cross-references
- ...
```

### Features

- Parses markdown critical apparatus entries
- Extracts lemma information (Devanāgarī, IAST, Translation)
- Parses variant readings from tabular format
- Captures notes and cross-references
- Validates structure and returns structured JSON

### Usage

See test file for detailed examples.

## CriticalApparatusRenderer

A service for rendering structured critical apparatus data to various output formats.

### Features

- Converts structured JSON critical apparatus data to markdown
- Supports multiple output formats
- Uses CommonMarker for markdown processing
- Ensures consistent formatting across renderings

### Usage

See test file for detailed examples.
