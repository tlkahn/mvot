ActiveSupport.on_load(:active_record) { ActiveRecord::Migrator.prepend(DatabaseBackup::BeforeMigration) }
