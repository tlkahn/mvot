require "test_helper"
require "rake"

class ProcessLinesTest < ActiveSupport::TestCase
  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?("lines:process_work")
    %w[lines:process lines:process_work].each { |name| Rake::Task[name].reenable }
  end

  test "process_work leaves the lines of other works alone" do
    work, other = %w[order other].map { |name| Work.create!(name: name, slug: name) }
    first = work.lines.create!(raw_line: "ka")
    foreign = other.lines.create!(raw_line: "ga")
    heading = work.lines.create!(raw_line: "uvāca", position: first.id + 0.5)
    Line.any_instance.stubs(:translate!).returns("translation")

    output, = capture_io { Rake::Task["lines:process_work"].invoke(work.id.to_s, "translate") }

    assert_equal [ first.id, heading.id ], output.scan(/Processing Line #(\d+)/).flatten.map(&:to_i)
    assert_not_includes output, "Line ##{foreign.id} "
  end
end
