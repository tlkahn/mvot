require "application_system_test_case"

# The image of a reading in its manuscript, on an image that is made up
class ManuscriptImagesTest < ApplicationSystemTestCase
  include WitnessData

  IMAGE = Rails.root.join("test/fixtures/files/manuscript_page.jpg")

  setup do
    @images = Pathname(Dir.mktmpdir("manuscripts"))
    @tiles = Rails.public_path.join("manuscripts", "test-#{Process.pid}")
    @verse, @a9 = verse("VBT 1.2"), manuscript("A9")
    @reading, = record(@verse, @a9, { "saṃśayaḥ" => "saṃśayāḥ" }, folio_reference: "1r")
  end

  teardown { [ @images, @tiles ].each { |folder| FileUtils.rm_rf(folder) } }

  test "a reading with a spot opens its page with the spot, and the viewer does not come from another server" do
    add_spot
    visit reading_path(@reading)
    click_button "View Manuscript"

    assert_selector ".openseadragon-canvas canvas"
    assert_selector ".variant-marker-overlay"
    assert_selector "img[src*='zoomin']", visible: :all
    assert page.evaluate_script("[...document.querySelectorAll('.osd-viewer img')].every(image => image.complete && image.naturalWidth > 0)")
    urls = page.evaluate_script("performance.getEntriesByType('resource').map(entry => entry.name)").grep(/openseadragon/)
    assert_equal [ URI(current_url).host ], urls.map { |url| URI(url).host }.uniq
  end

  test "a reading opens the page with the outlines of its verse, and not the old spot" do
    add_spot
    add_page(1, @verse => [ 0, 1 ])
    visit reading_path(@reading)
    click_button "View Manuscript"

    assert_selector ".openseadragon-canvas canvas"
    assert_selector ".line-outlines polygon", count: 2
    assert_no_selector ".variant-marker-overlay"
    assert_no_selector ".manuscript-pages"
    assert_no_selector ".navigator" # It would cover the end of the last line.
    first, second = outlines
    assert_operator first["bottom"], :<, second["top"]
    assert_in_view first, second
    # The whole page is 6 lines high, so the viewer went closer
    assert_operator first["width"], :>, viewer["width"] / 2

    click_button "Hide Marker"
    assert_no_selector ".line-outlines"
    click_button "Show Marker"
    assert_selector ".line-outlines"
  end

  test "a page that was scanned upside down is turned" do
    add_page(1, { @verse => [ 0, 1 ] }, rotation: 180)
    visit reading_path(@reading)
    click_button "View Manuscript"

    assert_selector ".line-outlines polygon", count: 2
    first, second = outlines
    assert_operator first["top"], :>, second["bottom"]
    assert_in_view first, second
  end

  test "a page that was scanned on its side fits the viewer" do
    add_page(1, { @verse => [ 0, 1 ] }, rotation: 90)
    visit reading_path(@reading)
    click_button "View Manuscript"

    assert_selector ".line-outlines polygon", count: 2
    first, second = outlines
    assert_operator first["height"], :>, first["width"]
    assert_in_view first, second
  end

  test "a verse on two pages has a button for each, and starts with the page of the old spot" do
    @reading.update!(pdf_link: { url: "skim:///scan.pdf", page: 1 })
    add_page(1, @verse => [ 0, 1 ])
    add_page(2, @verse => [ 2 ])
    visit line_readings_path(@verse)
    find("#reading-#{@reading.id} .siglum").hover
    click_button "View Manuscript"

    assert_selector ".manuscript-pages button[aria-pressed=true]", text: "p. 2"
    assert_selector ".line-outlines polygon", count: 1
    click_button "Hide Marker"
    click_button "p. 1"
    assert_selector ".manuscript-pages button[aria-pressed=true]", text: "p. 1"
    assert_selector ".line-outlines polygon", count: 2, visible: :hidden
    click_button "Show Marker"
    assert_selector ".line-outlines polygon", count: 2
    assert_in_view(*outlines)
  end

  private

  def add_page(number, verses, attributes = {})
    ManuscriptPage.stubs(:image_dir).returns(@images)
    outline(@a9, number, verses, attributes)
    FileUtils.cp(IMAGE, @a9.pages.find_by!(number: number).image_file)
  end

  def box(selector) = page.evaluate_script("[...document.querySelectorAll('#{selector}')].map(element => element.getBoundingClientRect().toJSON())")
  def viewer = box(".osd-viewer").sole

  # Where the outlines are on the screen, when they have stopped moving
  def outlines
    before = nil
    page.document.synchronize(5, errors: [ Capybara::ExpectationNotMet ]) do
      now = box(".line-outlines polygon")
      raise Capybara::ExpectationNotMet, "The outlines move" unless now == before.tap { before = now }
    end
    before
  end

  def assert_in_view(*boxes)
    frame = viewer
    boxes.each do |box|
      assert box["left"] >= frame["left"] && box["right"] <= frame["right"] && box["top"] >= frame["top"] && box["bottom"] <= frame["bottom"], "#{box} is not in #{frame}"
    end
  end

  # Tiles as manuscripts:generate_tiles makes them, with one tile for each size
  def add_spot
    10.downto(0) { |level| FileUtils.mkpath(@tiles.join("page_files/#{level}")) && FileUtils.cp(IMAGE, @tiles.join("page_files/#{level}/0_0.jpg")) }
    @tiles.join("page.dzi").write('<Image xmlns="http://schemas.microsoft.com/deepzoom/2008" Format="jpg" Overlap="0" TileSize="1024"><Size Width="600" Height="400"/></Image>')
    @reading.update!(pdf_link: { url: "skim:///scan.pdf", page: 0, point: [ 100, 300 ], page_width: 600, page_height: 400, image_width: 600, image_height: 400,
                                 dzi_path: "#{@tiles.basename}/page.dzi" })
  end
end
