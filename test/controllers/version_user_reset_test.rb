require "test_helper"

class VersionUserResetTest < ActionDispatch::IntegrationTest
  test "clears version_user after a logged-in request so it does not leak into later code on the same thread" do
    admin = users(:admin)
    post login_path, params: { email: admin.email, password: "password123" }
    get works_path

    assert_response :success
    assert_nil Thread.current[:version_user]
  end
end

class VersionUserTestIsolationTest < ActiveSupport::TestCase
  test "every test starts with no version_user" do
    assert_nil Thread.current[:version_user]
  end
end
