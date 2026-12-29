require "test_helper"
require "open3"

# The data is one file. These tests run the real commands on a copy of the test database.
class DataFileTest < ActiveSupport::TestCase
  setup do
    @dir = Pathname(Dir.mktmpdir("mvot data"))
    @file = @dir.join("mvot.sqlite3")
    @migrations = @dir.join("migrate").tap(&:mkpath)
  end

  teardown { @dir.rmtree }

  test "a missing file is an error and is not created" do
    [ "Work.count", "ActiveRecord::Base.connection.execute('CREATE TABLE a (b)')" ].each do |code|
      output, status = rails("runner", code)

      assert_not status.success?
      assert_match(/unable to open database file/, output)
      assert_not @file.exist?
    end
  end

  test "the check at the start of the desktop app names a file that is missing or has no tables" do
    2.times do
      output, status = rails("db:abort_if_pending_migrations")

      assert_not status.success?
      assert_match "no data in #{@file}", output
      query(@file, "PRAGMA user_version = 1") # Creates the file for the second round.
    end

    copy_data
    output, status = rails("db:abort_if_pending_migrations")
    assert status.success?, output
  end

  # An empty database looks like lost data, and the import does not replace it.
  test "only db:setup makes a new database" do
    %w[db:migrate db:prepare].each do |command|
      output, status = rails(command, "RAILS_ENV" => "development")

      assert_not status.success?, command
      assert_match(/no data in #{@file}.*db:setup/m, output)
      assert_not @file.exist?
    end

    output, status = rails("db:setup", "RAILS_ENV" => "development")
    assert status.success?, output
    assert_equal 1, query(@file, "SELECT count(*) FROM works")
  end

  # Jobs and web requests write from several threads of one process.
  test "many threads can write at the same time" do
    copy_data
    output, status = rails("runner", <<~RUBY)
      line = Line.first
      errors = 8.times.map { |i|
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            10.times { |k| Line.transaction { line.dup.tap { |copy| copy.skip_iast_sync = true }.save!; sleep 0.005 } }
            nil
          end
        rescue => error
          error.message
        end
      }.map(&:value).compact
      puts JSON.generate([ errors, Line.where(raw_line: line.raw_line).count, ActiveRecord::Base.connection.select_value("PRAGMA journal_mode") ])
    RUBY

    assert status.success?, output
    assert_equal [ [], 81, "wal" ], JSON.parse(output.lines.last)
  end

  test "db:migrate makes a backup first, and only if there is something to migrate" do
    copy_data
    assert_migrates "db:migrate"
    assert_empty backups

    add_migration
    output = assert_migrates("db:migrate")
    assert_equal 1, backups.size
    assert_match backups.first.to_s, output
    assert_includes columns(@file), "added"
    assert_not_includes columns(backups.first), "added"
    assert_equal Line.count, query(backups.first, "SELECT count(*) FROM lines")
  end

  # They do not go through the db:migrate task.
  test "the other ways to migrate make a backup too" do
    copy_data
    add_migration

    assert_migrates "db:prepare"
    assert_includes columns(@file), "added"
    assert_migrates "db:rollback"
    assert_not_includes columns(@file), "added"
    assert_equal 2, backups.size
    assert_includes columns(backups.last), "added"
  end

  test "nothing is migrated if the backup fails" do
    copy_data
    add_migration
    @dir.join("backups").write("not a folder")

    output, status = rails("db:migrate")

    assert_not status.success?, output
    assert_not_includes columns(@file), "added"
  end

  test "db:backup includes what a running mvot has just written" do
    copy_data
    running = SQLite3::Database.new(@file.to_s)
    running.execute("PRAGMA journal_mode = wal")
    running.execute("INSERT INTO lemmas (lemma, definition_html, created_at, updated_at) VALUES ('new', 'x', '2026-01-01', '2026-01-01')")

    output, status = rails("db:backup")

    assert status.success?, output
    assert_equal 1, query(backups.sole, "SELECT count(*) FROM lemmas WHERE lemma = 'new'")
    assert_empty @dir.join("backups").children - backups
  ensure
    running&.close
  end

  test "commands that delete the data refuse to run" do
    copy_data
    %w[development production].each do |environment|
      query(@file, "UPDATE ar_internal_metadata SET value = '#{environment}' WHERE key = 'environment'")
      %w[db:drop db:schema:load db:truncate_all db:fixtures:load].each do |command|
        output, status = rails(command, "RAILS_ENV" => environment)

        assert_not status.success?, "#{command} in #{environment}"
        assert_match "ProtectedEnvironmentError", output
        assert_equal Line.count, query(@file, "SELECT count(*) FROM lines")
      end
    end
  end

  test "the test database can still be made again" do
    output, status = rails("db:test:purge", "--dry-run", "RAILS_ENV" => "development")

    assert status.success?, output
    assert_no_match(/check_protected_environments/, output)
  end

  private

  def rails(*command, **env)
    url = "sqlite3:#{@file.to_s.gsub(" ", "%20")}?migrations_paths=#{@migrations.to_s.gsub(" ", "%20")}"
    env = { "RAILS_ENV" => "production", "SECRET_KEY_BASE_DUMMY" => "1", "SKIP_TEST_DATABASE" => "1", "DATABASE_URL" => url }.merge(env.transform_keys(&:to_s))
    Open3.capture2e(env, "bin/rails", *command, chdir: Rails.root.to_s)
  end

  def assert_migrates(command)
    output, status = rails(command)
    assert status.success?, output
    output
  end

  # Without the changes that this test has not committed.
  def copy_data
    @file.delete if @file.exist?
    query(File.expand_path(ActiveRecord::Base.connection_db_config.database, Rails.root), "VACUUM INTO '#{@file}'")
  end

  def add_migration
    @migrations.join("#{Time.now.utc.strftime("%Y%m%d%H%M%S")}_add_added.rb").write(<<~RUBY)
      class AddAdded < ActiveRecord::Migration[8.0]
        def change = add_column(:lines, :added, :string)
      end
    RUBY
  end

  def backups = @dir.join("backups").glob("*.sqlite3").sort
  def columns(file) = query(file, "SELECT group_concat(name) FROM pragma_table_info('lines')").split(",")

  # Returns the first value.
  def query(file, sql)
    database = SQLite3::Database.new(file.to_s)
    database.get_first_value(sql)
  ensure
    database&.close
  end
end
