require "test_helper"

module Admin
  class VersionsControllerTest < ActionDispatch::IntegrationTest
    setup do
      @unreviewed_version = versions(:unreviewed_line_update)
      @reviewed_version = versions(:reviewed_line_update)
    end

    # === ===

    test "opens versions index" do
      get admin_versions_path
      assert_response :success
    end

    # === Index ===

    test "views all versions" do
      get admin_versions_path
      assert_response :success
      assert_select "table.versions-table"
    end

    test "index filters by unreviewed" do
      get admin_versions_path(unreviewed: "true")
      assert_response :success
    end

    test "index filters by type" do
      get admin_versions_path(type: "Line")
      assert_response :success
    end

    test "index filters by since date" do
      get admin_versions_path(since: 1.day.ago.iso8601)
      assert_response :success
    end

    # === Show ===

    test "views version details" do
      get admin_version_path(@unreviewed_version)
      assert_response :success
    end

    test "show displays version metadata" do
      get admin_version_path(@unreviewed_version)
      assert_response :success
      assert_select ".version-meta"
    end

    test "show displays changes diff" do
      get admin_version_path(@unreviewed_version)
      assert_response :success
      assert_select ".version-section"
    end

    # === Auto-review on view ===

    test "viewing a version marks it as reviewed" do
      assert_not @unreviewed_version.reviewed?

      get admin_version_path(@unreviewed_version)
      assert_response :success

      @unreviewed_version.reload
      assert @unreviewed_version.reviewed?
    end

    # === Destroy (Soft Delete) ===

    test "delete soft deletes version" do
      assert_no_difference("Version.count") do
        delete admin_version_path(@reviewed_version)
      end
      assert_redirected_to admin_versions_path
      assert_equal "Version moved to trash.", flash[:notice]

      @reviewed_version.reload
      assert @reviewed_version.discarded?
    end

    # === Index excludes discarded ===

    test "index excludes discarded versions" do
      @reviewed_version.discard

      get admin_versions_path
      assert_response :success
      # Discarded version should not appear in the index
      assert_no_match @reviewed_version.id.to_s, response.body
    end

    # === Trash ===

    test "views trash" do
      @reviewed_version.discard

      get trash_admin_versions_path
      assert_response :success
      # Discarded version should appear in trash
      assert_match "trash", response.body.downcase
    end

    # === Restore ===

    test "restores discarded version" do
      @reviewed_version.discard
      assert @reviewed_version.discarded?

      post restore_admin_version_path(@reviewed_version)
      assert_redirected_to admin_versions_path
      assert_equal "Version restored.", flash[:notice]

      @reviewed_version.reload
      assert_not @reviewed_version.discarded?
    end

    # === Permanently Delete ===

    test "permanently deletes version" do
      @reviewed_version.discard

      assert_difference("Version.count", -1) do
        delete permanently_delete_admin_version_path(@reviewed_version)
      end
      assert_redirected_to trash_admin_versions_path
      assert_equal "Version permanently deleted.", flash[:notice]
    end
  end
end
