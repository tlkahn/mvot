namespace :db do
  desc "Copy the data into the folder \"backups\" next to it. mvot may be running"
  task backup: :data_exists do
    puts "Backup: #{DatabaseBackup.create}"
  end

  # Rails would make an empty database for these commands. That looks like lost data.
  task data_exists: :load_config do
    file = File.expand_path(ActiveRecord::Base.connection_db_config.database, Rails.root)
    abort "There is no data in #{file} (for a new database with an example, run bin/rails db:setup)" unless File.exist?(file) && ActiveRecord::Base.connection.table_exists?("works")
  end

  task abort_if_pending_migrations: :data_exists
  task migrate: :data_exists
  task prepare: :data_exists
end

# This one deletes only the test database, so it needs no protection.
Rake::Task["db:test:purge"].prerequisites.delete("check_protected_environments")

# This one replaces the rows of all tables that have fixtures, and Rails does not protect it.
Rake::Task["db:fixtures:load"].enhance([ "db:check_protected_environments" ])
