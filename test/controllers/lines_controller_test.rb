require "test_helper"

class LinesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @line = lines(:one)
    @work = works(:one)
  end

  # === Authentication Tests ===

  test "opens lines index" do
    get work_lines_path(@work)
    assert_response :success
  end

  test "opens line show" do
    get line_path(@line)
    assert_response :success
  end

  # === Icon Tests ===

  test "the buttons on a verse are icons" do
    get work_lines_path(@work)

    assert_icon_buttons [ "Decompose and analyze this line", "Edit translation", "Edit IAST text", "View edit history" ],
                        "#line-#{@line.id} .line-controls"
    assert_icon_buttons [ "Re-analyze verse", "Edit line", "Close" ], "#line-#{@line.id} .line-actions"
  end

  # === Words ===

  test "a word with a note is marked, and can be reached with the keyboard. The other words are plain text" do
    noted = items(:item_with_notes)

    [ work_lines_path(@work), line_path(@line) ].each do |page|
      get page
      assert_select "#line-#{@line.id}" do
        [ ".decomp-text .token", ".word-entry-form" ].each do |word|
          assert_equal [ [ noted.id.to_s, "0", "button" ] ], css_select("#{word}.has-note").map { |tag| [ tag["data-item-id"], tag["tabindex"], tag["role"] ] }
          assert_select "#{word}:not(.has-note)" do |others|
            assert others.none? { |tag| tag["tabindex"] || tag["role"] || tag["data-notes"] || tag["href"] }
          end
        end
      end
      assert_select ".word-sidebar, a.token, a.word-entry-form, .notes-indicator", false
    end
  end

  test "the note on a word starts with the word as in the verse and the passages to compare" do
    items(:item_with_notes).update_columns(notes: "---\nsv: triśirobhedabhinnaṃ\ntestt: MVT 3.12-15\n---\nSee *there*")
    get line_path(@line)
    note = Nokogiri::HTML5.fragment(css_select(".word-entry-form.has-note").sole["data-notes-html"])

    assert_equal [ "triśirobhedabhinnaṃ cf. MVT 3.12-15", "See there" ], note.css("p").map(&:text)
    assert_equal [ "there" ], note.css("em").map(&:text)
  end

  # === Text Order Tests ===

  test "the line list shows an added line at its position, with and without a chapter" do
    first, heading, second = lines_with_heading

    [ {}, { chapter: 1 } ].each do |params|
      get work_lines_path(first.work, params)
      assert_equal [ first, heading, second ].map { |line| "line-#{line.id}" }, css_select(".line-card").map { |card| card["id"] }
    end
  end

  test "the chapter filter knows ASCII and Devanagari digits" do
    lines = { "MVT 1.1" => 1, "MVT १.२" => 1, "MVT 1,3" => 1, "MVT 11.1" => 11, "MVT १२.१" => 12, "MVT x" => nil }.map do |locus, chapter|
      line = works(:two).lines.create!(locus: locus, raw_line: "क")
      [ line, chapter ]
    end

    [ 1, 11, 12 ].each do |chapter|
      get work_lines_path(works(:two), chapter: chapter)
      expected = lines.filter_map { |line, its_chapter| "line-#{line.id}" if its_chapter == chapter }
      assert_equal expected, css_select(".line-card").map { |card| card["id"] }
      assert_equal %w[1 11 12], css_select("a[href*='chapter=']").map { |a| a["href"][/chapter=(\d+)/, 1] }.uniq.sort_by(&:to_i)
    end
  end

  test "previous and next on the line page follow the text order and stay within the work" do
    first, heading, second = lines_with_heading

    { first => [ nil, heading ], heading => [ first, second ], second => [ heading, nil ] }.each do |line, neighbours|
      get line_path(line)
      links = %w[Previous Next].map { |name| css_select(".edit-actions a[title=#{name}]").first&.[]("href") }
      assert_equal neighbours.map { |neighbour| neighbour && line_path(neighbour) }, links
    end
  end

  # === Line Page Tests ===

  test "the page of a line can show an analysis" do
    get line_path(@line)

    assert_equal [ "line-#{@line.id}" ], css_select(".line-card").map { |card| card["id"] }
    assert_select "#line-#{@line.id}-decomp[data-loaded=true] .token", count: @line.originals.sum { |original| original.items.count }
    assert_select "main turbo-cable-stream-source[signed-stream-name=?]", Turbo::StreamsChannel.signed_stream_name("line_#{@line.id}")
  end

  test "the page of a line without an analysis asks for one, and shows its readings" do
    line = lines(:line_without_readings)
    line.readings.create!(manuscript: manuscripts(:kashmir_manuscript), lemma_text: "विश्वम्", reading_text: "विश्वं")
    get line_path(line)

    assert_select "#line-#{line.id}-decomp[data-loaded=false]", count: 1
    assert_select "#line-#{line.id} .readings-count-badge", text: "1 variant"
  end

  test "the View menu of the verses leads to the page of the work" do
    get work_lines_path(@work, chapter: 1)

    assert_select "#view-menu a.nav-menu-item[href=?]", work_path(@work), count: 1 do
      assert_select "svg.icon", 1
      assert_select "span", text: "Work"
    end
  end

  test "the links on the page of a line stay when a new analysis replaces the card" do
    get line_path(@line)

    assert_select "main .edit-actions a", text: "Export LaTeX"
    assert_select ".line-card .edit-actions", count: 0
  end

  # === Export Tests ===

  test "should export line as LaTeX" do
    get export_latex_line_path(@line)
    assert_response :success
    assert_equal "application/x-tex", response.content_type
    assert_match /\\documentclass/, response.body
    assert_match /\\begin\{document\}/, response.body
    assert_match /\\beginnumbering/, response.body
    assert_match /\\endnumbering/, response.body
    assert_match /\\end\{document\}/, response.body
  end

  test "the export of a verse has a name, also when its locus has no Latin letters" do
    { "VBT 1.2" => "vbt-1-2.tex", "मालिनी १.१" => "line-#{@line.id}.tex", nil => "line-#{@line.id}.tex" }.each do |locus, expected|
      @line.update_columns(locus: locus)
      get export_latex_line_path(@line)

      assert_equal expected, response.headers["Content-Disposition"][/filename="(.*?)"/, 1]
    end
  end

  test "should export line with custom options" do
    get export_latex_line_path(@line), params: {
      script: "devanagari",
      include_apparatus: "false"
    }
    assert_response :success
    assert_equal "application/x-tex", response.content_type
  end

  # The job can finish before the response arrives. The response must not overwrite its result.
  test "starting an analysis leaves the page to the job" do
    LineAnalysisJob.expects(:perform_later).with(@line.id, force: true)

    post ingest_line_path(@line, force: true), as: :turbo_stream

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_empty response.body.strip
  end

  test "the JSON of a line has its note as safe HTML" do
    patch line_path(@line, format: :json), params: { line: { translation_en: "- one\n- two {ms:X9}\n\n<script>alert(1)</script>" } }

    html = Nokogiri::HTML5.fragment(response.parsed_body["translation_en_html"].to_s)
    assert_equal [ "one", "two X9" ], html.css("ul li").map(&:text)
    assert_equal "X9", html.at(".manuscript-tag--unknown").text
    assert_empty html.css("script")
  end

  test "each word of a verse is a row with its form, short grammar and meaning" do
    line = lines(:line_without_readings)
    original = line.originals.create!(original: "विश्वम्", seq: 1)
    original.items.create!(form: "विश्वम्", lemma: "विश्व", pos: "noun", gram: "neuter noun; nominative singular", gloss: "universe", seq: 1, iast: "viśvam")
    original.items.create!(form: "एव", lemma: "एव", pos: "particle", gram: "particle", gloss: "only", seq: 2, iast: "eva", notes: "a note")
    [ line_path(line), work_lines_path(line.work) ].each do |path|
      get path
      rows = css_select("#line-#{line.id} .word-entry")

      assert_equal [ [ "विश्वम्", "n. nom. sg.", "universe" ], [ "एव", "particle", "only" ] ],
                   rows.map { |row| row.element_children.map { |part| part.text.squish } }, path
      assert_equal [ "noun: neuter noun; nominative singular", nil ], rows.map { |row| row.at_css(".word-grammar")["title"] }
      assert_equal [ false, true ], rows.map { |row| row.at_css(".word-entry-form")["class"].include?("has-note") }
      assert_equal %w[viśvam eva], rows.map { |row| row.at_css(".word-entry-form")["data-iast"] }
    end
  end

  test "an adopted reading stands at its word, only in the word analysis" do
    line = lines(:line_without_readings)
    line.originals.create!(original: "विश्वम्", seq: 1).items.create!(form: "विश्वम्", lemma: "विश्व", pos: "noun", gram: "neuter", gloss: "universe", seq: 1, iast: "viśvam")
    line.update_columns(iast: "śivaśaktyātmakaṃ viśvam", adopted_variants: { "viśvam" => "sarvam" })
    get line_path(line)

    assert_select ".word-entry--adopted-variant .adopted-reading[title=?]", "Adopted: sarvam (from: viśvam)", text: "विश्वम्", count: 1
    assert_select ".adopted-reading", count: 1
  end

  private

  # Two lines of a work and a heading that was added later between them. Lines of another work have the ids around them.
  def lines_with_heading
    work, other = %w[order other].map { |name| Work.create!(name: name, slug: name) }
    other.lines.create!(raw_line: "ga")
    first, second = %w[ka kha].map.with_index(1) { |text, verse| work.lines.create!(raw_line: text, locus: "VBT 1.#{verse}") }
    other.lines.create!(raw_line: "gha")
    heading = work.lines.create!(raw_line: "uvāca", locus: "VBT 1.2", position: first.id + 0.5)
    other.lines.create!(raw_line: "ṅa")
    [ first, heading, second ]
  end
end
