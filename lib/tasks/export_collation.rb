# Rails runner script to export readings data to collation CSV for stemmatological analysis
#
# Usage:
#   rails runner lib/tasks/export_collation.rb [work_id] [output_path]
#
# Examples:
#   rails runner lib/tasks/export_collation.rb 1
#   rails runner lib/tasks/export_collation.rb 1 stemmatology/vbh_collation.csv
#
# Output format:
#   - Rows: variant loci (line.locus + lemma_text)
#   - Columns: manuscript sigla
#   - Cells: integer codes for distinct readings (1, 2, 3...)
#   - NA: manuscript has no reading at this locus

require "csv"

class CollationExporter
  def initialize(work_id, output_path = nil)
    @work = Work.find(work_id)
    @output_path = output_path || "vbh_collation.csv"
  end

  def export
    puts "Exporting collation data for: #{@work.name}"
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
    puts

    # Group readings by locus (line.locus + lemma_text + lemma_occurrence)
    # Also track lemma_text for each locus (the vulgate/base reading)
    loci = {}
    loci_lemma = {}  # locus_key => lemma_text (base reading for silent manuscripts)

    readings.each do |reading|
      locus_key = build_locus_key(reading)
      loci[locus_key] ||= {}
      loci_lemma[locus_key] ||= reading.lemma_text  # Store the base reading

      siglum = reading.manuscript.siglum
      next unless siglum.present?

      loci[locus_key][siglum] = reading.reading_text
    end

    # For each locus, fill in silent manuscripts with the lemma_text (base reading)
    # Silent manuscripts are those that agree with the vulgate
    loci.each do |locus_key, manuscript_readings|
      lemma_text = loci_lemma[locus_key]
      next unless lemma_text.present?

      sigla.each do |siglum|
        # If manuscript has no explicit reading, it agrees with the vulgate (lemma_text)
        manuscript_readings[siglum] ||= lemma_text
      end
    end

    puts "Found #{loci.count} variant loci"
    puts

    # Build collation matrix
    # For each locus, assign numeric codes to distinct readings
    collation_matrix = {}
    reading_legend = {}

    loci.each do |locus_key, manuscript_readings|
      # Get unique readings at this locus
      unique_readings = manuscript_readings.values.uniq.compact

      # Skip loci with only one reading (no variation)
      next if unique_readings.length < 2

      # Assign numeric codes (1, 2, 3...)
      reading_codes = {}
      unique_readings.each_with_index do |reading_text, idx|
        reading_codes[reading_text] = idx + 1
      end

      # Store the legend for this locus
      reading_legend[locus_key] = reading_codes.invert

      # Build row for this locus
      collation_matrix[locus_key] = {}
      sigla.each do |siglum|
        reading_text = manuscript_readings[siglum]
        if reading_text.present?
          collation_matrix[locus_key][siglum] = reading_codes[reading_text]
        else
          collation_matrix[locus_key][siglum] = nil  # NA for missing
        end
      end
    end

    if collation_matrix.empty?
      puts "No variant loci found (all readings are identical)."
      return
    end

    puts "Found #{collation_matrix.count} loci with variation"
    puts

    # Write CSV
    CSV.open(@output_path, "w") do |csv|
      # Header row
      csv << [ "locus" ] + sigla

      # Data rows
      collation_matrix.each do |locus_key, readings|
        row = [ locus_key ]
        sigla.each do |siglum|
          value = readings[siglum]
          row << (value.nil? ? "NA" : value)
        end
        csv << row
      end
    end

    puts "Exported to: #{@output_path}"
    puts

    # Also write a legend file explaining the codes
    legend_path = @output_path.sub(/\.csv$/, "_legend.txt")
    File.open(legend_path, "w") do |f|
      f.puts "Collation Legend for #{@work.name}"
      f.puts "=" * 60
      f.puts
      f.puts "Generated: #{Time.current}"
      f.puts "Manuscripts: #{sigla.join(', ')}"
      f.puts "Total variant loci: #{collation_matrix.count}"
      f.puts
      f.puts "Reading codes by locus:"
      f.puts "-" * 60

      reading_legend.each do |locus_key, codes|
        f.puts
        f.puts "#{locus_key}:"
        codes.each do |code, text|
          # Truncate long readings for display
          display_text = text.length > 60 ? "#{text[0..57]}..." : text
          f.puts "  #{code} = #{display_text}"
        end
      end
    end

    puts "Legend saved to: #{legend_path}"
    puts
    puts "Summary:"
    puts "  - Loci with variation: #{collation_matrix.count}"
    puts "  - Manuscripts: #{sigla.count}"
    puts "  - Ready for stemmatological analysis with R stemmatology package"
  end

  private

  def build_locus_key(reading)
    # Build a unique key for this variant location
    # Format: "locus_lemma" or "locus_lemma_N" if multiple occurrences
    # Use anchor_range as fallback if locus is empty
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

    # Take first few words, remove special chars, limit length
    text
      .split(/\s+/)
      .first(3)
      .join("_")
      .gsub(/[^a-zA-Z0-9āīūṛṝḷḹēōṃḥñṅṇṭḍśṣ_]/, "")
      .slice(0, 30)
      .presence || "variant"
  end
end

# Main execution
if __FILE__ == $0 || defined?(Rails::Command)
  work_id = ARGV[0]
  output_path = ARGV[1]

  unless work_id
    puts "Usage: rails runner lib/tasks/export_collation.rb [work_id] [output_path]"
    puts
    puts "Available works:"
    Work.all.each do |work|
      manuscript_count = work.manuscripts.count
      reading_count = Reading.joins(:line).where(lines: { work_id: work.id }).count
      puts "  #{work.id}: #{work.name} (#{manuscript_count} MSS, #{reading_count} readings)"
    end
    exit 1
  end

  exporter = CollationExporter.new(work_id.to_i, output_path)
  exporter.export
end
