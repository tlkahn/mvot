require "rbai"

class Line < ApplicationRecord
  belongs_to :work
  has_many :originals, -> { order(:seq) }, dependent: :destroy
  validates :raw_line, presence: true

  def analyze
    g = GenaiClient.new(provider: :openai, stream: true)
    full_response = ""
    g.generate_content(llm_instruction(self.raw_line)) do |chunk|
      full_response += chunk
    end
    puts "rbai full_response: #{full_response}"
    full_response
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

    Rails.logger.level = 0  # Enable debug level logging
    payload = JSON.parse(clean_llm_json(json_str))
    raise ArgumentError, "expected an array payload" unless payload.is_a?(Array)

    ActiveRecord::Base.transaction do
      lock!
      originals.destroy_all

      payload.each_with_index do |group, oi|
        raise ArgumentError, "payload[#{oi}] must be an object" unless group.is_a?(Hash)

        original_text = String(group.fetch("original")).strip

        raw_items = group.fetch("items")
        raise ArgumentError, "items must be an array at group #{oi}" unless raw_items.is_a?(Array)

        # NEW: normalize items — flatten nested arrays like [[{...}]] -> [{...}]
        items = raw_items.flatten.compact
        raise ArgumentError, "items must be a non-empty array at group #{oi}" if items.empty?

        o = originals.create!(original: original_text, seq: oi + 1)

        items.each_with_index do |it, ii|
          unless it.is_a?(Hash)
            raise ArgumentError, "items[#{ii}] at group #{oi} must be an object, got #{it.class}: #{it.inspect}"
          end

          # Optional: strict key check for clearer errors
          required = %w[form lemma pos gram gloss grammar_notes]
          missing  = required.reject { |k| it.key?(k) }
          raise KeyError, "Missing field(s) at group #{oi} item #{ii}: #{missing.join(', ')}" unless missing.empty?

          o.items.create!(
            seq:   ii + 1,
            form:  String(it.fetch("form")).strip,
            lemma: String(it.fetch("lemma")).strip,
            pos:   String(it.fetch("pos")).strip,
            gram:  String(it.fetch("gram")).strip,
            gloss: String(it.fetch("gloss")).strip,
            grammar_notes: String(it.fetch("grammar_notes")).strip
          )
        end
      end
    end

    true
  rescue JSON::ParserError => e
    errors.add(:base, "Invalid JSON: #{e.message}")
    false
  rescue KeyError, ArgumentError => e
    errors.add(:base, e.message)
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
            "gloss": "world; universe; all that exists",
            "grammar_notes": "Neuter -t stem used substantively; in compounds appears as जगद्- before a following vowel/sonant by voicing sandhi of final -t (जगत् + अर्णव → जगदर्णव). First member of a determinative (tatpuruṣa) compound."
          },
          {
            "form": "अर्णव",
            "lemma": "अर्णव",
            "pos": "noun",
            "gram": "masculine noun",
            "gloss": "ocean; sea; vast expanse of water",
            "grammar_notes": "Masculine -a stem; internal member of the compound with preceding जगद्-, yielding जगदर्णव ‘world-ocean’."
          },
          {
            "form": "मग्नं",
            "lemma": "मग्न",
            "pos": "participle",
            "gram": "past passive participle of √maj",
            "gloss": "immersed; sunken; plunged",
            "grammar_notes": "PPP stem मग्न- ‘immersed’; in the surface form of the compound it combines with the genitive plural ending -आनाम् to give मग्नानाम् ‘of (those) immersed’. PPP expresses resultant state."
          },
          {
            "form": "आनाम्",
            "lemma": "आनाम्",
            "pos": "suffix",
            "gram": "genitive plural ending",
            "gloss": "of (those who…)",
            "grammar_notes": "Genitive plural case ending; here attached to PPP stem मग्न- → मग्नानाम्, marking ‘of those who are immersed’. Frequently used to make possessive/partitive relations over an entire compound."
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
            "gloss": "savior; deliverer; one who enables crossing over",
            "grammar_notes": "Neuter -a stem; accusative singular -am. As common noun means ‘savior/deliverer’; may also be understood as the proper name Tāraka depending on context."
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
            "gloss": "Tāraka (name of a demon); also means savior",
            "grammar_notes": "First member of a dependent (ṣaṣ्ठी-tatpuruṣa) compound with अन्तक ‘destroyer’: ‘destroyer of Tāraka’."
          },
          {
            "form": "अन्तकम्",
            "lemma": "अन्तक",
            "pos": "noun",
            "gram": "neuter noun; accusative singular",
            "gloss": "destroyer; ender; killer",
            "grammar_notes": "Head of the compound; internal sandhi: तारक + अन्तक → तारकान्तक (a + a → ā). Entire compound declines as neuter accusative singular: तारकान्तकम् ‘(the) destroyer of Tāraka’."
          }
        ]
      }
    ]
  end
end
