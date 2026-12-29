namespace :db do
  desc "Copy the data into the folder \"backups\" next to it. mvot may be running"
  task backup: :data_exists do
    puts "Backup: #{DatabaseBackup.create}"
  end

  # There are no migrations that would be pending in an empty database.
  task data_exists: :load_config do
    file = File.expand_path(ActiveRecord::Base.connection_db_config.database, Rails.root)
    abort "There is no data in #{file}" unless File.exist?(file) && ActiveRecord::Base.connection.table_exists?("works")
  end

  task abort_if_pending_migrations: :data_exists
end

# This one deletes only the test database, so it needs no protection.
Rake::Task["db:test:purge"].prerequisites.delete("check_protected_environments")
