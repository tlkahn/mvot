require "test_helper"

# Readings open the imported lines of their manuscript, or else their old image with the spot. Nothing leads to Skim,
# although its links are still in the data (#60, #64)
class ManuscriptLinesTest < ActionDispatch::IntegrationTest
  include WitnessData

  SPOT = { url: "skim:///scan.pdf", page: 4, point: [ 100, 300 ], page_height: 400, dzi_path: "scan/page_5.dzi" }.freeze

  setup do
    @verse, @a9, @s999 = verse("VBT 1.2"), manuscript("A9"), manuscript("S999")
    @new, @old = [ @a9, @s999 ].map { |witness| record(@verse, witness, { "saṃśayaḥ" => "saṃśayāḥ" }, pdf_link: SPOT).first }
    outline(@a9, 4, { @verse => [ 0 ] }, rotation: 180)
    outline(@a9, 5, @verse => [ 1, 2 ])
  end

  test "the readings of a verse open the imported pages" do
    get line_readings_path(@verse)

    assert_no_match "skim:", response.body
    links = [ @new, @old ].map { |reading| css_select("#reading-#{reading.id} [title='View Manuscript']").sole }
    assert_opens_lines links.first
    assert_opens_spot links.last
  end

  test "the page of a reading opens the imported pages" do
    get reading_path(@new)
    assert_no_match(/skim/i, response.body)
    assert_opens_lines image_link

    get reading_path(@old)
    assert_no_match(/skim/i, response.body)
    assert_opens_spot image_link
  end

  test "the readings of a manuscript lead to the page of the reading and to its image" do
    other = verse("VBT 1.3")
    { @a9 => [ @new, :assert_opens_lines ], @s999 => [ @old, :assert_opens_spot ] }.each do |witness, (reading, opens)|
      without = record(other, witness, { "bhairave" => "bhairavi" }).first
      get readings_manuscript_path(witness)

      assert_no_match "skim:", response.body
      assert_equal [ reading, without ].map { |each| reading_path(each) }, css_select("a[title=View]").pluck("href")
      send opens, css_select("a[title='View Manuscript']").sole
    end
  end

  test "the JSON has no link to Skim" do
    [ line_readings_path(@verse, format: :json), reading_path(@old, format: :json) ].each do |path|
      get path
      readings = Array.wrap(response.parsed_body)

      assert_includes readings.pluck("id"), @old.id
      assert_no_match(/skim|pdf_link/, response.body)
    end
  end

  test "a reading without a link, or with a damaged one, gets the image too" do
    [ nil, {}, SPOT.to_json.to_json ].each do |link|
      @new.update!(pdf_link: link)
      get line_readings_path(@verse)

      get css_select("#reading-#{@new.id} [title='View Manuscript']").sole["href"]
      assert_equal "0", viewer["data-manuscript-viewer-start-value"]
    end
  end

  test "a verse that the manuscript does not have keeps its old image" do
    other = record(verse("VBT 1.3"), @a9, { "bhairave" => "bhairavi" }, pdf_link: SPOT).first
    get reading_path(other)

    assert_opens_spot image_link
  end

  test "more readings do not need more queries for the lines" do
    [ line_readings_path(@verse), readings_manuscript_path(@a9), readings_path, readings_path(format: :json) ].each do |path|
      before = line_queries { get path }
      assert_operator before, :>, 0, path
      add_readings
      assert_equal before, line_queries { get path }, path
    end
  end

  private

  def image_link = css_select("a").find { |link| link.text == "View Manuscript" }
  def viewer = css_select("[data-controller='manuscript-viewer']").sole

  # In the panel. The two pages of the verse, and it starts with the one of the old spot
  def assert_opens_lines(link)
    assert_equal "manuscript-panel", link["data-turbo-frame"]
    get link["href"]
    assert_nil viewer["data-manuscript-viewer-dzi-path-value"]
    first, second = JSON.parse(viewer["data-manuscript-viewer-pages-value"])
    assert_equal [ "/manuscript_images/#{"4".rjust(64, "0")}.jpg", 180, 1 ], [ first["url"], first["rotation"], first["outlines"].size ]
    assert_equal [ [ 100, 100 ], [ 500, 100 ], [ 500, 140 ], [ 100, 140 ] ], second["outlines"].last
    assert_equal "1", viewer["data-manuscript-viewer-start-value"]
  end

  def assert_opens_spot(link)
    assert_equal "manuscript-panel", link["data-turbo-frame"]
    get link["href"]
    assert_equal "/manuscripts/scan/page_5.dzi", viewer["data-manuscript-viewer-dzi-path-value"]
  end

  def add_readings
    @count = @count.to_i + 1
    record(@verse, @a9, { "deva" => "devi #{@count}" })
    record(verse("VBT 9.#{@count}", "deva"), @a9, { "deva" => "devi" }).each { |reading| outline(@a9, 100 + @count, reading.line => [ 0 ]) }
  end

  def line_queries(&request)
    queries = 0
    count = ->(*, payload) { queries += 1 if payload[:sql].match?(/FROM "manuscript_(lines|pages|line_places)"/) }
    ActiveSupport::Notifications.subscribed(count, "sql.active_record", &request)
    queries
  end
end
