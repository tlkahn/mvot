require "test_helper"

# One verse in one manuscript (#61)
class WitnessesControllerTest < ActionDispatch::IntegrationTest
  include WitnessData

  SPOT = { url: "skim:///scan.pdf", page: 4, point: [ 100, 300 ], page_height: 400, dzi_path: "scan/page_5.dzi" }.freeze

  setup do
    @verse, @b28 = verse("VBT 1.2"), manuscript("B28")
  end

  test "each line has its page, its number, what it reads and who says so" do
    lines = outline(@b28, 2, @verse => [ 0, 1 ]) + outline(@b28, 3, @verse => [ 2, 3 ])
    [ { machine_reading: "adyāpi <na>" }, { machine_reading: "nivrtto", editor_reading: "nivṛtto", checked: true },
      { machine_reading: "saṃsayaḥ", editor_reading: "saṃśayaḥ" }, {} ].each_with_index { |attributes, i| lines[i].update!(attributes) }
    outline(manuscript("A9"), 7, @verse => [ 0 ])
    get line_witness_path(@verse, @b28)

    assert_response :success
    assert_select "title", "B28: VBT 1.2"
    assert_select ".manuscript-view h1", "B28: VBT 1.2"
    assert_equal [ "p. 2", "p. 3" ], css_select(".manuscript-lines h2").map(&:text)
    assert_equal [ [ "1", "adyāpi <na>", "Machine draft" ], [ "2", "nivṛtto", "Checked by the editor" ],
                   [ "1", "saṃśayaḥ", "Corrected by the editor, not checked" ], [ "2", "", "Not read" ] ],
                 css_select(".manuscript-lines li").map { |line| [ line["value"], line.at_css(".manuscript-reading")&.text.to_s, line.at_css(".badge").text ] }
    assert_select ".manuscript-edition p", @verse.iast
  end

  test "the edition is in Devanagari if there is no IAST" do
    get line_witness_path(verse("VBT 1.3", nil, raw_line: "किं वा नवात्म"), @b28)

    assert_select ".manuscript-edition p", "किं वा नवात्म"
  end

  test "a manuscript of another work does not have the verse" do
    get line_witness_path(@verse, manuscripts(:kashmir_manuscript))

    assert_response :not_found
  end

  test "a line without a locus has a name too" do
    { { anchor: { prev: "VBT 1.6", next: "VBT 1.7", gap_index: 1, gap_count: 2 } } => "B28: VBT 1.6–VBT 1.7 [1/2]", {} => "B28: line without a number" }.each do |meta, name|
      get line_witness_path(verse(nil, "bhairava uvāca", meta: meta), @b28)

      assert_select "title", name
      assert_select ".manuscript-view h1", name
    end
  end

  test "it leads to the verse before and after, also if the manuscript does not have it" do
    speaker, last = verse(nil, "bhairava uvāca"), verse("VBT 1.3")
    names = [ "Previous: VBT 1.2", "Next: VBT 1.3" ]

    get line_witness_path(speaker, @b28)
    assert_icon_buttons names, ".manuscript-verses"
    assert_equal [ @verse, last ].map { |line| line_witness_path(line, @b28) }, css_select(".manuscript-verses a").pluck("href")
    { @verse => [ "Next: line without a number" ], last => [ "Previous: line without a number" ] }.each do |line, expected|
      get line_witness_path(line, @b28)
      assert_icon_buttons expected, ".manuscript-verses"
    end
  end

  test "the image has the pages of the verse with the outlines of its lines, and starts with the first" do
    outline(@b28, 4, { @verse => [ 0 ] }, rotation: 180)
    outline(@b28, 5, @verse => [ 1, 2 ])
    get line_witness_path(@verse, @b28)

    assert_equal [ [ 4, "/manuscript_images/#{"4".rjust(64, "0")}.jpg", 180, 1 ], [ 5, "/manuscript_images/#{"5".rjust(64, "0")}.jpg", 0, 2 ] ],
                 pages.map { |page| [ *page.values_at("number", "url", "rotation"), page["outlines"].size ] }
    assert_equal [ [ 100, 100 ], [ 500, 100 ], [ 500, 140 ], [ 100, 140 ] ], pages.last["outlines"].last
    assert_equal [ "p. 4", "p. 5" ], css_select(".manuscript-pages button").map(&:text)
    assert_equal 4, start
    assert_select ".manuscript-lines .badge", 3
  end

  test "it starts with the page in the address, or with the one of the reading's old spot" do
    [ 4, 5 ].each { |number| outline(@b28, number, @verse => [ number ]) }
    reading, = record(@verse, @b28, { "saṃśayaḥ" => "saṃśayāḥ" }, pdf_link: SPOT)
    broken, = record(@verse, @b28, { "deva" => "devi" }, pdf_link: SPOT.to_json.to_json)
    other, = record(verse("VBT 1.3"), @b28, { "bhairave" => "bhairavi" }, pdf_link: SPOT)

    { { page: 5 } => 5, { reading: reading.id } => 5, { page: 4, reading: reading.id } => 4,
      { page: 9 } => 4, { page: "x" } => 4, { reading: broken.id } => 4, { reading: other.id } => 4, { page: { a: 1 }, reading: [ 1 ] } => 4 }.each do |choice, expected|
      get line_witness_path(@verse, @b28, choice)
      assert_response :success, choice.inspect
      assert_equal expected, start, choice.inspect
    end
  end

  test "the title of the panel leads to the page that shows the same" do
    [ 4, 5 ].each { |number| outline(@b28, number, @verse => [ number ]) }
    reading, = record(@verse, @b28, { "saṃśayaḥ" => "saṃśayāḥ" }, pdf_link: SPOT)

    [ {}, { page: 5 }, { reading: reading.id }, { page: 4, reading: reading.id } ].each do |choice|
      get line_witness_path(@verse, @b28, choice), headers: { "Turbo-Frame" => "manuscript-panel" }
      assert_select ".manuscript-view h1 a[data-turbo-frame=_top]" do |(title)|
        assert_equal line_witness_path(@verse, @b28, choice), title["href"]
      end
    end
  end

  test "each page leads to the page before and after it that has a verse" do
    before, after = verse("VBT 1.1", "śrutaṃ deva"), verse("VBT 1.3")
    outline(@b28, 1, before => [ 0 ])
    outline(@b28, 2, {})
    outline(@b28, 3, @verse => [ 1 ])  # bound before its start
    outline(@b28, 4, after => [ 0 ])
    outline(@b28, 5, @verse => [ 0 ])
    get line_witness_path(@verse, @b28)

    link = ->(line, number) { { "number" => number, "url" => line_witness_path(line, @b28, page: number) } }
    assert_equal [ [ 5, link[after, 4], nil ], [ 3, link[before, 1], link[after, 4] ] ], pages.map { |page| page.values_at("number", "previous", "next") }
  end

  test "without imported lines it shows the old image of a reading with its spot, and the readings" do
    plain, first, second = [ nil, SPOT, SPOT.merge(point: [ 50, 200 ], dzi_path: "scan/page_6.dzi") ].zip(%w[adyāpi saṃśayaḥ deva]).map do |link, lemma|
      record(@verse, @b28, { lemma => "#{lemma}x" }, pdf_link: link).first
    end
    { {} => [ first, "/manuscripts/scan/page_5.dzi", "208", "208" ], { reading: second.id } => [ second, "/manuscripts/scan/page_6.dzi", "104", "417" ],
      { reading: plain.id } => [ first, "/manuscripts/scan/page_5.dzi", "208", "208" ] }.each do |choice, (shown, *image)|
      get line_witness_path(@verse, @b28, choice)

      assert_equal image, %w[dzi-path marker-x marker-y].map { |name| viewer["data-manuscript-viewer-#{name}-value"] }
      assert_select ".manuscript-pages", 0
      assert_equal [ plain, first, second ].map(&:apparatus_entry), css_select(".manuscript-lines li").map { |item| item.text.split("] ").last.strip }
      assert_equal ([ first, second ] - [ shown ]).map { |reading| line_witness_path(@verse, @b28, reading: reading) }, css_select(".manuscript-lines a").pluck("href")
      assert_no_match "skim:", response.body
    end
  end

  test "if there is no image, it says so" do
    { @verse => "VBT 1.2", verse(nil, "bhairava uvāca") => "line without a number" }.each do |line, name|
      get line_witness_path(line, @b28)

      assert_select ".manuscript-view-empty", "No image of #{name} in B28 is linked."
      assert_select "[data-controller='manuscript-viewer']", 0
      assert_select ".osd-viewer", 0
    end
  end

  test "the panel gets only its frame, with a button that closes it" do
    outline(@b28, 1, @verse => [ 0 ])
    get line_witness_path(@verse, @b28), headers: { "Turbo-Frame" => "manuscript-panel" }
    assert_select "turbo-frame#manuscript-panel .manuscript-view", 1
    assert_select "button[title=Close]", 1
    assert_select ".manuscript-view h1 a[data-turbo-frame=_top]", 1
    assert_select ".site-header", 0

    get line_witness_path(@verse, @b28)
    assert_select ".manuscript-view", 1
    assert_select "turbo-frame .manuscript-view", 0
    assert_select ".manuscript-view button[title=Close]", 0
  end

  private

  def viewer = css_select("[data-controller='manuscript-viewer']").sole
  def pages = JSON.parse(viewer["data-manuscript-viewer-pages-value"])
  def start = pages[viewer["data-manuscript-viewer-start-value"].to_i]["number"]
end
