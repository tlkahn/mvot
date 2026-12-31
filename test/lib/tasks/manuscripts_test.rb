require "test_helper"
require "rake"

class ManuscriptsTaskTest < ActiveSupport::TestCase
  def setup
    Rails.application.load_tasks if Rake::Task.tasks.empty?
    @test_pdf = Rails.root.join("test/fixtures/files/test_manuscript.pdf")
    @output_dir = Rails.root.join("public/manuscripts/test")
  end

  def teardown
    FileUtils.rm_rf(@output_dir) if @output_dir.exist?
  end

  test "manuscripts:generate_tiles creates DZI from PDF" do
    skip "Requires poppler and vips installed" unless system("which pdftoppm > /dev/null 2>&1") && system("which vips > /dev/null 2>&1")
    skip "Test PDF not found" unless File.exist?(@test_pdf)

    Rake::Task["manuscripts:generate_tiles"].reenable
    Rake::Task["manuscripts:generate_tiles"].invoke(@test_pdf.to_s, "1", "test/page_1")

    assert File.exist?(Rails.root.join("public/manuscripts/test/page_1.dzi")), "DZI file should be created"
    assert Dir.exist?(Rails.root.join("public/manuscripts/test/page_1_files")), "Tiles directory should be created"
  end

  test "manuscripts:generate_tiles keeps an image that is there, and gives it to the readings of the page" do
    skip "Requires poppler installed" unless system("which pdfinfo > /dev/null 2>&1")

    with_image("page_1") do |image|
      reading = reading_in(@test_pdf)
      capture_io { generate_tiles(@test_pdf, image) }

      assert_equal [ "page_1.dzi" ], image.dirname.children.map { |file| file.basename.to_s }
      assert_equal [ "#{image.dirname.basename}/page_1.dzi", 792, 600, 400 ],
                   reading.reload.pdf_link.values_at("dzi_path", "page_height", "image_width", "image_height")
    end
  end

  # Without the size of the page there would be no marker
  test "manuscripts:generate_tiles stops if it cannot read the scan, also if the image is there" do
    with_image("page_1") do |image|
      reading = reading_in("/no/such/scan.pdf")
      before = reading.reload.pdf_link

      _, message = capture_io { assert_raises(SystemExit) { generate_tiles("/no/such/scan.pdf", image) } }

      assert_match %r{size of page 1 in /no/such/scan.pdf}, message
      assert_equal before, reading.reload.pdf_link
    end
  end

  test "manuscripts:page_info task exists" do
    assert Rake::Task.task_defined?("manuscripts:page_info"), "page_info task should be defined"
  end

  test "manuscripts:generate_tiles task exists" do
    assert Rake::Task.task_defined?("manuscripts:generate_tiles"), "generate_tiles task should be defined"
  end

  test "manuscripts:import_lines saves only with APPLY=yes, and fails if the import stops" do
    require Rails.root.join("lib/scripts/manuscript_lines_import")

    { nil => false, "no" => false, "yes" => true }.each do |answer, apply|
      ManuscriptLinesImport.any_instance.expects(:run).with(apply: apply).returns(true)
      import_lines("witnesses/A9", answer)
    end

    ManuscriptLinesImport.any_instance.expects(:run).returns(false)
    assert_raises(SystemExit) { import_lines("witnesses/A9") }
    capture_io { assert_raises(SystemExit) { import_lines(nil) } }
  end

  test "manuscripts:link_images saves only with APPLY=yes, and fails if a reading has no image" do
    require Rails.root.join("lib/scripts/reading_images")

    { nil => false, "no" => false, "yes" => true }.each do |answer, apply|
      ReadingImages.any_instance.expects(:run).with(apply: apply).returns(true)
      run_with_answer(answer, "manuscripts:link_images")
    end

    ReadingImages.any_instance.expects(:run).returns(false)
    assert_raises(SystemExit) { run_with_answer(nil, "manuscripts:link_images") }
  end

  private

  def with_image(name)
    image = Rails.root.join("public/manuscripts/test_kept_#{Process.pid}/#{name}.dzi")
    image.dirname.mkpath
    image.write('<Image><Size Width="600" Height="400"/></Image>')
    yield image
  ensure
    image.dirname.rmtree
  end

  def reading_in(scan)
    readings(:orthographic_variant).tap { |reading| reading.update!(pdf_link: { url: "skim://#{scan}#page=1", page: 0 }) }
  end

  def generate_tiles(scan, image)
    Rake::Task["manuscripts:generate_tiles"].tap(&:reenable).invoke(scan.to_s, "1", "#{image.dirname.basename}/#{image.basename(".dzi")}")
  end

  def import_lines(directory, answer = nil) = run_with_answer(answer, "manuscripts:import_lines", directory)

  def run_with_answer(answer, task, *arguments)
    before, ENV["APPLY"] = ENV["APPLY"], answer
    Rake::Task[task].tap(&:reenable).invoke(*arguments)
  ensure
    ENV["APPLY"] = before
  end
end
