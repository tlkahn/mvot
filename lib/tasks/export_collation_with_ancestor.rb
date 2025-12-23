# Rails runner script to export readings data with Ancestor column for stemmatological analysis
#
# Usage:
#   rails runner lib/tasks/export_collation_with_ancestor.rb [work_id] [output_path]
#
# This version adds an "Ancestor" column based on adopted_variants from each Line.
# The Ancestor represents the philologically reconstructed original reading.

require "csv"

class CollationExporterWithAncestor
  def initialize(work_id, output_path = nil)
    @work = Work.find(work_id)
    @output_path = output_path || "vbh_collation_with_ancestor.csv"
    @lacunae_by_manuscript = load_lacunae
  end

  # Load all active lacunae for this work, grouped by manuscript
  def load_lacunae
    lacunae = Lacuna.active.for_work(@work).includes(:manuscript)
    lacunae.group_by(&:manuscript)
  end

  def export
    puts "Exporting collation data with Ancestor for: #{@work.name}"
    puts "=" * 60

    # Get all readings for this work with associated data
    readings = Reading
      .joins(:line, :manuscript)
      .where(lines: { work_id: @work.id })
      .includes(:line, :manuscript)
      .order("lines.locus", "readings.lemma_text", "readings.lemma_occurrence")

    if readings.empty?
      puts "No readings found for this work."
      return
    end

    # Get all manuscripts for this work
    manuscripts = @work.manuscripts.order(:id)
    sigla = manuscripts.map(&:siglum).compact

    if sigla.empty?
      puts "No manuscripts with sigla found."
      return
    end

    puts "Found #{readings.count} readings across #{sigla.count} manuscripts"
    puts "Manuscripts: #{sigla.join(', ')}"
    puts "Lacunae loaded for #{@lacunae_by_manuscript.count} manuscripts"
    puts

    # Group readings by locus
    loci = {}
    loci_lemma = {}
    loci_line = {}  # Track which line each locus comes from

    readings.each do |reading|
      locus_key = build_locus_key(reading)
      loci[locus_key] ||= {}
      loci_lemma[locus_key] ||= reading.lemma_text
      loci_line[locus_key] ||= reading.line

      siglum = reading.manuscript.siglum
      next unless siglum.present?

      loci[locus_key][siglum] = reading.reading_text
    end

    # Fill in silent manuscripts with lemma_text
    loci.each do |locus_key, manuscript_readings|
      lemma_text = loci_lemma[locus_key]
      next unless lemma_text.present?

      sigla.each do |siglum|
        manuscript_readings[siglum] ||= lemma_text
      end
    end

    puts "Found #{loci.count} variant loci"

    # Count lines with adopted variants
    lines_with_adoptions = @work.lines.where.not(adopted_variants: {})
    puts "Lines with adopted variants: #{lines_with_adoptions.count}"
    puts

    # Build collation matrix with Ancestor
    collation_matrix = {}
    reading_legend = {}
    ancestor_readings = {}  # Track adopted readings for Ancestor column
    adoption_stats = { matched: 0, unmatched: 0, no_adoption: 0 }
    lacuna_stats = { affected: 0 }

    loci.each do |locus_key, manuscript_readings|
      unique_readings = manuscript_readings.values.uniq.compact
      next if unique_readings.length < 2

      # Assign numeric codes (1, 2, 3...)
      reading_codes = {}
      unique_readings.each_with_index do |reading_text, idx|
        reading_codes[reading_text] = idx + 1
      end

      reading_legend[locus_key] = reading_codes.invert

      # Get line and lemma for lacuna checking
      line = loci_line[locus_key]
      lemma_text = loci_lemma[locus_key]
      verse_locus = extract_verse_locus(line)

      # Build row for this locus
      collation_matrix[locus_key] = {}
      sigla.each do |siglum|
        manuscript = manuscripts.find { |m| m.siglum == siglum }

        # Check if this locus/lemma is affected by a lacuna for this manuscript
        if manuscript && lacuna_affects?(manuscript, verse_locus, lemma_text)
          collation_matrix[locus_key][siglum] = :lacuna
          lacuna_stats[:affected] += 1
        else
          reading_text = manuscript_readings[siglum]
          if reading_text.present?
            collation_matrix[locus_key][siglum] = reading_codes[reading_text]
          else
            collation_matrix[locus_key][siglum] = nil
          end
        end
      end

      # Determine Ancestor reading from adopted_variants
      line = loci_line[locus_key]
      lemma_text = loci_lemma[locus_key]

      if line && line.adopted_variants.present?
        # Check if there's an adopted reading for this lemma
        adopted_reading = line.adopted_reading_for(lemma_text)

        if adopted_reading.present?
          # Find the code for the adopted reading
          if reading_codes.key?(adopted_reading)
            ancestor_readings[locus_key] = reading_codes[adopted_reading]
            adoption_stats[:matched] += 1
          else
            # Adopted reading doesn't match any variant exactly
            # This might happen if the adopted reading has slightly different form
            # Try fuzzy match
            fuzzy_match = reading_codes.keys.find { |r| normalize_reading(r) == normalize_reading(adopted_reading) }
            if fuzzy_match
              ancestor_readings[locus_key] = reading_codes[fuzzy_match]
              adoption_stats[:matched] += 1
            else
              ancestor_readings[locus_key] = nil  # No match found
              adoption_stats[:unmatched] += 1
              puts "  Warning: No match for adopted reading at #{locus_key}"
              puts "    Adopted: '#{adopted_reading}'"
              puts "    Available: #{reading_codes.keys.inspect}"
            end
          end
        else
          # No adoption for this lemma - use lemma_text (vulgate) as default
          if reading_codes.key?(lemma_text)
            ancestor_readings[locus_key] = reading_codes[lemma_text]
          else
            ancestor_readings[locus_key] = nil
          end
          adoption_stats[:no_adoption] += 1
        end
      else
        # Line has no adopted variants - use lemma_text as default
        if reading_codes.key?(lemma_text)
          ancestor_readings[locus_key] = reading_codes[lemma_text]
        else
          ancestor_readings[locus_key] = nil
        end
        adoption_stats[:no_adoption] += 1
      end
    end

    if collation_matrix.empty?
      puts "No variant loci found."
      return
    end

    puts "Adoption stats:"
    puts "  Matched: #{adoption_stats[:matched]}"
    puts "  Unmatched: #{adoption_stats[:unmatched]}"
    puts "  No adoption (using vulgate): #{adoption_stats[:no_adoption]}"
    puts
    puts "Lacuna stats:"
    puts "  Readings marked NA due to lacunae: #{lacuna_stats[:affected]}"
    puts

    # Write CSV with Ancestor column
    CSV.open(@output_path, "w") do |csv|
      # Header row - Ancestor first, then manuscripts
      csv << [ "locus", "Ancestor" ] + sigla

      # Data rows
      collation_matrix.each do |locus_key, readings|
        ancestor_val = ancestor_readings[locus_key]
        row = [ locus_key, ancestor_val.nil? ? "NA" : ancestor_val ]
        sigla.each do |siglum|
          value = readings[siglum]
          # Handle lacuna (:lacuna), missing (nil), or numeric code
          row << case value
                 when :lacuna then "NA"
                 when nil then "NA"
                 else value
                 end
        end
        csv << row
      end
    end

    puts "Exported to: #{@output_path}"
    puts

    # Write legend file
    legend_path = @output_path.sub(/\.csv$/, "_legend.txt")
    File.open(legend_path, "w") do |f|
      f.puts "Collation Legend for #{@work.name} (with Ancestor)"
      f.puts "=" * 60
      f.puts
      f.puts "Generated: #{Time.current}"
      f.puts "Manuscripts: Ancestor, #{sigla.join(', ')}"
      f.puts "Total variant loci: #{collation_matrix.count}"
      f.puts
      f.puts "Ancestor column: Based on adopted_variants (philological decisions)"
      f.puts
      f.puts "Reading codes by locus:"
      f.puts "-" * 60

      reading_legend.each do |locus_key, codes|
        f.puts
        f.puts "#{locus_key}:"
        codes.each do |code, text|
          is_ancestor = ancestor_readings[locus_key] == code
          marker = is_ancestor ? " <-- ANCESTOR" : ""
          display_text = text.length > 50 ? "#{text[0..47]}..." : text
          f.puts "  #{code} = #{display_text}#{marker}"
        end
      end
    end

    puts "Legend saved to: #{legend_path}"
    puts
    puts "Summary:"
    puts "  - Variant loci: #{collation_matrix.count}"
    puts "  - Manuscripts: #{sigla.count} + Ancestor"
    puts "  - Ready for rooted stemmatological analysis"
  end

  private

  def build_locus_key(reading)
    line = reading.line
    locus = if line.locus.present?
      line.locus.to_s.gsub(/\s+/, "_")
    elsif line.anchor_range.present?
      line.anchor_range.to_s.gsub(/\s+/, "_").gsub(/[–—]/, "-")
    else
      "unknown"
    end

    lemma = sanitize_lemma(reading.lemma_text)

    if reading.lemma_occurrence && reading.lemma_occurrence > 0
      "#{locus}_#{lemma}_#{reading.lemma_occurrence}"
    else
      "#{locus}_#{lemma}"
    end
  end

  def sanitize_lemma(text)
    return "unknown" if text.blank?

    text
      .split(/\s+/)
      .first(3)
      .join("_")
      .gsub(/[^a-zA-Z0-9āīūṛṝḷḹēōṃḥñṅṇṭḍśṣ_]/, "")
      .slice(0, 30)
      .presence || "variant"
  end

  def normalize_reading(text)
    return "" if text.blank?
    # Normalize whitespace and remove trailing punctuation for fuzzy matching
    text.strip.gsub(/\s+/, " ").gsub(/[।॥,\.]+$/, "")
  end

  # Extract verse locus from line for lacuna checking
  # Converts "VBT 1.4" to "1.4" format expected by Lacuna
  def extract_verse_locus(line)
    return nil unless line&.locus.present?

    # Extract numeric locus pattern (e.g., "1.4" from "VBT 1.4")
    match = line.locus.match(/(\d+\.\d+[a-z]*)/)
    match ? match[1] : nil
  end

  # Check if a locus/lemma is affected by any lacuna for the given manuscript
  def lacuna_affects?(manuscript, verse_locus, lemma_text)
    return false if verse_locus.blank?

    lacunae = @lacunae_by_manuscript[manuscript]
    return false if lacunae.blank?

    lacunae.any? do |lacuna|
      lacuna.missing?(verse_locus, lemma_text: lemma_text)
    end
  end
end

# Main execution
if __FILE__ == $0 || defined?(Rails::Command)
  work_id = ARGV[0]
  output_path = ARGV[1]

  unless work_id
    puts "Usage: rails runner lib/tasks/export_collation_with_ancestor.rb [work_id] [output_path]"
    puts
    puts "Available works:"
    Work.all.each do |work|
      lines_with_adoptions = work.lines.where.not(adopted_variants: {}).count
      puts "  #{work.id}: #{work.name} (#{lines_with_adoptions} lines with adoptions)"
    end
    exit 1
  end

  exporter = CollationExporterWithAncestor.new(work_id.to_i, output_path)
  exporter.export
end
