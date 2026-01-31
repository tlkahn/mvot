require "test_helper"

module Admin
  class VersionCommentsControllerTest < ActionDispatch::IntegrationTest
    setup do
      @admin = users(:admin)
      @verified_user = users(:verified_user)
      @version = versions(:old_version)
      @user_comment = version_comments(:first_comment)
      @admin_comment = version_comments(:second_comment)
    end

    # === Create ===

    test "logged-in user can create comment" do
      log_in_as(@verified_user)

      assert_difference "VersionComment.count", 1 do
        post admin_version_comments_path(@version), params: {
          version_comment: { body: "New comment from verified user" }
        }
      end

      assert_redirected_to admin_version_path(@version)
      new_comment = VersionComment.last
      assert_equal "New comment from verified user", new_comment.body
      assert_equal @verified_user, new_comment.user
      assert_equal @version, new_comment.version
    end

    test "admin can create comment" do
      log_in_as(@admin)

      assert_difference "VersionComment.count", 1 do
        post admin_version_comments_path(@version), params: {
          version_comment: { body: "New comment from admin" }
        }
      end

      assert_redirected_to admin_version_path(@version)
    end

    test "guest is redirected to login when creating comment" do
      assert_no_difference "VersionComment.count" do
        post admin_version_comments_path(@version), params: {
          version_comment: { body: "Attempt to create comment" }
        }
      end

      assert_redirected_to login_path
    end

    test "create with invalid data re-renders form" do
      log_in_as(@verified_user)

      assert_no_difference "VersionComment.count" do
        post admin_version_comments_path(@version), params: {
          version_comment: { body: "" }
        }
      end

      assert_redirected_to admin_version_path(@version)
      assert_equal "Comment could not be saved.", flash[:alert]
    end

    # === Update ===

    test "owner can update their own comment" do
      log_in_as(@verified_user)

      patch admin_version_comment_path(@version, @user_comment), params: {
        version_comment: { body: "Updated comment body" }
      }

      assert_redirected_to admin_version_path(@version)
      @user_comment.reload
      assert_equal "Updated comment body", @user_comment.body
    end

    test "admin can update any comment" do
      log_in_as(@admin)

      patch admin_version_comment_path(@version, @user_comment), params: {
        version_comment: { body: "Admin updated this comment" }
      }

      assert_redirected_to admin_version_path(@version)
      @user_comment.reload
      assert_equal "Admin updated this comment", @user_comment.body
    end

    test "non-owner non-admin cannot update comment" do
      # Create a second verified user
      other_user = User.create!(
        email: "other@example.com",
        password: "password123",
        role: :verified,
        email_verified: true
      )
      log_in_as(other_user)

      patch admin_version_comment_path(@version, @user_comment), params: {
        version_comment: { body: "Trying to update someone else's comment" }
      }

      assert_redirected_to admin_version_path(@version)
      assert_equal "You are not authorized to perform this action.", flash[:alert]
      @user_comment.reload
      assert_not_equal "Trying to update someone else's comment", @user_comment.body
    end

    test "guest cannot update comment" do
      original_body = @user_comment.body

      patch admin_version_comment_path(@version, @user_comment), params: {
        version_comment: { body: "Guest update attempt" }
      }

      assert_redirected_to login_path
      @user_comment.reload
      assert_equal original_body, @user_comment.body
    end

    test "update responds with turbo stream" do
      log_in_as(@verified_user)

      patch admin_version_comment_path(@version, @user_comment), params: {
        version_comment: { body: "Updated via turbo" }
      }, as: :turbo_stream

      assert_response :success
      assert_equal "text/vnd.turbo-stream.html; charset=utf-8", response.content_type
    end

    # === Destroy ===

    test "owner can delete their own comment" do
      log_in_as(@verified_user)

      assert_difference "VersionComment.count", -1 do
        delete admin_version_comment_path(@version, @user_comment)
      end

      assert_redirected_to admin_version_path(@version)
    end

    test "admin can delete any comment" do
      log_in_as(@admin)

      assert_difference "VersionComment.count", -1 do
        delete admin_version_comment_path(@version, @user_comment)
      end

      assert_redirected_to admin_version_path(@version)
    end

    test "non-owner non-admin cannot delete comment" do
      other_user = User.create!(
        email: "another@example.com",
        password: "password123",
        role: :verified,
        email_verified: true
      )
      log_in_as(other_user)

      assert_no_difference "VersionComment.count" do
        delete admin_version_comment_path(@version, @user_comment)
      end

      assert_redirected_to admin_version_path(@version)
      assert_equal "You are not authorized to perform this action.", flash[:alert]
    end

    test "guest cannot delete comment" do
      assert_no_difference "VersionComment.count" do
        delete admin_version_comment_path(@version, @user_comment)
      end

      assert_redirected_to login_path
    end

    test "destroy responds with turbo stream" do
      log_in_as(@verified_user)

      delete admin_version_comment_path(@version, @user_comment), as: :turbo_stream

      assert_response :success
      assert_equal "text/vnd.turbo-stream.html; charset=utf-8", response.content_type
    end

    private

    def log_in_as(user)
      post login_path, params: { email: user.email, password: "password123" }
    end
  end
end
