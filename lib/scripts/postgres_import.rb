require "csv"
require "open3"
require "sqlite3"

# Moves the data from PostgreSQL to a new SQLite file (issue #43). See script/import_from_postgres.rb.
#
# It works in two steps, so that it needs no PostgreSQL gem: psql writes one CSV file per table, and these
# are put into the new file. The file gets its name only after every value was read back and compared.
class PostgresImport
  class Stop < StandardError; end

  # mvot has no accounts any more. The authors of old versions stay readable by their address.
  LEFT_OUT = {
    "users" => %w[password_digest role reset_password_token reset_password_sent_at email_verified email_verification_token
                  email_verification_sent_at edit_notification_preference last_edit_digest_sent_at]
  }.freeze
  LEFT_OUT_TABLES = /\A(solid_queue_\w+|schema_migrations|ar_internal_metadata)\z/

  ROOT = Pathname(__dir__).join("../..").expand_path
  CSV_OPTIONS = { headers: true, row_sep: "\n" }.freeze

  class << self
    def schema_version = ROOT.join("db/schema.rb").read[/version: ([\d_]+)/, 1].delete("_")

    # Only reads from PostgreSQL. All tables are read in one transaction, so they fit together.
    def export(database, directory)
      tables = psql(database, <<~SQL).split("\n")
        SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY 1
      SQL
      tables.reject! { |table| table.match?(LEFT_OUT_TABLES) }

      copy = ->(sql, name) { "\\copy (#{sql.squish}) TO '#{directory}/#{name}.csv' WITH (FORMAT csv, HEADER, FORCE_QUOTE *)" }
      counts = tables.map { |table| "SELECT '#{table}' AS table, (SELECT count(*) FROM \"#{table}\") AS rows, last_value - (NOT is_called)::int AS last_id FROM \"#{table}_id_seq\"" }
      psql(database, <<~SQL)
        BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY;
        \\o #{directory}/version
        SELECT max(version) FROM schema_migrations;
        \\o
        #{copy.("SELECT table_name AS table, column_name AS column FROM information_schema.columns WHERE table_schema = 'public' ORDER BY table_name, ordinal_position", "columns")}
        #{copy.(counts.join(" UNION ALL "), "tables")}
        #{tables.map { |table| copy.("SELECT * FROM \"#{table}\" ORDER BY id", "#{table}.table") }.join("\n")}
        COMMIT;
      SQL
    end

    private

    def psql(database, script)
      env = { "PGCLIENTENCODING" => "UTF8", "PGDATESTYLE" => "ISO", "PGOPTIONS" => "-c default_transaction_read_only=on" }
      output, error, status = Open3.capture3(env, "psql", "--no-psqlrc", "-qAt", "-v", "ON_ERROR_STOP=1", "-d", database, stdin_data: script)
      raise Stop, "psql: #{error}" unless status.success?
      output
    end
  end

  def initialize(export, target)
    @export = Pathname(export)
    @target = Pathname(target).expand_path
    @new = Pathname("#{@target}.importing")
  end

  # Returns the report.
  def run
    @target.dirname.mkpath
    stop "#{@target} already exists. The import only makes a new file." if with_side_files(@target).any?(&:exist?)
    stop "#{@new} already exists. Is another import running?" if with_side_files(@new).any?(&:exist?)

    begin
      create_database
      open_database do |database|
        check_schema(database)
        database.foreign_keys = false
        database.transaction { @tables.each_key { |table| copy(database, table) } }
      end
      open_database { |database| compare(database) } # as it was saved
      @new.rename(@target)
    ensure
      with_side_files(@new).each { |file| file.delete if file.exist? }
    end
    report
  end

  private

  def stop(message) = raise(Stop, message)
  def with_side_files(file) = [ "", "-wal", "-shm" ].map { |suffix| Pathname("#{file}#{suffix}") }
  def read(name) = CSV.read(@export.join("#{name}.csv"), **CSV_OPTIONS, encoding: "UTF-8")

  def create_database
    env = { "RAILS_ENV" => "development", "DATABASE_URL" => nil, "MVOT_DATABASE" => @new.to_s }
    output, status = Open3.capture2e(env, "bin/rails", "runner", 'load "db/schema.rb"', chdir: ROOT.to_s)
    stop "The new database could not be made. #{output}" unless status.success? && @new.exist?
  end

  def open_database
    database = SQLite3::Database.new(@new.to_s)
    yield database
  ensure
    database&.close
  end

  def check_schema(database)
    version = @export.join("version").read.strip
    stop "PostgreSQL is at migration #{version}, db/schema.rb at #{self.class.schema_version}." unless version == self.class.schema_version

    @tables = read("tables").to_h { |row| [ row["table"], { rows: row["rows"].to_i, last_id: row["last_id"].to_i } ] }
    names = database.execute("SELECT name FROM sqlite_master WHERE type = 'table'").flatten.grep_v(/\Asqlite_/).grep_v(LEFT_OUT_TABLES)
    @types = names.to_h { |table| [ table, database.table_info(table).to_h { |column| [ column["name"], column["type"].downcase ] } ] }
    old = read("columns").group_by { |row| row["table"] }.transform_values { |rows| rows.map { |row| row["column"] } }.reject { |table, _| table.match?(LEFT_OUT_TABLES) }

    expected = @types.to_h { |table, columns| [ table, columns.keys + LEFT_OUT.fetch(table, []) ] }
    (old.keys | expected.keys).each do |table|
      odd = (old.fetch(table, []) - expected.fetch(table, [])) + (expected.fetch(table, []) - old.fetch(table, []))
      stop "The table #{table} is different in PostgreSQL and in db/schema.rb: #{odd.join(", ")}" if odd.any?
    end
    stop "The export has other tables than PostgreSQL." unless @tables.keys.sort == old.keys.sort
  end

  def copy(database, table)
    types = @types[table]
    marks = ([ "?" ] * types.size).join(", ")
    insert = database.prepare("INSERT INTO \"#{table}\" (#{types.keys.map { |name| "\"#{name}\"" }.join(", ")}) VALUES (#{marks})")
    rows = read("#{table}.table")
    rows.each { |row| insert.execute(types.map { |name, type| to_sqlite(row[name], type) }) }
    insert.close

    database.execute("DELETE FROM sqlite_sequence WHERE name = ?", [ table ])
    database.execute("INSERT INTO sqlite_sequence (name, seq) VALUES (?, ?)", [ table, [ @tables[table][:last_id], *rows["id"].map(&:to_i) ].max ])
  rescue ArgumentError, KeyError => error
    stop "#{table}: #{error.message}"
  end

  def to_sqlite(text, type)
    return if text.nil?

    case type
    when "integer", "bigint" then Integer(text, 10)
    when "float" then Float(text)
    when "boolean" then { "t" => 1, "f" => 0 }.fetch(text)
    when /\Adatetime/ # as Rails writes it, with six digits after the point
      seconds, fraction = text.split(".")
      "#{seconds}.#{fraction.to_s.ljust(6, "0")}"
    else text
    end
  end

  # Does not use to_sqlite, so that a mistake there is found.
  def same?(text, value, type)
    return value.nil? if text.nil?

    case type
    when "integer", "bigint" then value.is_a?(Integer) && value.to_s == text
    when "float" then value.is_a?(Float) && value == text.to_f
    when "boolean" then value == (text == "t" ? 1 : 0)
    when /\Adatetime/ then value.is_a?(String) && value.sub(/\.?0*\z/, "") == text.sub(/\.?0*\z/, "") && value.size == 26
    else value == text
    end
  end

  def compare(database)
    differences = []
    @values = 0
    @tables.each do |table, expected|
      types = @types[table]
      old = read("#{table}.table")
      new = database.execute("SELECT #{types.keys.map { |name| "\"#{name}\"" }.join(", ")} FROM \"#{table}\" ORDER BY id")
      differences << "#{table}: #{expected[:rows]} rows in PostgreSQL, #{old.size} in the export, #{new.size} in SQLite" unless [ old.size, new.size ].uniq == [ expected[:rows] ]

      old.each.zip(new) do |old_row, new_row|
        types.each_with_index do |(name, type), index|
          @values += 1
          differences << "#{table} #{old_row["id"]} #{name}" unless new_row && same?(old_row[name], new_row[index], type)
        end
      end
    end
    differences << "#{database.foreign_key_check.size} rows refer to missing rows" if database.foreign_key_check.any?
    differences << "damaged file" unless database.integrity_check == [ [ "ok" ] ]
    stop "#{differences.size} differences: #{differences.first(20).join("; ")}" if differences.any?
  end

  def report
    lines = @tables.map { |table, expected| format("%-20s %6d rows, next id %d", table, expected[:rows], expected[:last_id] + 1) }
    lines += LEFT_OUT.map { |table, columns| "Left out of #{table}: #{columns.join(", ")}" }
    lines << "#{@tables.sum { |_, expected| expected[:rows] }} rows with #{@values} values: no difference"
    lines.join("\n")
  end
end
