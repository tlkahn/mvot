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

  test "manuscripts:page_info task exists" do
    assert Rake::Task.task_defined?("manuscripts:page_info"), "page_info task should be defined"
  end

  test "manuscripts:generate_tiles task exists" do
    assert Rake::Task.task_defined?("manuscripts:generate_tiles"), "generate_tiles task should be defined"
  end
end
