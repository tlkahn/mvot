# Script to convert manuscript sigla to {ms:SIGLUM} format in database note fields
#
# Usage: bin/rails runner lib/scripts/convert_sigla_to_semantic.rb
#
# This script processes note fields at all levels:
# - Line.translation_en
# - Line.critical_apparatus
# - Item.notes (including testt frontmatter)
# - Reading.editorial_notes
#
# Single letter sigla (A-Z) are skipped to avoid false positives and should be updated manually.

# Sigla to convert (excluding single letters which need manual review)
SIGLA_TO_CONVERT = %w[
  B28 C4245 S617 S779 S999 N_A276_14 S1328 S2145 S7716 A9 S1409 IM127 S1491 S1661
].freeze

# Single letter sigla to skip (will need manual review)
SKIP_SINGLE_LETTERS = %w[G C B].freeze

def convert_sigla_in_text(text, siglum)
  return text if text.blank?

  # Escape special regex characters in siglum (for underscores, etc.)
  escaped_siglum = Regexp.escape(siglum)

  # Match siglum with word boundaries, but not if preceded by {ms:
  # This avoids double-conversion and partial matches
  pattern = /(?<!\{ms:)(?<![A-Za-z0-9_])(#{escaped_siglum})(?![A-Za-z0-9_])/

  text.gsub(pattern, '{ms:\1}')
end

def convert_html_subscript_sigla(text)
  return text if text.blank?

  # Match sigla formatted as LETTER<sub>NUMBER</sub> (e.g., C<sub>4245</sub>)
  # But not if already inside {ms:...}
  # Captures: letter prefix and subscript content
  pattern = /(?<!\{ms:)([A-Z]+)<sub>([^<]+)<\/sub>/i

  text.gsub(pattern) do |_match|
    letters = $1
    subscript = $2
    "{ms:#{letters}#{subscript}}"
  end
end

def convert_all_sigla(text)
  return text if text.blank?

  result = text

  # First, convert HTML subscript format (e.g., C<sub>4245</sub> -> {ms:C4245})
  result = convert_html_subscript_sigla(result)

  # Then, convert plain text sigla
  SIGLA_TO_CONVERT.each do |siglum|
    result = convert_sigla_in_text(result, siglum)
  end
  result
end

def count_changes(original, converted)
  return 0 if original.blank? || converted.blank?
  converted.scan(/\{ms:[^}]+\}/).length - original.scan(/\{ms:[^}]+\}/).length
end

def main
  puts "=" * 70
  puts "Manuscript Sigla Conversion Script (Database)"
  puts "=" * 70
  puts
  puts "Sigla to convert: #{SIGLA_TO_CONVERT.join(', ')}"
  puts "Single-letter sigla skipped: #{SKIP_SINGLE_LETTERS.join(', ')}"
  puts

  changes_summary = {
    lines_translation: { count: 0, records: [] },
    lines_critical_apparatus: { count: 0, records: [] },
    items_notes: { count: 0, records: [] },
    readings_editorial_notes: { count: 0, records: [] }
  }

  # Process Line.translation_en
  puts "Scanning Line.translation_en..."
  Line.where.not(translation_en: [ nil, "" ]).find_each do |line|
    converted = convert_all_sigla(line.translation_en)
    if converted != line.translation_en
      changes = count_changes(line.translation_en, converted)
      changes_summary[:lines_translation][:count] += changes
      changes_summary[:lines_translation][:records] << { id: line.id, locus: line.locus, changes: changes, original: line.translation_en, converted: converted }
    end
  end

  # Process Line.critical_apparatus
  puts "Scanning Line.critical_apparatus..."
  Line.where.not(critical_apparatus: [ nil, "" ]).find_each do |line|
    converted = convert_all_sigla(line.critical_apparatus)
    if converted != line.critical_apparatus
      changes = count_changes(line.critical_apparatus, converted)
      changes_summary[:lines_critical_apparatus][:count] += changes
      changes_summary[:lines_critical_apparatus][:records] << { id: line.id, locus: line.locus, changes: changes, original: line.critical_apparatus, converted: converted }
    end
  end

  # Process Item.notes
  puts "Scanning Item.notes..."
  Item.where.not(notes: [ nil, "" ]).find_each do |item|
    converted = convert_all_sigla(item.notes)
    if converted != item.notes
      changes = count_changes(item.notes, converted)
      changes_summary[:items_notes][:count] += changes
      changes_summary[:items_notes][:records] << { id: item.id, form: item.form, changes: changes, original: item.notes, converted: converted }
    end
  end

  # Process Reading.editorial_notes
  puts "Scanning Reading.editorial_notes..."
  Reading.where.not(editorial_notes: [ nil, "" ]).find_each do |reading|
    converted = convert_all_sigla(reading.editorial_notes)
    if converted != reading.editorial_notes
      changes = count_changes(reading.editorial_notes, converted)
      changes_summary[:readings_editorial_notes][:count] += changes
      changes_summary[:readings_editorial_notes][:records] << { id: reading.id, lemma: reading.lemma_text, changes: changes, original: reading.editorial_notes, converted: converted }
    end
  end

  puts
  puts "=" * 70
  puts "SUMMARY"
  puts "=" * 70
  puts
  puts "Line.translation_en:       #{changes_summary[:lines_translation][:count]} sigla in #{changes_summary[:lines_translation][:records].length} record(s)"
  puts "Line.critical_apparatus:   #{changes_summary[:lines_critical_apparatus][:count]} sigla in #{changes_summary[:lines_critical_apparatus][:records].length} record(s)"
  puts "Item.notes:                #{changes_summary[:items_notes][:count]} sigla in #{changes_summary[:items_notes][:records].length} record(s)"
  puts "Reading.editorial_notes:   #{changes_summary[:readings_editorial_notes][:count]} sigla in #{changes_summary[:readings_editorial_notes][:records].length} record(s)"
  puts

  total_changes = changes_summary.values.sum { |v| v[:count] }
  total_records = changes_summary.values.sum { |v| v[:records].length }

  if total_changes == 0
    puts "No sigla found to convert."
    return
  end

  puts "Total: #{total_changes} sigla replacements in #{total_records} record(s)"
  puts

  # Show detailed preview
  puts "=" * 70
  puts "DETAILED PREVIEW"
  puts "=" * 70

  changes_summary.each do |field_type, data|
    next if data[:records].empty?

    puts
    puts "--- #{field_type} ---"
    data[:records].first(5).each do |record|
      case field_type
      when :lines_translation, :lines_critical_apparatus
        puts "  Line ##{record[:id]} (#{record[:locus]}): #{record[:changes]} change(s)"
      when :items_notes
        puts "  Item ##{record[:id]} (#{record[:form]}): #{record[:changes]} change(s)"
      when :readings_editorial_notes
        puts "  Reading ##{record[:id]} (#{record[:lemma]}): #{record[:changes]} change(s)"
      end

      # Show a snippet of the change
      original_snippet = record[:original].to_s.gsub(/\s+/, " ").truncate(80)
      converted_snippet = record[:converted].to_s.gsub(/\s+/, " ").truncate(80)
      puts "    Before: #{original_snippet}"
      puts "    After:  #{converted_snippet}"
    end

    if data[:records].length > 5
      puts "  ... and #{data[:records].length - 5} more record(s)"
    end
  end

  puts
  print "Apply these changes? (yes/no): "
  response = $stdin.gets&.strip&.downcase

  if response == "yes"
    puts
    puts "Applying changes..."

    # Update Line.translation_en
    changes_summary[:lines_translation][:records].each do |record|
      Line.find(record[:id]).update_column(:translation_en, record[:converted])
    end
    puts "  Updated #{changes_summary[:lines_translation][:records].length} Line.translation_en record(s)"

    # Update Line.critical_apparatus
    changes_summary[:lines_critical_apparatus][:records].each do |record|
      Line.find(record[:id]).update_column(:critical_apparatus, record[:converted])
    end
    puts "  Updated #{changes_summary[:lines_critical_apparatus][:records].length} Line.critical_apparatus record(s)"

    # Update Item.notes
    changes_summary[:items_notes][:records].each do |record|
      Item.find(record[:id]).update_column(:notes, record[:converted])
    end
    puts "  Updated #{changes_summary[:items_notes][:records].length} Item.notes record(s)"

    # Update Reading.editorial_notes
    changes_summary[:readings_editorial_notes][:records].each do |record|
      Reading.find(record[:id]).update_column(:editorial_notes, record[:converted])
    end
    puts "  Updated #{changes_summary[:readings_editorial_notes][:records].length} Reading.editorial_notes record(s)"

    puts
    puts "Done! #{total_records} record(s) updated with #{total_changes} sigla conversions."
    puts
    puts "REMINDER: Single-letter sigla (#{SKIP_SINGLE_LETTERS.join(', ')}) need manual review."
  else
    puts
    puts "Aborted. No changes made."
  end
end

main
