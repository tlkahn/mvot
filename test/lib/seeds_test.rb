require "test_helper"

class SeedsTest < ActiveSupport::TestCase
  test "the seeds, which begin by deleting all works, refuse to run when there are works" do
    works = Work.count

    _, message = capture_io do
      assert_raises(SystemExit) { load Rails.root.join("db/seeds.rb") }
    end

    assert_includes message, "FORCE_SEED"
    assert_equal works, Work.count
  end
end
