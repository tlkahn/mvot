require "test_helper"

module Admin
  class VersionsControllerTest < ActionDispatch::IntegrationTest
    setup do
      @admin = users(:admin)
      @verified_user = users(:verified_user)
      @unreviewed_version = versions(:unreviewed_line_update)
      @reviewed_version = versions(:reviewed_line_update)
    end

    # === Authorization ===

    test "anonymous cannot access versions index" do
      get admin_versions_path
      assert_redirected_to root_path
      assert_equal "You must be an administrator to access this page.", flash[:alert]
    end

    test "verified user cannot access versions index" do
      log_in_as(@verified_user)
      get admin_versions_path
      assert_redirected_to root_path
    end

    test "admin can access versions index" do
      log_in_as(@admin)
      get admin_versions_path
      assert_response :success
    end

    # === Index ===

    test "admin can view all versions" do
      log_in_as(@admin)
      get admin_versions_path
      assert_response :success
      assert_select "table.versions-table"
    end

    test "index filters by unreviewed" do
      log_in_as(@admin)
      get admin_versions_path(unreviewed: "true")
      assert_response :success
    end

    test "index filters by type" do
      log_in_as(@admin)
      get admin_versions_path(type: "Line")
      assert_response :success
    end

    test "index filters by since date" do
      log_in_as(@admin)
      get admin_versions_path(since: 1.day.ago.iso8601)
      assert_response :success
    end

    # === Show ===

    test "admin can view version details" do
      log_in_as(@admin)
      get admin_version_path(@unreviewed_version)
      assert_response :success
    end

    test "show displays version metadata" do
      log_in_as(@admin)
      get admin_version_path(@unreviewed_version)
      assert_response :success
      assert_select ".version-meta"
    end

    test "show displays changes diff" do
      log_in_as(@admin)
      get admin_version_path(@unreviewed_version)
      assert_response :success
      assert_select ".version-section"
    end

    test "logged-in non-admin can view version details" do
      log_in_as(@verified_user)
      get admin_version_path(@unreviewed_version)
      assert_response :success
    end

    test "guest cannot view version details" do
      get admin_version_path(@unreviewed_version)
      assert_redirected_to login_path
    end

    # === Auto-review on view ===

    test "viewing version as admin auto-marks it as reviewed" do
      log_in_as(@admin)
      assert_not @unreviewed_version.reviewed?

      get admin_version_path(@unreviewed_version)
      assert_response :success

      @unreviewed_version.reload
      assert @unreviewed_version.reviewed?
      assert_equal @admin, @unreviewed_version.reviewed_by
    end

    test "viewing version as non-admin does not mark it as reviewed" do
      log_in_as(@verified_user)
      assert_not @unreviewed_version.reviewed?

      get admin_version_path(@unreviewed_version)
      assert_response :success

      @unreviewed_version.reload
      assert_not @unreviewed_version.reviewed?
    end

    # === Destroy (Soft Delete) ===

    test "admin delete soft deletes version" do
      log_in_as(@admin)
      assert_no_difference("Version.count") do
        delete admin_version_path(@reviewed_version)
      end
      assert_redirected_to admin_versions_path
      assert_equal "Version moved to trash.", flash[:notice]

      @reviewed_version.reload
      assert @reviewed_version.discarded?
    end

    test "non-admin cannot delete version" do
      log_in_as(@verified_user)
      delete admin_version_path(@reviewed_version)
      assert_redirected_to root_path

      @reviewed_version.reload
      assert_not @reviewed_version.discarded?
    end

    test "guest cannot delete version" do
      delete admin_version_path(@reviewed_version)
      assert_redirected_to root_path

      @reviewed_version.reload
      assert_not @reviewed_version.discarded?
    end

    # === Index excludes discarded ===

    test "index excludes discarded versions" do
      log_in_as(@admin)
      @reviewed_version.discard

      get admin_versions_path
      assert_response :success
      # Discarded version should not appear in the index
      assert_no_match @reviewed_version.id.to_s, response.body
    end

    # === Trash ===

    test "admin can view trash" do
      log_in_as(@admin)
      @reviewed_version.discard

      get trash_admin_versions_path
      assert_response :success
      # Discarded version should appear in trash
      assert_match "trash", response.body.downcase
    end

    test "non-admin cannot view trash" do
      log_in_as(@verified_user)
      get trash_admin_versions_path
      assert_redirected_to root_path
    end

    test "guest cannot view trash" do
      get trash_admin_versions_path
      assert_redirected_to root_path
    end

    # === Restore ===

    test "admin can restore discarded version" do
      log_in_as(@admin)
      @reviewed_version.discard
      assert @reviewed_version.discarded?

      post restore_admin_version_path(@reviewed_version)
      assert_redirected_to admin_versions_path
      assert_equal "Version restored.", flash[:notice]

      @reviewed_version.reload
      assert_not @reviewed_version.discarded?
    end

    test "non-admin cannot restore version" do
      log_in_as(@verified_user)
      @reviewed_version.discard

      post restore_admin_version_path(@reviewed_version)
      assert_redirected_to root_path

      @reviewed_version.reload
      assert @reviewed_version.discarded?
    end

    test "guest cannot restore version" do
      @reviewed_version.discard

      post restore_admin_version_path(@reviewed_version)
      assert_redirected_to root_path

      @reviewed_version.reload
      assert @reviewed_version.discarded?
    end

    # === Permanently Delete ===

    test "admin can permanently delete version" do
      log_in_as(@admin)
      @reviewed_version.discard

      assert_difference("Version.count", -1) do
        delete permanently_delete_admin_version_path(@reviewed_version)
      end
      assert_redirected_to trash_admin_versions_path
      assert_equal "Version permanently deleted.", flash[:notice]
    end

    test "non-admin cannot permanently delete version" do
      log_in_as(@verified_user)
      @reviewed_version.discard

      assert_no_difference("Version.count") do
        delete permanently_delete_admin_version_path(@reviewed_version)
      end
      assert_redirected_to root_path
    end

    test "guest cannot permanently delete version" do
      @reviewed_version.discard

      assert_no_difference("Version.count") do
        delete permanently_delete_admin_version_path(@reviewed_version)
      end
      assert_redirected_to root_path
    end

    private

    def log_in_as(user)
      post login_path, params: { email: user.email, password: "password123" }
    end
  end
end
