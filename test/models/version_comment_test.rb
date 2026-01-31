require "test_helper"

class VersionCommentTest < ActiveSupport::TestCase
  setup do
    @version = versions(:unreviewed_line_update)
    @user = users(:verified_user)
  end

  # === Validations ===

  test "valid with required attributes" do
    comment = VersionComment.new(version: @version, user: @user, body: "This is a comment")
    assert comment.valid?
  end

  test "invalid without body" do
    comment = VersionComment.new(version: @version, user: @user, body: nil)
    assert_not comment.valid?
    assert_includes comment.errors[:body], "can't be blank"
  end

  test "invalid with empty body" do
    comment = VersionComment.new(version: @version, user: @user, body: "")
    assert_not comment.valid?
    assert_includes comment.errors[:body], "can't be blank"
  end

  test "invalid without version" do
    comment = VersionComment.new(user: @user, body: "Test comment")
    assert_not comment.valid?
    assert_includes comment.errors[:version], "must exist"
  end

  test "invalid without user" do
    comment = VersionComment.new(version: @version, body: "Test comment")
    assert_not comment.valid?
    assert_includes comment.errors[:user], "must exist"
  end

  # === Associations ===

  test "belongs to version" do
    comment = version_comments(:first_comment)
    assert_equal versions(:old_version), comment.version
  end

  test "belongs to user" do
    comment = version_comments(:first_comment)
    assert_equal users(:verified_user), comment.user
  end

  test "version has many comments" do
    version = versions(:old_version)
    assert_respond_to version, :comments
    assert_includes version.comments, version_comments(:first_comment)
  end

  test "user has many version_comments" do
    user = users(:verified_user)
    assert_respond_to user, :version_comments
    assert_includes user.version_comments, version_comments(:first_comment)
  end

  # === Scopes ===

  test "recent scope orders by created_at ascending" do
    version = versions(:old_version)
    comments = version.comments.recent

    # Verify the order is ascending (oldest first)
    # admin_comment: 2.hours.ago, first_comment: 1.hour.ago, second_comment: 30.minutes.ago
    assert_equal version_comments(:admin_comment), comments.first
    assert_equal version_comments(:second_comment), comments.last
  end

  # === Dependent Destroy ===

  test "destroying version destroys associated comments" do
    version = versions(:old_version)
    comment_ids = version.comments.pluck(:id)

    assert_difference "VersionComment.count", -comment_ids.size do
      version.destroy
    end

    comment_ids.each do |id|
      assert_nil VersionComment.find_by(id: id)
    end
  end

  test "destroying user destroys associated comments" do
    # Create a new user for this test to avoid affecting other tests
    user = User.create!(email: "test_commenter@example.com", password: "password123", role: :verified)
    comment = VersionComment.create!(version: @version, user: user, body: "Test comment")

    assert_difference "VersionComment.count", -1 do
      user.destroy
    end

    assert_nil VersionComment.find_by(id: comment.id)
  end
end
