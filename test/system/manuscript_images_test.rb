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

  private

  # Tiles as manuscripts:generate_tiles makes them, with one tile for each size
  def add_spot
    10.downto(0) { |level| FileUtils.mkpath(@tiles.join("page_files/#{level}")) && FileUtils.cp(IMAGE, @tiles.join("page_files/#{level}/0_0.jpg")) }
    @tiles.join("page.dzi").write('<Image xmlns="http://schemas.microsoft.com/deepzoom/2008" Format="jpg" Overlap="0" TileSize="1024"><Size Width="600" Height="400"/></Image>')
    @reading.update!(pdf_link: { url: "skim:///scan.pdf", page: 0, point: [ 100, 300 ], page_width: 600, page_height: 400, image_width: 600, image_height: 400,
                                 dzi_path: "#{@tiles.basename}/page.dzi" })
  end
end
