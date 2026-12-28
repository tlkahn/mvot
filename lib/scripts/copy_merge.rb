require "json"

# Merges the development and the production copy of the mvot data into one (issue #31).
# script/merge_copies.rb runs it and explains the steps.
module CopyMerge
  class Error < StandardError; end

  # Parents come before children, so that new rows can be inserted in this order.
  CONTENT_TABLES = %w[
    users works manuscripts lines originals items readings lacunae lemmas
    sanskrit_fragments translation_works translations
  ].freeze
  # Both copies counted these from 1, so the same id stands for different entries.
  RENUMBERED_TABLES = %w[versions version_comments].freeze
  TABLES = (CONTENT_TABLES + RENUMBERED_TABLES).freeze
  RAILS_TABLES = %w[ar_internal_metadata schema_migrations].freeze
  SIDES = %w[development production].freeze
  # Only these have a history, which a text put together by hand needs.
  TABLES_WITH_HISTORY = %w[lines readings].freeze

  # table => { counter column => [ child table, foreign key ] }
  COUNTERS = {
    "works" => { "lines_count" => %w[lines work_id] },
    "lines" => { "originals_count" => %w[originals line_id], "translations_count" => %w[translations line_id] },
    "originals" => { "items_count" => %w[items original_id] }
  }.freeze

  # A row keeps the JSON text that Postgres made of it, so that its values are written back
  # exactly as they were read. `changes` holds the values that the merge puts on top.
  Row = Struct.new(:json, :changes) do
    def self.from(data) = new(JSON.generate(data), {})
    def data = @data ||= JSON.parse(json).merge(changes)
    def [](column) = data[column]
    def with(values) = self.class.new(json, changes.merge(values))
  end

  # The rows of one database: { "lines" => { 1933 => Row } }
  class Copy
    attr_reader :tables, :migrations, :queues, :database

    # `connection` is a PG::Connection.
    def self.read(connection)
      column = ->(sql) { connection.exec(sql).column_values(0) }
      names = column.("SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY 1")
      queues, others = names.partition { |name| name.start_with?("solid_queue_") }
      unknown = others - TABLES - RAILS_TABLES
      raise Error, "tables that the merge does not know: #{unknown.join(', ')}" if unknown.any?

      tables = TABLES.to_h do |table|
        rows = connection.exec("SELECT id, to_jsonb(t)::text FROM #{table} t ORDER BY id").values
        [ table, rows.to_h { |id, json| [ id.to_i, Row.new(json, {}) ] } ]
      end
      # Tells databases apart, whatever connection string led to them.
      database = connection.exec("SELECT extract(epoch FROM pg_postmaster_start_time())::text, oid::text FROM pg_database WHERE datname = current_database()").values.first
      new(tables, database: database, migrations: column.("SELECT version FROM schema_migrations ORDER BY 1"),
                  queues: queues.to_h { |name| [ name, column.("SELECT count(*) FROM #{name}").first.to_i ] })
    end

    def initialize(tables, migrations: [], queues: {}, database: nil)
      @tables = TABLES.to_h { |table| [ table, tables.fetch(table, {}) ] }
      @migrations = migrations
      @queues = queues
      @database = database
    end

    def [](table) = tables.fetch(table)
  end

  # A row that is in both copies but not the same. `side` is the copy whose row is taken, or nil
  # as long as nobody has decided.
  # `by_hand` holds the values that somebody put together from both copies.
  Difference = Struct.new(:table, :id, :development, :production, :columns, :side, :by_hand, keyword_init: true) do
    def winner = side == "development" ? development : production
  end

  # Decides every row of the merged data, without touching a database.
  class Plan
    attr_reader :development, :production, :rows, :differences, :corrected_counters, :new_ids

    def initialize(development:, production:, decisions: {}, now: Time.now.utc)
      @development, @production, @decisions, @now = development, production, decisions, now
      @differences = []
      @corrected_counters = []
      @new_ids = {}
      check_copies
      @rows = CONTENT_TABLES.to_h { |table| [ table, merge(table) ] }
      check_decisions
      correct_counters
      renumber("versions")
      renumber("version_comments") { |side, row| { "version_id" => new_ids["versions"].fetch([ side, row["version_id"] ]) } }
      record_values_by_hand
    end

    def copy(side) = side == "development" ? development : production
    def undecided = differences.select { |difference| difference.side.nil? }

    private

    def merge(table)
      ours, theirs = development[table], production[table]
      (ours.keys | theirs.keys).sort.to_h do |id|
        next [ id, ours[id] || theirs[id] ] unless ours[id] && theirs[id]

        compared = ours[id].data.keys - COUNTERS.fetch(table, {}).keys
        columns = compared.reject { |column| ours[id][column] == theirs[id][column] }
        [ id, columns.empty? ? ours[id] : resolve(table, id, ours[id], theirs[id], columns) ]
      end
    end

    def resolve(table, id, ours, theirs, columns)
      decision = @decisions.dig(table, id)
      side = SIDES.include?(decision) ? decision : later_side(ours, theirs)
      by_hand = decision.is_a?(Hash) ? decision : {}
      differences << Difference.new(table:, id:, development: ours, production: theirs, columns:, side:, by_hand:)
      winner = side == "development" ? ours : theirs
      by_hand.empty? ? winner : winner.with({ **by_hand, "updated_at" => timestamp })
    end

    def check_copies
      raise Error, "the copies are at different migrations" if development.migrations != production.migrations

      strangers = (development["users"].keys & production["users"].keys).select do |id|
        development["users"][id]["email"] != production["users"][id]["email"]
      end
      raise Error, "user #{strangers.join(', ')} is somebody else in each copy" if strangers.any?
    end

    def check_decisions
      @decisions.each do |table, entries|
        entries.each do |id, decision|
          difference = differences.find { |candidate| candidate.table == table && candidate.id == id }
          raise Error, "a decision for #{table} #{id}, which does not differ" unless difference
          next if SIDES.include?(decision)

          by_hand = decision.is_a?(Hash) && TABLES_WITH_HISTORY.include?(table)
          unknown = by_hand ? decision.keys - difference.columns : [ decision ]
          raise Error, "the decision for #{table} #{id} makes no sense: #{unknown.join(', ')}" if unknown.any?
        end
      end
    end

    # The rule needs one entry that both copies share, and two times that differ.
    def later_side(ours, theirs)
      return if ours["created_at"] != theirs["created_at"] || ours["updated_at"] == theirs["updated_at"]

      ours["updated_at"] > theirs["updated_at"] ? "development" : "production"
    end

    def renumber(table)
      entries = SIDES.flat_map { |side| copy(side)[table].map { |id, row| [ side, id, row ] } }
      entries.sort_by! { |side, id, row| [ row["created_at"], side, id ] }
      rows[table] = {}
      new_ids[table] = {}
      entries.each.with_index(1) do |(side, id, row), new_id|
        new_ids[table][[ side, id ]] = new_id
        rows[table][new_id] = row.with({ "id" => new_id, **(block_given? ? yield(side, row) : {}) })
      end
    end

    # Such a text comes from neither copy, so the history has to show where it started.
    def record_values_by_hand
      differences.each do |difference|
        next if difference.by_hand.empty?

        id = rows["versions"].size + 1
        changes = difference.by_hand.to_h { |column, value| [ column, { "before" => difference.winner[column], "after" => value } ] }
        rows["versions"][id] = Row.from(
          "id" => id, "versionable_type" => difference.table.classify, "versionable_id" => difference.id, "user_id" => nil,
          "event" => "update", "changes_data" => changes, "object_snapshot" => {}, "reviewed" => false,
          "reviewed_at" => nil, "reviewed_by_id" => nil, "created_at" => timestamp, "discarded_at" => nil
        )
      end
    end

    # Postgres drops zeros at the end of a fraction, and the result is compared with the plan.
    def timestamp = @now.strftime("%Y-%m-%dT%H:%M:%S.%6N").sub(/\.?0+\z/, "")

    def correct_counters
      COUNTERS.each do |table, counters|
        counters.each do |column, (child, key)|
          counts = rows[child].each_value.map { |row| row[key] }.tally
          rows[table].each do |id, row|
            count = counts.fetch(id, 0)
            next if row[column] == count

            corrected_counters << [ table, id, column, row[column], count ]
            rows[table][id] = row.with(column => count)
          end
        end
      end
    end
  end

  # Shows the plan to the editor before anything is written.
  class Report
    def initialize(plan) = @plan = plan

    def to_markdown
      [ "# Merge of the two copies of the mvot data", differences, one_copy_only, new_ids, counters, jobs ].join("\n\n") << "\n"
    end

    private

    def differences
      [ "## Rows that differ (#{@plan.differences.size})", *@plan.differences.map { |difference| side_by_side(difference) } ].join("\n\n")
    end

    def side_by_side(difference)
      outcome = difference.side || "not decided"
      outcome += ", with values put together by hand" if difference.by_hand.any?
      merged = @plan.rows[difference.table][difference.id] if difference.side
      rows = difference.columns.map do |column|
        cells = [ difference.development, difference.production, merged ].map { |row| cell(difference.table, row, column) }
        "| #{column} | #{cells.join(' | ')} |"
      end
      [ "### #{difference.table} #{difference.id}#{locus(difference)}: #{outcome}", "",
        "| Field | Development | Production | Merged |", "|---|---|---|---|", *rows ].join("\n")
    end

    def cell(table, row, column)
      return "" if row.nil?
      return "(not shown)" if table == "users"

      value = row[column]
      (value.is_a?(String) ? value : JSON.generate(value)).gsub("|", "\\|").gsub("\n", "<br>")
    end

    def locus(difference)
      line = difference.table == "lines" ? difference.development : @plan.rows["lines"][difference.development["line_id"]]
      " (#{line['locus']})" if line && line["locus"].present?
    end

    def one_copy_only
      lines = SIDES.flat_map do |side|
        other = @plan.copy((SIDES - [ side ]).first)
        CONTENT_TABLES.filter_map do |table|
          ids = @plan.copy(side)[table].keys - other[table].keys
          "- #{table}, only in #{side}: #{ids.size} (#{ranges(ids)})" if ids.any?
        end
      end
      section("Rows that only one copy has, all kept", lines)
    end

    def ranges(ids)
      ids.sort.slice_when { |a, b| b != a + 1 }.map { |run| run.size > 1 ? "#{run.first}-#{run.last}" : run.first.to_s }.join(", ")
    end

    def new_ids
      rows = @plan.new_ids.flat_map { |table, ids| ids.map { |(side, id), new_id| "| #{table} | #{side} | #{id} | #{new_id} |" } }
      section("New ids", [ "| Table | Copy | Old id | New id |", "|---|---|---|---|", *rows ])
    end

    def counters
      section("Counters corrected", @plan.corrected_counters.map { |table, id, column, was, now| "- #{table} #{id}, #{column}: #{was.inspect} becomes #{now}" })
    end

    def jobs
      lines = SIDES.flat_map do |side|
        @plan.copy(side).queues.reject { |_, count| count.zero? }.map { |name, count| "- #{side}: #{count} in #{name}" }
      end
      section("Not taken over: old background jobs", lines)
    end

    def section(title, lines) = [ "## #{title}", "", *(lines.presence || [ "None." ]) ].join("\n")
  end

  # Writes the plan into a database that is a restore of the development copy. Run it in a
  # transaction: it raises when the result is not what was planned.
  class Apply
    def initialize(connection, plan)
      @connection, @plan = connection, plan
    end

    def call
      lock
      check_target
      # Jobs of the past. Their arguments hold version ids that no longer fit.
      @plan.development.queues.each_key { |table| @connection.exec("DELETE FROM #{table}") }
      RENUMBERED_TABLES.reverse_each { |table| @connection.exec("DELETE FROM #{table}") }
      TABLES.each { |table| write(table) }
      TABLES.each { |table| reset_next_id(table) }
      verify
    end

    private

    # Reading stays possible. Without this, a comment written after the check would be deleted.
    def lock
      @connection.exec("LOCK TABLE #{(TABLES + @plan.development.queues.keys).join(', ')} IN EXCLUSIVE MODE NOWAIT")
    rescue PG::LockNotAvailable
      raise Error, "the target is in use, stop mvot first"
    end

    def check_target
      undecided = @plan.undecided.map { |difference| "#{difference.table} #{difference.id}" }
      raise Error, "nobody has decided: #{undecided.join(', ')}" if undecided.any?

      target = Copy.read(@connection)
      raise Error, "the target is one of the two copies" if SIDES.any? { |side| @plan.copy(side).database == target.database }
      changed = TABLES.reject { |table| target[table] == @plan.development[table] }
      changed += target.queues.keys.reject { |table| target.queues[table] == @plan.development.queues[table] }
      raise Error, "the target is no fresh restore of the development copy, it differs in: #{changed.join(', ')}" if changed.any?
    end

    def write(table)
      @plan.rows[table].each do |id, row|
        current = @plan.development[table][id] unless RENUMBERED_TABLES.include?(table)
        next if row.equal?(current)

        current ? update(table, id, row) : insert(table, row)
      end
    end

    def insert(table, row)
      @connection.exec_params("INSERT INTO #{table} SELECT * FROM #{record(table)}", parameters(row))
    end

    def update(table, id, row)
      columns = row.data.keys.map { |column| @connection.quote_ident(column) }.join(", ")
      @connection.exec_params("UPDATE #{table} SET (#{columns}) = (SELECT #{columns} FROM #{record(table)}) WHERE id = $3", [ *parameters(row), id ])
    end

    def record(table) = "jsonb_populate_record(NULL::#{table}, $1::jsonb || $2::jsonb)"
    def parameters(row) = [ row.json, JSON.generate(row.changes) ]

    def reset_next_id(table)
      sequence = @connection.exec("SELECT pg_get_serial_sequence('#{table}', 'id')").getvalue(0, 0)
      # A deleted row still has its history, so its id has to stay used.
      next_id = @connection.exec(<<~SQL).getvalue(0, 0)
        SELECT greatest(
          (SELECT max(id) + 1 FROM #{table}),
          (SELECT max(versionable_id) + 1 FROM versions WHERE versionable_type = '#{table.classify}'),
          (SELECT last_value + is_called::int FROM #{sequence})
        )
      SQL
      # Not setval(), which a rollback does not undo.
      @connection.exec("ALTER SEQUENCE #{sequence} RESTART WITH #{next_id.to_i}")
    end

    def verify
      merged = Copy.read(@connection)
      wrong = TABLES.reject { |table| merged[table].transform_values(&:data) == @plan.rows[table].transform_values(&:data) }
      raise Error, "the result is not what was planned in: #{wrong.join(', ')}" if wrong.any?
    end
  end
end
