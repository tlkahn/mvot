# Pages of a manuscript with an image that is made up, and where their outlines are on the screen
module ManuscriptPages
  IMAGE = Rails.root.join("test/fixtures/files/manuscript_page.jpg")

  def self.included(tests)
    tests.setup { @images = Pathname(Dir.mktmpdir("manuscripts")) }
    tests.teardown { FileUtils.rm_rf(@images) }
  end

  private

  def add_page(manuscript, number, verses, attributes = {})
    ManuscriptPage.stubs(:image_dir).returns(@images)
    outline(manuscript, number, verses, attributes)
    FileUtils.cp(IMAGE, manuscript.pages.find_by!(number: number).image_file)
  end

  def box(selector) = page.evaluate_script("[...document.querySelectorAll('#{selector}')].map(element => element.getBoundingClientRect().toJSON())")
  def viewer = box(".osd-viewer").sole

  # When they have stopped moving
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
end
