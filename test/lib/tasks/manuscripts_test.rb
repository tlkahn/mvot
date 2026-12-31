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
    folder = "test_kept_#{Process.pid}"
    image = Rails.root.join("public/manuscripts", folder, "page_1.dzi")
    image.dirname.mkpath
    image.write('<Image><Size Width="600" Height="400"/></Image>')
    reading = readings(:orthographic_variant)
    reading.update!(pdf_link: { url: "skim://#{@test_pdf}#page=1", page: 0 })

    capture_io { Rake::Task["manuscripts:generate_tiles"].tap(&:reenable).invoke(@test_pdf.to_s, "1", "#{folder}/page_1") }

    assert_equal [ "page_1.dzi" ], image.dirname.children.map { |file| file.basename.to_s }
    assert_equal [ "#{folder}/page_1.dzi", 600, 400 ], reading.reload.pdf_link.values_at("dzi_path", "image_width", "image_height")
  ensure
    image.dirname.rmtree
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

  def import_lines(directory, answer = nil) = run_with_answer(answer, "manuscripts:import_lines", directory)

  def run_with_answer(answer, task, *arguments)
    before, ENV["APPLY"] = ENV["APPLY"], answer
    Rake::Task[task].tap(&:reenable).invoke(*arguments)
  ensure
    ENV["APPLY"] = before
  end
end
