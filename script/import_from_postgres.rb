# Moves the data of mvot from PostgreSQL to SQLite (issue #43), once. PostgreSQL is only read.
#
#   bin/rails runner script/import_from_postgres.rb [name of the PostgreSQL database]
#
# Close mvot before. The new file is the one in config/database.yml, or MVOT_DATABASE. It must not exist yet.
require Rails.root.join("lib/scripts/postgres_import")

target = File.expand_path(ActiveRecord::Base.connection_db_config.database, Rails.root)
begin
  Dir.mktmpdir do |directory|
    PostgresImport.export(ARGV.first || "mvot-pre-migration-to-sqlite", directory)
    puts PostgresImport.new(directory, target).run, "The data is in #{target}"
  end
rescue PostgresImport::Stop => error
  abort "Nothing was imported. #{error.message}"
end
