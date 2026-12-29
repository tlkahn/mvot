require "test_helper"
require Rails.root.join("lib/scripts/postgres_import")

# The export is written by hand here, in the format that psql writes, so these tests need no PostgreSQL.
class PostgresImportTest < ActiveSupport::TestCase
  TIME = "2026-01-02 03:04:05.12"
  WORK = { id: 1, name: "Tantrasāra", slug: "", created_at: TIME, updated_at: "2026-01-02 03:04:05", lines_count: 1, meta: "{}", visibility: 0, user_id: 7 }
  LINE = { id: 5, raw_line: "क\nख, \"ग\"", meta: '{"a": [1.50, null, "ś & <b>"]}', created_at: TIME, updated_at: TIME, work_id: 1,
           originals_count: 0, critical_apparatus_data: "{}", translations_count: 0, adopted_variants: "{}", position: "4.000000000000001" }
  USER = { id: 7, email: "a@example.com", created_at: TIME, updated_at: TIME, password_digest: "secret", role: 3 }

  setup do
    @dir = Pathname(Dir.mktmpdir("mvot import"))
    @export = @dir.join("export").tap(&:mkpath)
    @target = @dir.join("data/mvot.sqlite3")
    write_export(works: [ WORK ], lines: [ LINE ], users: [ USER ])
  end

  teardown { @dir.rmtree }

  test "every value arrives as it was" do
    report = import

    assert_equal [ [ "Tantrasāra", "", nil, "2026-01-02 03:04:05.120000", "2026-01-02 03:04:05.000000" ] ], query("SELECT name, slug, category, created_at, updated_at FROM works")
    assert_equal [ [ LINE[:raw_line], LINE[:meta], 4.000000000000001, nil ] ], query("SELECT raw_line, meta, position, iast FROM lines")
    assert_match(/lines +1 rows/, report)
    assert_match(/items +0 rows/, report)
    assert_match(/no difference/, report)
  end

  test "passwords and tokens stay behind" do
    report = import

    assert_equal [ [ 7, "a@example.com" ] ], query("SELECT id, email FROM users")
    assert_match(/users.*password_digest/, report)
    assert_not_includes @target.binread, "secret"
  end

  test "the id of a deleted row is not given out again" do
    write_export(works: [ WORK ], lines: [ LINE ], users: [ USER ], last_ids: { lines: 90, items: 12 })
    import

    assert_equal [ [ "items", 12 ], [ "lines", 90 ], [ "works", 1 ] ], query("SELECT name, seq FROM sqlite_sequence WHERE name IN ('items', 'lines', 'works') ORDER BY 1")
  end

  test "the file is ready to use" do
    import

    assert_equal [ @target ], @target.dirname.children
    assert_equal [ [ "ok" ] ], query("PRAGMA integrity_check")
    assert_equal [ [ PostgresImport.schema_version ] ], query("SELECT version FROM schema_migrations")
    assert_equal [ [ "development" ] ], query("SELECT value FROM ar_internal_metadata WHERE key = 'environment'")
  end

  test "an existing file is never replaced" do
    @target.dirname.mkpath
    @target.write("old")

    assert_match "already exists", stop_message
    assert_equal "old", @target.read
  end

  test "it stops at anything it does not expect, and leaves no file behind" do
    {
      "a reference to nowhere" => [ { lines: [ LINE.merge(work_id: 99) ] }, /refer to missing rows/ ],
      "a value SQLite would change" => [ { works: [ WORK.merge(meta: "1.50") ] }, /works 1 meta/ ],
      "an unknown value" => [ { users: [ USER ], works: [ WORK.merge(visibility: "many") ] }, /many/ ],
      "a missing row" => [ { last_ids: {}, counts: { works: 2 } }, /works.*2.*1/ ],
      "another schema" => [ { version: "20261224120000" }, /20261224120000/ ],
      "an unknown table" => [ { extra: { "notes" => %w[id] } }, /notes/ ],
      "an unknown column" => [ { extra: { "works" => %w[color] } }, /color/ ]
    }.each do |name, (changes, message)|
      write_export(**{ works: [ WORK ], lines: [ LINE ], users: [ USER ] }.merge(changes))

      assert_match message, stop_message, name
      assert_empty @target.dirname.children, name
    end
  end

  test "a difference between the export and the file is found" do
    importer = PostgresImport.new(@export, @target)
    importer.define_singleton_method(:copy) do |database, table|
      super(database, table)
      database.execute("UPDATE lines SET raw_line = raw_line || ' '") if table == "lines"
    end

    assert_match(/lines 5 raw_line/, assert_raises(PostgresImport::Stop) { importer.run }.message)
    assert_not @target.exist?
  end

  private

  def import = PostgresImport.new(@export, @target).run
  def stop_message = assert_raises(PostgresImport::Stop) { import }.message

  def query(sql)
    database = SQLite3::Database.new(@target.to_s)
    database.execute(sql)
  ensure
    database&.close
  end

  # Without "extra", the export has the tables and columns of the schema and the ones that are left out.
  def write_export(version: PostgresImport.schema_version, last_ids: {}, counts: {}, extra: {}, **rows)
    connection = ActiveRecord::Base.connection
    columns = (connection.tables - %w[schema_migrations ar_internal_metadata]).index_with { |table| connection.columns(table).map(&:name) }
    columns["users"] += PostgresImport::LEFT_OUT["users"]
    extra.each { |table, names| columns[table] = columns.fetch(table, []) + names }

    @export.join("version").write("#{version}\n")
    write("columns", %w[table column], columns.flat_map { |table, names| names.map { |name| [ table, name ] } })
    write("tables", %w[table rows last_id], columns.keys.map { |table|
      ids = rows.fetch(table.to_sym, []).pluck(:id)
      [ table, counts.fetch(table.to_sym, ids.size), last_ids.fetch(table.to_sym, ids.max || 0) ]
    })
    columns.each { |table, names| write("#{table}.table", names, rows.fetch(table.to_sym, []).map { |row| names.map { |name| row[name.to_sym] } }) }
  end

  # An empty text has quotes, a missing value has none.
  def write(name, header, rows)
    @export.join("#{name}.csv").write(([ header ] + rows).map { |row| row.map { |value| value && %("#{value.to_s.gsub('"', '""')}") }.join(",") + "\n" }.join)
  end
end
