# Example: Creating a manuscript record based on NMM data
# Run with: bin/rails runner doc/manuscript_usage_example.rb

work = Work.find_by(name: "Vijñānabhairava")

unless work
  puts "Error: Work 'Vijñānabhairava' not found!"
  exit 1
end

puts "Using work: #{work.name} (ID: #{work.id})"

# Check if manuscript already exists
existing = work.manuscripts.find_by(title: "vijnanabhairava")
if existing
  puts "Manuscript already exists (ID: #{existing.id})"
  puts "Visit: http://localhost:3000/manuscripts/#{existing.id}"
  exit 0
end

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
    communication_address: "Department of Libraries and Research, Municipal Complex, Karanagar, Srinagar",
    collection_type: "institutional"
  },

  content_notes: {
    subject: "Saiva",
    author: nil,
    commentary: nil,
    commentator: nil,
    keywords: [],
    remarks: "good round and good handwriting"
  },

  preservation_notes: {
    condition_details: {
      bad: false,
      brittle: false,
      worm_eaten: false,
      fungus: false,
      stuck: false
    },
    date_of_manuscript: nil,
    cataloging_source: "Descriptive"
  }
)

puts "\n✓ Manuscript created successfully!"
puts "  ID: #{manuscript.id}"
puts "  Title: #{manuscript.title}"
puts "  Folios: #{manuscript.folios_count}"
puts "  Condition: #{manuscript.condition}"
puts "\nView at: http://localhost:3000/manuscripts/#{manuscript.id}"

# Demonstrate helper methods
puts "\nPrimary identifier: #{manuscript.primary_identifier}"
accession = manuscript.find_identifier("accession")
puts "Accession number: #{accession['value']}"
