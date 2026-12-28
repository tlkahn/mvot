# Merges the development and the production copy of the mvot data into one database (issue #31).
#
# 1. Restore the two dumps next to each other. They are only read.
#
#      for copy in development production; do
#        createdb mvot_copy_$copy
#        pg_restore --no-owner --no-acl -d mvot_copy_$copy storage/backups/mvot_$copy-from-pg16-2026-12-24.dump
#      done
#
# 2. Create the database that config/database.yml names, as a second restore of the development copy.
#
#      createdb mvot-pre-migration-to-sqlite
#      pg_restore --no-owner --no-acl -d mvot-pre-migration-to-sqlite storage/backups/mvot_development-from-pg16-2026-12-24.dump
#
# 3. Write the report, read it, and put decisions into script/merge_copies.yml.
#
#      bin/rails runner script/merge_copies.rb
#
# 4. Merge. Everything happens in one transaction, and a second run is refused.
#
#      APPLY=yes bin/rails runner script/merge_copies.rb
#
# DEVELOPMENT_COPY and PRODUCTION_COPY (connection strings) and REPORT (a path) override the defaults.
require "yaml"
require Rails.root.join("lib/scripts/copy_merge")

def read_copy(connection_string)
  connection = PG.connect(connection_string)
  connection.exec("BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
  CopyMerge::Copy.read(connection)
ensure
  connection&.close
end

plan = CopyMerge::Plan.new(
  development: read_copy(ENV.fetch("DEVELOPMENT_COPY", "dbname=mvot_copy_development")),
  production: read_copy(ENV.fetch("PRODUCTION_COPY", "dbname=mvot_copy_production")),
  decisions: YAML.load_file(Rails.root.join("script/merge_copies.yml"))
)

report = Pathname(ENV.fetch("REPORT", Rails.root.join("storage/backups/merge-report.md").to_s))
report.write(CopyMerge::Report.new(plan).to_markdown)
puts "#{plan.differences.size} rows differ, #{plan.undecided.size} of them undecided. Report: #{report}"

if ENV["APPLY"] == "yes"
  ActiveRecord::Base.transaction do
    CopyMerge::Apply.new(ActiveRecord::Base.connection.raw_connection, plan).call
  end
  puts "Merged into #{ActiveRecord::Base.connection.current_database}."
else
  puts "Nothing was changed. APPLY=yes merges."
end
