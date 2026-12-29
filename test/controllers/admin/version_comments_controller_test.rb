require "test_helper"

module Admin
  class VersionCommentsControllerTest < ActionDispatch::IntegrationTest
    setup do
      @version = versions(:old_version)
      @user_comment = version_comments(:first_comment)
    end

    # === Create ===

    test "a new comment has no user" do
      assert_difference "VersionComment.count", 1 do
        post admin_version_comments_path(@version), params: {
          version_comment: { body: "New comment" }
        }
      end

      assert_redirected_to admin_version_path(@version)
      new_comment = VersionComment.last
      assert_equal "New comment", new_comment.body
      assert_nil new_comment.user
      assert_equal @version, new_comment.version
    end

    test "create with invalid data re-renders form" do
      assert_no_difference "VersionComment.count" do
        post admin_version_comments_path(@version), params: {
          version_comment: { body: "" }
        }
      end

      assert_redirected_to admin_version_path(@version)
      assert_equal "Comment could not be saved.", flash[:alert]
    end

    # === Update ===

    test "can update a comment of a former user" do
      patch admin_version_comment_path(@version, @user_comment), params: {
        version_comment: { body: "Updated comment body" }
      }

      assert_redirected_to admin_version_path(@version)
      @user_comment.reload
      assert_equal "Updated comment body", @user_comment.body
    end

    test "update responds with turbo stream" do
      patch admin_version_comment_path(@version, @user_comment), params: {
        version_comment: { body: "Updated via turbo" }
      }, as: :turbo_stream

      assert_response :success
      assert_equal "text/vnd.turbo-stream.html; charset=utf-8", response.content_type
    end

    # === Destroy ===

    test "can delete a comment of a former user" do
      assert_difference "VersionComment.count", -1 do
        delete admin_version_comment_path(@version, @user_comment)
      end

      assert_redirected_to admin_version_path(@version)
    end

    test "destroy responds with turbo stream" do
      delete admin_version_comment_path(@version, @user_comment), as: :turbo_stream

      assert_response :success
      assert_equal "text/vnd.turbo-stream.html; charset=utf-8", response.content_type
    end
  end
end
