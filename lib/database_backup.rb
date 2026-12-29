# Copies the data into the folder "backups" next to it. This also works while mvot runs. A copy made in the
# Finder can miss what was written last, because SQLite keeps that in a second file for a while.
module DatabaseBackup
  # Returns the path of the backup. If it cannot be made, this raises an error.
  def self.create(connection = ActiveRecord::Base.connection)
    data = Pathname(File.expand_path(connection.pool.db_config.database, Rails.root))
    backup = data.dirname.join("backups", "#{data.basename(".*")}-#{Time.now.strftime("%Y%m%d-%H%M%S-%L")}.sqlite3")
    unfinished = Pathname("#{backup}.unfinished")

    backup.dirname.mkpath
    connection.execute("VACUUM INTO #{connection.quote(unfinished.to_s)}")
    check(unfinished)
    unfinished.rename(backup)
    backup
  ensure
    unfinished&.delete if unfinished&.exist?
  end

  def self.check(file)
    database = SQLite3::Database.new(file.to_s, readonly: true)
    result = database.get_first_value("PRAGMA integrity_check")
    raise "The backup is damaged: #{result}" unless result == "ok"
  ensure
    database&.close
  end
  private_class_method :check

  # Every way to migrate goes through this class: the db:* commands, bin/setup and the button on the error page.
  module BeforeMigration
    def migrate
      back_up if runnable.any?
      super
    end

    def run
      back_up
      super
    end

    private

    def back_up
      puts "Backup: #{DatabaseBackup.create(connection)}" unless current_version.zero? # A new database has no data.
    end
  end
end
