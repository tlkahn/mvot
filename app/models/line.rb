require "rbai"

class Line < ApplicationRecord
  belongs_to :work
  has_many :originals, -> { order(:seq) }, dependent: :destroy
  validates :raw_line, presence: true

  def analyze
    g = GenaiClient.new(provider: :openai)
    g.generate_content(llm_instruction(self.raw_line))
  end

  def llm_instruction(verse)
    prompt = ""
    prompt << "Decompose this Sanskrit line #{verse} into sandhi segments. " \
    "Return a raw JSON object following the example below. Make sure all words " \
    "in the input are represented in the correct order, as originals and items. " \
    "Output only the JSON with no formatting, whitespace, or markdown code blocks. " \
    "#{json_example}"
    prompt
  end

  def ingest_analysis!(json_str)
    payload = JSON.parse(clean_llm_json(json_str))
    raise ArgumentError, "expected an array payload" unless payload.is_a?(Array)

    ActiveRecord::Base.transaction do
      lock!

      # Reset existing decomposition
      originals.destroy_all

      payload.each_with_index do |group, oi|
        original_text = String(group.fetch("original")).strip
        items         = group.fetch("items")
        raise ArgumentError, "items must be a non-empty array" unless items.is_a?(Array) && !items.empty?

        o = originals.create!(original: original_text, seq: oi + 1)

        items.each_with_index do |it, ii|
          o.items.create!(
            seq:   ii + 1,
            form:  String(it.fetch("form")).strip,   # padaccheda surface (sandhi-preserved)
            lemma: String(it.fetch("lemma")).strip,  # de-sandhied normalized stem
            pos:   String(it.fetch("pos")).strip,
            gram:  String(it.fetch("gram")).strip,
            gloss: String(it.fetch("gloss")).strip
          )
        end
      end
    end

    true
  rescue JSON::ParserError => e
    errors.add(:base, "Invalid JSON: #{e.message}")
    false
  rescue KeyError => e
    errors.add(:base, "Missing field: #{e.message}")
    false
  end

  def analyze_and_ingest!
    raw = analyze
    ingest_analysis!(raw)
  end

  private

  # Be tolerant of accidental code fences from LLMs.
  def clean_llm_json(s)
    s = s.to_s.strip
    s = s.gsub(/\A```(?:json)?\s*|\s*```\z/, "")
    s = s.gsub(/\A`+|`+\z/, "")
    s
  end

  def json_example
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
            "gloss": "ocean; sea; vast expanse of water"
          },
          {
            "form": "मग्नं",
            "lemma": "मग्न",
            "pos": "participle",
            "gram": "past passive participle of √maj",
            "gloss": "immersed; sunken; plunged"
          },
          {
            "form": "आनाम्",
            "lemma": "आनाम्",
            "pos": "suffix",
            "gram": "genitive plural ending",
            "gloss": "of (those who…)"
          }
        ]
      },
      {
        "original": "तारकं",
        "items": [
          {
            "form": "तारकं",
            "lemma": "तारक",
            "pos": "noun",
            "gram": "neuter noun; accusative singular",
            "gloss": "savior; deliverer; one who enables crossing over"
          }
        ]
      },
      {
        "original": "तारकान्तकम्",
        "items": [
          {
            "form": "तारक",
            "lemma": "तारक",
            "pos": "noun",
            "gram": "masculine noun",
            "gloss": "Tāraka (name of a demon); also means savior"
          },
          {
            "form": "अन्तकम्",
            "lemma": "अन्तक",
            "pos": "noun",
            "gram": "neuter noun; accusative singular",
            "gloss": "destroyer; ender; killer"
          }
        ]
      }
    ]
  end

end
