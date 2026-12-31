require "test_helper"

# Each place that shows a note on a verse turns its {ms:...} tags into links (#62)
class ManuscriptTagsTest < ActionDispatch::IntegrationTest
  include WitnessData

  NOTE = "As in {ms:B28}"

  setup do
    @verse, @b28 = verse("VBT 1.2"), manuscript("B28")
    outline(@b28, 1, @verse => [ 0 ])
  end

  test "in the note on a verse" do
    @verse.update!(translation_en: NOTE)

    pages_of_the_verse.each { |page| assert_tag_is_link css_at(page, "[data-translation-editor-target=display]") }
  end

  test "in a translation" do
    @verse.translations.create!(content: NOTE)

    pages_of_the_verse.each { |page| assert_tag_is_link css_at(page, ".translation-content") }
  end

  test "in the note on a word, in both views of the words" do
    add_word

    pages_of_the_verse.each do |page|
      [ ".decomp-text .token", ".word-entry-form" ].each { |word| assert_tag_is_link word_note(css_at(page, word)["data-notes-html"]) }
    end
    post ingest_line_path(@verse) # the split words alone
    assert_tag_is_link word_note(css_select(".token").sole["data-notes-html"])
  end

  test "in the editorial notes on the page of the readings" do
    add_reading

    assert_tag_is_link css_at(line_readings_path(@verse), ".editorial-notes-content")
  end

  test "on the page of a reading, with the Markdown of the other pages" do
    assert_tag_is_link css_at(reading_path(add_reading), ".editorial-notes")

    note = css_at(reading_path(add_reading("|a|b|\n|-|-|\n|\"x\"|<b>y</b>|")), ".editorial-notes")
    assert_equal [ %w[a b], [ '"x"', "y" ] ], note.css("tr").map { |row| row.css("th, td").map(&:text) }
    assert_empty note.css("b")
  end

  test "in the JSON of a reading, which the editor of its note shows" do
    patch reading_path(add_reading(""), format: :json), params: { reading: { editorial_notes: NOTE } }

    assert_tag_is_link html(response.parsed_body["editorial_notes_html"])
  end

  test "in the JSON of a word, which the editor of its note shows" do
    patch item_path(add_word, format: :json), params: { item: { gloss: "god" } }

    assert_tag_is_link word_note(response.parsed_body["notes_html"])
  end

  test "more notes do not need more queries" do
    { line_readings_path(@verse) => -> { add_reading }, items_path(format: :json) => -> { add_word }, work_lines_path(@verse.work) => -> { add_word } }.each do |page, add|
      add.call
      get page # some things are read only once
      before = queries { get page }
      3.times { add.call }
      assert_equal before, queries { get page }, page
    end
  end

  private

  def pages_of_the_verse = [ work_lines_path(@verse.work), line_path(@verse) ]

  def add_word
    @verse.originals.create!(original: "deva", seq: @verse.originals.count + 1).items.create!(form: "deva", lemma: "deva", pos: "n", gram: "m", gloss: "god", seq: 1, notes: NOTE)
  end

  def add_reading(note = NOTE) = record(@verse, @b28, { "deva" => "devi" }, editorial_notes: note).sole

  def queries(&request)
    count = 0
    ActiveSupport::Notifications.subscribed(->(*) { count += 1 }, "sql.active_record", &request)
    count
  end

  def css_at(page, selector)
    get page
    css_select(selector).sole
  end

  def html(text) = Nokogiri::HTML5.fragment(text)

  # The first paragraph is the word
  def word_note(text) = html(text).css("p").last

  def assert_tag_is_link(part)
    links = part.css("a[data-turbo-frame=manuscript-panel]").map { |link| [ link.text, link["href"] ] }
    assert_equal [ [ "B28", line_witness_path(@verse, @b28) ] ], links, part.to_html
    assert_equal "As in B28", part.text.strip
  end
end
