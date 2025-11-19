# Example: Creating reading records for manuscript variants
# Run with: bin/rails runner doc/reading_usage_example.rb

# Find the work and line
work = Work.find_by(name: "Vijñānabhairava")
unless work
  puts "Error: Work 'Vijñānabhairava' not found!"
  exit 1
end

# Find or create a line for demonstration
line = work.lines.find_by(locus: "VB 1.1ab")
unless line
  puts "Creating example line VB 1.1ab..."
  line = work.lines.create!(
    locus: "VB 1.1ab",
    raw_line: "श्रीदेवी उवाच | श्रुतं देव मया सर्वं रुद्रयामलसम्भवम् |",
    iast: "śrīdevī uvāca | śrutaṃ deva mayā sarvaṃ rudrayāmalasambhavam |"
  )
end

puts "Using line: #{line.locus}"
puts "Text: #{line.raw_line}"
puts ""

# Find the manuscript we created earlier
manuscript = work.manuscripts.find_by(title: "vijnanabhairava")
unless manuscript
  puts "Error: Manuscript 'vijnanabhairava' not found!"
  puts "Please run: bin/rails runner doc/manuscript_usage_example.rb first"
  exit 1
end

puts "Using manuscript: #{manuscript.title} (#{manuscript.primary_identifier})"
puts ""

# Example 1: Simple orthographic variant
# Lemma: "श्रुतं" → Variant: "श्रुतम्"
reading1 = Reading.find_or_create_by(
  manuscript: manuscript,
  line: line,
  lemma_text: "श्रुतं",
  lemma_occurrence: nil
) do |r|
  r.reading_text = "श्रुतम्"
  r.certainty = :certain
  r.witness_type = :primary
  r.folio_reference = "1r"
  r.scripts = {
    "iast" => "śrutam",
    "lemma_iast" => "śrutaṃ"
  }
  r.lemma_context = {
    "preceding_text" => "श्रीदेवी उवाच | ",
    "following_text" => " देव मया"
  }
  r.collation_data = {
    "variant_type" => "orthographic",
    "significance" => "minor"
  }
  r.pdf_link = {
    "url" => "skim:///Users/toeinriver/Downloads/Vijñānabhairava/807_Vigyan_Bhairava_SharadaManuscript.pdf",
    "page" => 1,
    "point" => [ 455, 515 ]
  }
end

if reading1.persisted?
  puts "✓ Reading 1 created: #{reading1.apparatus_entry}"
  puts "  Lemma: #{reading1.lemma_text} → Variant: #{reading1.reading_text}"
  puts "  Siglum: #{reading1.siglum}"
  puts "  Certainty: #{reading1.certainty}"
  if reading1.skim_url
    puts "  PDF: #{reading1.skim_url}"
  end
  puts ""
else
  puts "  (Reading 1 already exists)"
  puts ""
end

# Example 2: Lexical variant with correction
# Lemma: "सर्वं" → Variant: "सर्वम्" (corrected reading)
reading2 = Reading.find_or_create_by(
  manuscript: manuscript,
  line: line,
  lemma_text: "सर्वं",
  lemma_occurrence: nil
) do |r|
  r.reading_text = "सर्वम्"
  r.certainty = :probable
  r.witness_type = :corrected
  r.folio_reference = "1r"
  r.scripts = {
    "iast" => "sarvam",
    "lemma_iast" => "sarvaṃ"
  }
  r.textual_features = {
    "hand" => "corrector",
    "resp" => "later_hand",
    "type" => "orthographic"
  }
  r.apparatus_notes = {
    "scribal_corrections" => {
      "original" => "सर्वम्",
      "corrected" => "सर्वं",
      "correction_type" => "later"
    },
    "paleographic_notes" => "Correction in darker ink, possibly different hand"
  }
  r.collation_data = {
    "variant_type" => "orthographic",
    "significance" => "minor",
    "agreement_group" => [ "N2" ]
  }
end

if reading2.persisted?
  puts "✓ Reading 2 created: #{reading2.apparatus_entry}"
  puts "  Lemma: #{reading2.lemma_text} → Variant: #{reading2.reading_text}"
  puts "  Siglum: #{reading2.siglum} (note superscript ² for corrected)"
  puts "  Certainty: #{reading2.certainty}#{reading2.certainty_symbol}"
  puts "  Witness type: #{reading2.witness_type}"
  puts ""
else
  puts "  (Reading 2 already exists)"
  puts ""
end

# Display summary
puts "=" * 60
puts "Summary"
puts "=" * 60
puts "Line: #{line.locus}"
puts "Text: #{line.raw_line}"
puts "Total readings for this line: #{line.readings.count}"
puts ""
puts "Apparatus format:"
line.readings.each do |r|
  puts "  #{r.lemma_text}] #{r.apparatus_entry}"
end
puts ""
puts "View readings at: http://localhost:3000/lines/#{line.id}/readings"
puts "View line at: http://localhost:3000/lines/#{line.id}"
