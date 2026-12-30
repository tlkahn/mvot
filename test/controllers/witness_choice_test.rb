require "test_helper"

# ?witness=B28 shows the verses as B28 reads them, on the list, on the page of a verse and on its readings
class WitnessChoiceTest < ActionDispatch::IntegrationTest
  include WitnessData

  setup do
    @line = verse("VBT 1.2")
    @next = verse("VBT 1.3")
    @b28, @c4245 = manuscript("B28"), manuscript("C4245")
    record @line, @b28, { "saṃśayaḥ" => "saṃśayā" }
    record @line, @c4245, { "nivṛtto" => "nivṛttaṃ" }
  end

  test "the menu has the edition and the witnesses, and shows the chosen one" do
    manuscript("G")

    each_page do |path|
      { nil => "Edition", "B28" => "B28", "G" => "Edition", "unknown" => "Edition", "" => "Edition" }.each do |witness, chosen|
        get path.call(witness: witness)
        assert_equal %w[Edition B28 C4245], css_select("header select[aria-label=Witness] option").map(&:text)
        assert_equal [ chosen ], css_select("header select option[selected]").map(&:text), "#{path.call} with #{witness.inspect}"
      end
    end
  end

  test "there is no menu for a work without readings, nor for the readings of all works" do
    line = Work.create!(name: "Śivasūtra").lines.create!(raw_line: "किं वा")

    [ work_lines_path(line.work), line_path(line), line_readings_path(line), readings_path ].each do |path|
      get path
      assert_response :success
      assert_select "select[aria-label=Witness]", false, path
    end
  end

  test "every page shows the verse as the chosen manuscript reads it, and marks its words" do
    each_page do |path|
      get path.call(witness: "B28")
      assert_equal "adyāpi na nivṛtto me [saṃśayā|Edition: saṃśayaḥ] parameśvara / kiṃrūpaṃ tattvato deva śabdarāśikalāmayam", witness_text
      get path.call(witness: "C4245")
      assert_equal "adyāpi na [nivṛttaṃ|Edition: nivṛtto] me saṃśayaḥ parameśvara / kiṃrūpaṃ tattvato deva śabdarāśikalāmayam", witness_text
      get path.call
      assert_select ".witness-text", false
    end
  end

  test "corrections and later notes are named at the word" do
    record @line, @c4245, { "nivṛtto" => "nivṛtto" }, witness_type: "corrected", certainty: "uncertain"
    record @line, @c4245, { "nivṛtto" => "nirvṛtto" }, witness_type: "marginal"
    record @line, @c4245, { "nivṛtto" => "nivṛttā" }, witness_type: "interlinear"
    get line_path(@line, witness: "C4245")

    assert_includes witness_text, "[nivṛttaṃ|Edition: nivṛtto|Corrected: nivṛtto(?!)|In the margin: nirvṛtto|Between the lines: nivṛttā]"
  end

  test "below the verse stands what the verse cannot show" do
    record @next, @b28, { "kiṃ vā" => "kiṃ", "navātma" => "navātmaka", "nava" => "na va" }
    Lacuna.create!(line: @next, manuscript: @c4245, start_locus: "1.3c", raw_note: "x", note_fingerprint: "x", last_synced_at: Time.current)
    Lacuna.create!(line: @next, manuscript: @c4245, start_locus: "1.4a", end_locus: "1.5d", raw_note: "y", note_fingerprint: "y", last_synced_at: Time.current)
    missing = verse("VBT 1.4", "nādabindumayaṃ vāpi")

    { [ @line, "B28" ] => [], [ @next, "B28" ] => [ "Not placed: kiṃ vā → kiṃ, nava → na va" ],
      [ @next, "C4245" ] => [ "No reading recorded for C4245", "Gap: 1.3c" ], [ missing, "C4245" ] => [ "Missing in C4245" ] }.each do |(line, witness), notes|
      [ line_path(line, witness: witness), line_readings_path(line, witness: witness) ].each do |path|
        get path
        assert_equal notes, css_select(".witness-text .witness-note").map { |note| note.text.squish }, path
      end
    end
    assert_select ".witness-verse", false, "The text of the edition would be misleading"
  end

  test "readings are escaped" do
    record @line, @b28, { "deva" => "<b>devī</b>" }
    record @line, @b28, { "<i>" => "<u>" }
    get line_path(@line, witness: "B28")

    assert_select ".witness-text b, .witness-text i, .witness-text u", false
    assert_includes witness_text, "[<b>devī</b>|Edition: deva]"
  end

  test "a verse without IAST text says so" do
    empty = verse("VBT 1.4", nil)

    [ line_path(empty, witness: "B28"), line_readings_path(empty, witness: "B28") ].each do |path|
      get path
      assert_select "main .witness-note, .inline-error-msg", { text: "IAST text is missing for this line.", count: 1 }, path
      assert_select ".witness-verse", false
    end
  end

  test "all links to verses keep the choice" do
    middle, last = @next, verse("VBT 2.1", "a / b")
    record middle, @b28, { "navātma" => "navātmaka" }

    { { witness: "B28" } => { witness: "B28" }, { witness: "unknown" } => {}, {} => {} }.each do |params, kept|
      get work_lines_path(vijnanabhairava, chapter: 1, **params)
      assert_equal [ 1, 2, nil ].map { |chapter| work_lines_path(vijnanabhairava, { chapter: chapter }.compact.merge(kept)) }, links(".chapter-link")
      assert_equal [ @line, middle ].map { |line| line_readings_path(line, kept) }, links(".readings-count-badge")

      get line_path(middle, params)
      assert_equal [ line_path(@line, kept), line_path(last, kept) ], links(".edit-actions", %w[[title=Previous] [title=Next]])
      assert_equal [ work_lines_path(vijnanabhairava, chapter: 1, anchor: "line-#{middle.id}", **kept) ],
                   css_select(".back-button").map { |button| button["data-back-fallback-url-value"] }

      get line_readings_path(middle, params)
      assert_equal [ work_lines_path(vijnanabhairava, anchor: "line-#{middle.id}", **kept), line_readings_path(@line, kept), line_readings_path(last, kept) ],
                   links(".line-reference", %w[.locus-link [title^=Previous] [title^=Next]])
    end
  end

  test "the text of the edition cannot be edited, and has no script buttons, while it is not shown" do
    [ work_lines_path(vijnanabhairava), line_path(@line) ].each do |path|
      { "B28" => [ true, 0 ], nil => [ false, 1 ] }.each do |witness, (disabled, scripts)|
        get path, params: { witness: witness }.compact
        assert_equal disabled, css_select("#line-#{@line.id} [title='Edit IAST text']").first.key?("disabled")
        assert_select "#line-#{@line.id} .line-script-selector", scripts
        assert_select "header .script-selector", path == line_path(@line) ? 0 : scripts
      end
    end
  end

  test "more verses do not need more queries" do
    Lacuna.create!(line: @next, manuscript: @b28, start_locus: "1.4a", end_locus: "1.9d", raw_note: "x", note_fingerprint: "x", last_synced_at: Time.current)
    path = work_lines_path(vijnanabhairava, witness: "B28")
    get path
    before = queries_for(path)
    5.times { |i| record verse("VBT 1.#{i + 4}", "tad asāratayā devi"), @c4245, { "devi" => "devī" } }

    assert_equal before, queries_for(path)
  end

  test "a reading that is not certain has its mark in the verse and in the list below it" do
    record @line, @b28, { "deva" => "devī" }, certainty: "uncertain"
    record @line, @b28, { "śiva" => "śivā" }, certainty: "probable"

    each_page do |path|
      get path.call(witness: "B28")
      assert_equal [ nil, "(?!)" ], css_select(".witness-verse mark").map { |mark| mark.at_css("sup")&.text }, path.call
      assert_select ".witness-note", text: "Not placed: śiva → śivā(?)"
    end
  end

  test "the list of readings that are not placed tells corrections and later notes from the first writing" do
    { "primary" => "kiṃ", "corrected" => "kiṃ ca", "marginal" => "kiṃ tu", "interlinear" => "kiṃ nu" }.each do |type, reading|
      record @next, @b28, { "kiṃ vā" => reading }, witness_type: type, certainty: type == "corrected" ? "uncertain" : "certain"
    end
    get line_path(@next, witness: "B28")

    assert_select ".witness-note", text: "Not placed: kiṃ vā → kiṃ, kiṃ vā → kiṃ ca(?!) (corrected), kiṃ vā → kiṃ tu (in the margin), kiṃ vā → kiṃ nu (between the lines)"
  end

  private

  def each_page(&) = [ ->(**params) { work_lines_path(vijnanabhairava, **params) }, ->(**params) { line_path(@line, **params) }, ->(**params) { line_readings_path(@line, **params) } ].each(&)

  def queries_for(path)
    count = 0
    ActiveSupport::Notifications.subscribed(->(*, sql) { count += 1 unless sql[:name] == "SCHEMA" }, "sql.active_record") { get path }
    count
  end

  def links(within, parts = [ "" ]) = parts.flat_map { |part| css_select("#{within} #{part}".strip).map { |link| link["href"] } }

  # The first verse, with [reading|notes of the reading] where the manuscript differs
  def witness_text
    verse = css_select(".witness-verse").first or return
    verse.css(".verse-line").map do |line|
      line.children.map { |part| part.name == "mark" ? "[#{part.children.first.text}|#{part.css("[role=tooltip] > *").map(&:text).join("|")}]" : part.text }.join.squish
    end.join(" / ")
  end
end
