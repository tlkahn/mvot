namespace :import do
  desc "Import data from philologos SQLite database to mvot PostgreSQL database"
  task philologos: :environment do
    require "sqlite3"

    # Path to philologos SQLite database
    philologos_db_path = ENV["PHILOLOGOS_DB_PATH"] || "/Users/toeinriver/Projects/philologos/storage/development.sqlite3"

    unless File.exist?(philologos_db_path)
      puts "Error: philologos database not found at #{philologos_db_path}"
      exit 1
    end

    puts "Starting import from philologos database..."

    # Connect to SQLite database in readonly mode with immutable flag
    db = SQLite3::Database.new("file:#{philologos_db_path}?immutable=1", readonly: true)
    db.results_as_hash = true

    # Find the Mālinīvijayottaratantra work in mvot
    mvot_work = Work.find_by(name: "Mālinīvijayottaratantra")
    unless mvot_work
      puts "Error: Could not find Mālinīvijayottaratantra work in mvot database"
      exit 1
    end

    puts "Found work: #{mvot_work.name} (ID: #{mvot_work.id})"

    # Find the Mālinīvijayottaratantra book in philologos
    books = db.execute("SELECT * FROM books WHERE title LIKE '%Mālinī%'")
    if books.empty?
      puts "Error: Could not find Mālinīvijayottaratantra book in philologos database"
      exit 1
    end

    book = books.first
    puts "Found book in philologos: #{book['title']} (ID: #{book['id']})"

    # Get all sloka_lines for this book
    sloka_lines = db.execute(
      "SELECT sl.*, s.section_type, s.number as section_number
       FROM sloka_lines sl
       JOIN sections s ON sl.section_id = s.id
       WHERE sl.book_id = ?
       ORDER BY s.number, sl.patala, sl.sloka",
      book["id"]
    )

    puts "Found #{sloka_lines.length} sloka lines to import"

    imported_count = 0
    skipped_count = 0

    ActiveRecord::Base.transaction do
      sloka_lines.each_with_index do |sloka_line, index|
        # Skip empty verses
        if sloka_line["verse"].nil? || sloka_line["verse"].strip.empty?
          skipped_count += 1
          next
        end

        # Create locus from section and sloka information
        locus_parts = []
        locus_parts << "#{sloka_line['section_number']}" if sloka_line["section_number"]
        locus_parts << "#{sloka_line['sloka']}" if sloka_line["sloka"]
        locus = "MVT " + locus_parts.join(".")

        # Prepare metadata
        meta = {
          entry_type: sloka_line["entry_type"],
          inline: sloka_line["inline"],
          index_label: sloka_line["index_label"],
          section_type: sloka_line["section_type"],
          section_number: sloka_line["section_number"],
          patala: sloka_line["patala"],
          sloka: sloka_line["sloka"],
          imported_from: "philologos",
          imported_at: Time.current
        }.compact

        # Create the line in mvot
        line = mvot_work.lines.create!(
          locus: locus.empty? ? nil : locus,
          raw_line: sloka_line["verse"],
          meta: meta
        )

        imported_count += 1

        if (index + 1) % 50 == 0
          puts "Imported #{index + 1} lines..."
        end
      end
    end

    # Update the work's lines count
    mvot_work.update!(lines_count: mvot_work.lines.count)

    puts "\nImport completed successfully!"
    puts "Imported: #{imported_count} lines"
    puts "Skipped: #{skipped_count} empty lines"
    puts "Total lines in work: #{mvot_work.lines.count}"

    db.close
  end
end
