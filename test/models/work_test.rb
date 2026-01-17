require "test_helper"

class WorkTest < ActiveSupport::TestCase
  test "work can belong to user" do
    work = works(:one)
    user = users(:admin)
    work.user = user
    assert work.save
    assert_equal user, work.user
  end

  test "work can have no user" do
    work = works(:one)
    work.user = nil
    assert work.save
    assert_nil work.user
  end
end
