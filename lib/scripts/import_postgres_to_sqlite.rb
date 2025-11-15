#!/usr/bin/env ruby
# Import PostgreSQL production data to local SQLite database
# Usage: ruby lib/scripts/import_postgres_to_sqlite.rb
=begin
# currently not being used
require "sequel"
require "fileutils"

# Configuration
PG_HOST = ENV["PG_HOST"] || "localhost"
PG_DATABASE = ENV["PG_DATABASE"] || "mvot_production"
PG_USERNAME = ENV["PG_USERNAME"] || "mvot"
PG_PASSWORD = ENV["PG_PASSWORD"] || ENV["MVOT_DATABASE_PASSWORD"]

SQLITE_PATH = ENV["SQLITE_PATH"] || "storage/development.sqlite3"

puts "Connecting to PostgreSQL database..."
source_db = Sequel.connect(
  adapter: "postgres",
  host: PG_HOST,
  database: PG_DATABASE,
  user: PG_USERNAME,
  password: PG_PASSWORD
)

puts "Connecting to SQLite database..."
target_db = Sequel.connect("sqlite://#{SQLITE_PATH}")

# Get list of tables to copy (excluding Rails internal tables)
tables = source_db.tables - [ :ar_internal_metadata, :schema_migrations ]

puts "\nTables to import: #{tables.join(', ')}"
puts "\nStarting import...\n"

tables.each do |table|
  puts "\nImporting #{table}..."

  # Get row count
  count = source_db[table].count
  puts "  Rows: #{count}"

  if count > 0
    # Clear existing data in target
    target_db[table].delete

    # Copy data in batches
    batch_size = 1000
    imported = 0

    source_db[table].each_slice(batch_size) do |rows|
      target_db[table].multi_insert(rows)
      imported += rows.size
      print "\r  Progress: #{imported}/#{count}"
    end

    puts "\n  ✓ Completed"
  else
    puts "  (empty table, skipped)"
  end
end

# Update sequences/auto-increment values
puts "\nUpdating SQLite sequences..."
tables.each do |table|
  max_id = source_db[table].max(:id)
  if max_id
    # SQLite will automatically handle this, but we can verify
    target_max = target_db[table].max(:id)
    puts "  #{table}: max id = #{target_max}"
  end
rescue => e
  # Table might not have an id column
  next
end

puts "\n✓ Import completed successfully!"
puts "\nTo use this database, ensure your config/database.yml points to:"
puts "  #{SQLITE_PATH}"
=end
