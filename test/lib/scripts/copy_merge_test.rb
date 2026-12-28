require "test_helper"
require Rails.root.join("lib/scripts/copy_merge")

class CopyMergeTest < ActiveSupport::TestCase
  JANUARY = "2026-01-01T00:00:00"
  FEBRUARY = "2026-02-01T00:00:00.5"

  test "a row that only one copy has is kept" do
    plan = plan(development: { "lemmas" => [ row(1), row(2) ] }, production: { "lemmas" => [ row(1), row(3) ] })

    assert_equal [ 1, 2, 3 ], plan.rows["lemmas"].keys
  end

  test "the row with the later updated_at wins" do
    plan = plan(
      development: { "lines" => [ row(1, translation_en: "old"), row(2, translation_en: "new", updated_at: FEBRUARY) ] },
      production: { "lines" => [ row(1, translation_en: "new", updated_at: FEBRUARY), row(2, translation_en: "old") ] }
    )

    assert_equal %w[new new], plan.rows["lines"].values.map { |line| line["translation_en"] }
    assert_equal [ [ 1, "production" ], [ 2, "development" ] ], plan.differences.map { |difference| [ difference.id, difference.side ] }
    assert_equal %w[updated_at translation_en], plan.differences.first.columns
  end

  test "a counter alone is no difference, and wrong counters are corrected" do
    line = row(1, work_id: 1, originals_count: 0, translations_count: 0)
    plan = plan(
      development: { "works" => [ row(1, lines_count: -1) ], "lines" => [ line ] },
      production: { "works" => [ row(1, lines_count: -1) ], "lines" => [ line.merge("originals_count" => 1) ],
                    "originals" => [ row(5, line_id: 1, items_count: 2) ], "items" => [ row(7, original_id: 5), row(8, original_id: 5) ] }
    )

    assert_empty plan.differences
    assert_equal 1, plan.rows["works"][1]["lines_count"]
    assert_equal 1, plan.rows["lines"][1]["originals_count"]
    assert_equal [ [ "works", 1, "lines_count", -1, 1 ], [ "lines", 1, "originals_count", 0, 1 ] ], plan.corrected_counters
  end

  test "a row stays undecided when the times do not tell which one is later" do
    plan = plan(
      development: { "users" => [ row(1, role: 3), row(2, role: 3) ] },
      production: { "users" => [ row(1, role: 0), row(2, created_at: FEBRUARY, updated_at: FEBRUARY, role: 0) ] }
    )

    assert_equal [ [ "users", 1 ], [ "users", 2 ] ], plan.undecided.map { |difference| [ difference.table, difference.id ] }
  end

  test "a decision takes the row of the named copy" do
    plan = plan(
      development: { "users" => [ row(1, role: 3) ], "lines" => [ row(1, iast: "a") ] },
      production: { "users" => [ row(1, role: 0) ], "lines" => [ row(1, iast: "b", updated_at: FEBRUARY) ] },
      decisions: { "users" => { 1 => "development" }, "lines" => { 1 => "development" } }
    )

    assert_empty plan.undecided
    assert_equal 3, plan.rows["users"][1]["role"]
    assert_equal "a", plan.rows["lines"][1]["iast"]
  end

  test "versions get new ids by time, and comments follow their version" do
    plan = plan(
      development: { "versions" => [ row(1, event: "a"), row(2, event: "c", created_at: "2026-01-03T00:00:00") ],
                     "version_comments" => [ row(1, version_id: 2) ] },
      production: { "versions" => [ row(1, event: "b", created_at: "2026-01-02T00:00:00") ],
                    "version_comments" => [ row(1, version_id: 1, created_at: FEBRUARY) ] }
    )

    assert_equal({ 1 => "a", 2 => "b", 3 => "c" }, plan.rows["versions"].transform_values { |version| version["event"] })
    assert_equal [ 1, 2, 3 ], plan.rows["versions"].values.map { |version| version["id"] }
    assert_equal({ 1 => 3, 2 => 2 }, plan.rows["version_comments"].transform_values { |comment| comment["version_id"] })
    assert_equal({ [ "development", 1 ] => 1, [ "production", 1 ] => 2, [ "development", 2 ] => 3 }, plan.new_ids["versions"])
  end

  test "values put together by hand go on top of the row that wins, and the history shows it" do
    plan = plan(
      development: { "lines" => [ row(7, translation_en: "ours", iast: "x") ], "versions" => [ row(1) ] },
      production: { "lines" => [ row(7, translation_en: "theirs", iast: "y", updated_at: FEBRUARY) ] },
      decisions: { "lines" => { 7 => { "translation_en" => "both" } } }, now: Time.utc(2026, 12, 28, 9)
    )

    assert_equal [ "both", "y", "2026-12-28T09:00:00" ], plan.rows["lines"][7].data.values_at("translation_en", "iast", "updated_at")
    version = plan.rows["versions"][2]
    assert_equal [ "Line", 7, "update", nil, false ], version.data.values_at("versionable_type", "versionable_id", "event", "user_id", "reviewed")
    assert_equal({ "translation_en" => { "before" => "theirs", "after" => "both" } }, version["changes_data"])
  end

  test "a decision that fits no difference is an error" do
    copies = { development: { "lines" => [ row(1), row(2, iast: "a") ], "lemmas" => [ row(1, iast: "a") ] },
               production: { "lines" => [ row(1), row(2, iast: "b") ], "lemmas" => [ row(1, iast: "b") ] } }

    { { "lines" => { 1 => "development" } } => "lines 1",
      { "lines" => { 2 => "develpment" } } => "develpment",
      { "lines" => { 2 => { "iats" => "c" } } } => "iats",
      { "lemmas" => { 1 => { "iast" => "c" } } } => "lemmas 1" }.each do |decisions, message|
      error = assert_raises(CopyMerge::Error, decisions.to_s) { plan(**copies, decisions: decisions) }
      assert_includes error.message, message
    end
  end

  test "copies that do not belong together are refused" do
    users = ->(email) { { "users" => [ row(1, email: email) ] } }

    error = assert_raises(CopyMerge::Error) { plan(development: users.("a@example.com"), production: users.("b@example.com")) }
    assert_includes error.message, "user 1"
    assert_not_includes error.message, "example.com"

    error = assert_raises(CopyMerge::Error) do
      CopyMerge::Plan.new(development: copy({}, migrations: %w[1 2]), production: copy({}, migrations: %w[1]))
    end
    assert_includes error.message, "migrations"
  end

  test "a copy is read from a database, and refused if it has a table the merge does not know" do
    copy = CopyMerge::Copy.read(connection)

    assert_equal Line.order(:id).pluck(:id, :raw_line), copy["lines"].map { |id, line| [ id, line["raw_line"] ] }
    assert_equal ActiveRecord::Base.connection_pool.migration_context.get_all_versions.map(&:to_s).sort, copy.migrations
    assert_equal 0, copy.queues.fetch("solid_queue_jobs")

    connection.exec("CREATE TABLE marginalia (id bigint)")
    error = assert_raises(CopyMerge::Error) { CopyMerge::Copy.read(connection) }
    assert_includes error.message, "marginalia"
  end

  test "the plan is written into a restore of the development copy" do
    connection.exec("INSERT INTO solid_queue_jobs (queue_name, class_name, created_at, updated_at) VALUES ('default', 'OldJob', now(), now())")
    development = restored_copy
    line, reading = lines(:one), readings(:one)
    original = JSON.generate(row(1_500_000_000, line_id: line.id, original: "जगत्", seq: 99, items_count: 0))
    production = changed(development,
      "lines" => { line.id => development["lines"][line.id].with("translation_en" => "later", "updated_at" => "2100-01-01T00:00:00") },
      "readings" => { reading.id => CopyMerge::Row.new(development["readings"][reading.id].json.sub('"pdf_link": {}', '"pdf_link": {"point": [1.50, 2]}'), {}).with("updated_at" => "2100-01-01T00:00:00") },
      "originals" => { 1_500_000_000 => CopyMerge::Row.new(original, {}) })
    plan = CopyMerge::Plan.new(development: development, production: production)

    CopyMerge::Apply.new(connection, plan).call

    assert_equal "later", line.reload.translation_en
    assert_equal line.originals.count, line.originals_count
    assert_equal "जगत्", Original.find(1_500_000_000).original
    assert_equal '{"point": [1.50, 2]}', connection.exec("SELECT pdf_link::text FROM readings WHERE id = #{reading.id}").getvalue(0, 0)
    assert_equal development["versions"].size + production["versions"].size, Version.count
    assert_equal (1..Version.count).to_a, Version.order(:created_at, :id).ids
    assert_equal 1_500_000_001, line.originals.create!(original: "x", seq: 100).id
    assert_equal 0, connection.exec("SELECT count(*) FROM solid_queue_jobs").getvalue(0, 0).to_i
  end

  test "nothing is written while a row is undecided, or into another database" do
    development = restored_copy
    id = lines(:one).id
    undecided = changed(development, "lines" => { id => development["lines"][id].with("iast" => "theirs") })
    error = assert_raises(CopyMerge::Error) { apply(development, undecided) }
    assert_includes error.message, "lines #{id}"

    Line.where(id: id).update_all(iast: "edited after the restore")
    error = assert_raises(CopyMerge::Error) { apply(development, development) }
    assert_includes error.message, "lines"
    assert_equal "edited after the restore", lines(:one).reload.iast
  end

  test "a merge that is rolled back leaves the next ids alone" do
    next_id = -> { connection.exec("SELECT last_value FROM versions_id_seq").getvalue(0, 0) }
    development = restored_copy
    before = next_id.call

    ActiveRecord::Base.transaction(requires_new: true) do
      apply(development, development)
      raise ActiveRecord::Rollback
    end

    assert_equal before, next_id.call
  end

  test "the report shows both texts side by side and lists everything else" do
    line = { locus: "VBT 1.1", originals_count: 0, translations_count: 0 }
    development = { "lines" => [ row(1, **line, translation_en: "a | b\nc  d") ], "users" => [ row(1, email: "a@example.com", password_digest: "secret") ],
                    "readings" => [ row(3, line_id: 1, reading_text: "devi") ], "lemmas" => [ row(4), row(5), row(6), row(8) ], "versions" => [ row(1) ] }
    production = { "lines" => [ row(1, **line, translation_en: "d", updated_at: FEBRUARY) ], "users" => [ row(1, email: "a@example.com", password_digest: "other") ],
                   "readings" => [ row(3, line_id: 1, reading_text: "devī", updated_at: FEBRUARY) ], "works" => [ row(9, lines_count: 7) ] }
    report = CopyMerge::Report.new(CopyMerge::Plan.new(
      development: copy(development, queues: { "solid_queue_jobs" => 116 }), production: copy(production),
      decisions: { "lines" => { 1 => { "translation_en" => "a and d" } } })).to_markdown

    assert_includes report, "### lines 1 (VBT 1.1): production, with values put together by hand"
    assert_includes report, "| translation_en | a \\| b<br>c  d | d | a and d |"
    assert_includes report, "### readings 3 (VBT 1.1): production\n"
    assert_includes report, "### users 1: not decided"
    assert_includes report, "| password_digest | (not shown) | (not shown) |  |"
    assert_no_match(/secret|example\.com/, report)
    assert_includes report, "- lemmas, only in development: 4 (4-6, 8)"
    assert_includes report, "- works, only in production: 1 (9)"
    assert_includes report, "| versions | development | 1 | 1 |"
    assert_includes report, "- works 9, lines_count: 7 becomes 0"
    assert_includes report, "- development: 116 in solid_queue_jobs"
  end

  test "a result that is not what was planned is an error" do
    development = restored_copy
    original = CopyMerge::Row.from(row(1_500_000_000, line_id: lines(:one).id, original: "जगत्", seq: 99, items_count: 0))
    connection.exec("CREATE RULE lost AS ON INSERT TO originals DO INSTEAD NOTHING")

    error = assert_raises(CopyMerge::Error) { apply(development, changed(development, "originals" => { 1_500_000_000 => original })) }
    assert_includes error.message, "originals"
  end

  test "a merge time with trailing zeros is written the way Postgres writes it" do
    development = restored_copy
    line = development["lines"][lines(:one).id]
    production = changed(development, "lines" => { line["id"] => line.with("translation_en" => "theirs", "updated_at" => "2100-01-01T00:00:00") })

    [ 0, 123_450 ].each do |microseconds|
      plan = CopyMerge::Plan.new(development: development, production: production, now: Time.utc(2026, 12, 28, 9, 0, 0, microseconds),
                                 decisions: { "lines" => { line["id"] => { "translation_en" => "both" } } })
      ActiveRecord::Base.transaction(requires_new: true) do
        assert_nothing_raised { CopyMerge::Apply.new(connection, plan).call }
        raise ActiveRecord::Rollback
      end
    end
  end

  test "a text by hand is refused for a field that both copies agree on" do
    copies = { development: { "lines" => [ row(1, iast: "same") ] }, production: { "lines" => [ row(1, iast: "same", updated_at: FEBRUARY) ] } }

    error = assert_raises(CopyMerge::Error) { plan(**copies, decisions: { "lines" => { 1 => { "iast" => "older" } } }) }
    assert_includes error.message, "iast"
  end

  test "a job that only the target has shows that it is no fresh restore" do
    development = restored_copy
    connection.exec("INSERT INTO solid_queue_jobs (queue_name, class_name, created_at, updated_at) VALUES ('default', 'NewJob', now(), now())")

    error = assert_raises(CopyMerge::Error) { apply(development, development) }
    assert_includes error.message, "solid_queue_jobs"
  end

  test "a copy is never its own target" do
    here = CopyMerge::Copy.read(connection)
    connection.exec("SET LOCAL TIME ZONE 'Asia/Kolkata'") # Rails and a plain connection differ in this

    [ [ here, restored_copy ], [ restored_copy, here ] ].each do |development, production|
      error = assert_raises(CopyMerge::Error) { apply(development, production) }
      assert_includes error.message, "one of the two copies"
    end
  end

  test "the id of a deleted row is not given out again" do
    development = restored_copy
    destroyed = Version.new(id: 1, versionable_type: "Line", versionable_id: 1_700_000_000, event: "destroy").attributes.merge("created_at" => JANUARY)
    production = changed(development, "versions" => { 1 => CopyMerge::Row.from(destroyed) })
    connection.exec("ALTER SEQUENCE lemmas_id_seq RESTART WITH 1700000000")

    apply(development, production)

    assert_operator Line.connection.select_value("SELECT nextval('lines_id_seq')"), :>, 1_700_000_000
    assert_equal 1_700_000_000, Lemma.connection.select_value("SELECT nextval('lemmas_id_seq')")
  end

  test "nobody else can write while the merge runs" do
    development = restored_copy
    apply(development, development)

    locked = connection.exec("SELECT relation::regclass::text FROM pg_locks WHERE pid = pg_backend_pid() AND mode = 'ExclusiveLock' AND relation IS NOT NULL").column_values(0)
    assert_empty CopyMerge::TABLES + development.queues.keys - locked
  end

  test "the merge does not start while somebody else is writing" do
    development = restored_copy
    other = PG.connect(connection.conninfo_hash.compact.slice(:host, :port, :dbname, :user, :password))
    other.exec("BEGIN; LOCK TABLE version_comments IN ROW EXCLUSIVE MODE")
    connection.exec("SET LOCAL lock_timeout = '2s'")

    error = assert_raises(CopyMerge::Error) { apply(development, development) }
    assert_includes error.message, "in use"
  ensure
    other&.close
  end

  private

  def connection = ActiveRecord::Base.connection.raw_connection

  def row(id, **values)
    { "id" => id, "created_at" => JANUARY, "updated_at" => JANUARY }.merge(values.stringify_keys)
  end

  def copy(tables, **options)
    CopyMerge::Copy.new(tables.transform_values { |rows| rows.to_h { |data| [ data["id"], CopyMerge::Row.from(data) ] } }, **options)
  end

  # The test database as the restore of a copy that lives somewhere else.
  def restored_copy
    here = CopyMerge::Copy.read(connection)
    CopyMerge::Copy.new(here.tables, migrations: here.migrations, queues: here.queues)
  end

  def changed(copy, rows)
    CopyMerge::Copy.new(copy.tables.merge(rows) { |_, before, after| before.merge(after) }, migrations: copy.migrations, queues: copy.queues)
  end

  def apply(development, production)
    CopyMerge::Apply.new(connection, CopyMerge::Plan.new(development: development, production: production)).call
  end

  def plan(development:, production:, **options)
    CopyMerge::Plan.new(development: copy(development), production: copy(production), **options)
  end
end
