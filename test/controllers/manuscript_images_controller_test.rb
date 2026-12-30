require "test_helper"

class ManuscriptImagesControllerTest < ActionDispatch::IntegrationTest
  include WitnessData

  setup do
    @root = Pathname(Dir.mktmpdir("manuscripts"))
    @images = @root.join("manuscripts").tap(&:mkpath)
    ManuscriptPage.stubs(:image_dir).returns(@images)
    outline(manuscript("A9"), 1, verse("VBT 1.2") => [ 0 ])
    @page = ManuscriptPage.sole
    @images.join(@page.image).binwrite("a scan")
  end

  teardown { @root.rmtree }

  test "it sends the image of a page, and the browser may keep it" do
    get manuscript_image_path(@page.image)

    assert_response :success
    assert_equal [ "a scan", "image/jpeg" ], [ response.body, response.media_type ]
    assert_match(/immutable/, response.headers["cache-control"])
  end

  test "it does not send other files" do
    unknown = "#{"f" * 64}.jpg"
    @images.join(unknown).write("not a page")
    @root.join("mvot.sqlite3").write("the data")

    [ unknown, "..%2Fmvot.sqlite3", "../mvot.sqlite3", "%2Fetc%2Fpasswd" ].each do |name|
      get "/manuscript_images/#{name}"
      assert_response :not_found, name
    end
  end

  test "a missing file is not found" do
    @images.join(@page.image).delete
    get manuscript_image_path(@page.image)

    assert_response :not_found
  end
end
