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

    # === Mark Reviewed ===

    test "admin can mark version as reviewed" do
      log_in_as(@admin)
      assert_not @unreviewed_version.reviewed?

      post mark_reviewed_admin_version_path(@unreviewed_version)
      assert_redirected_to admin_versions_path

      @unreviewed_version.reload
      assert @unreviewed_version.reviewed?
      assert_equal @admin, @unreviewed_version.reviewed_by
    end

    test "mark reviewed preserves unreviewed filter param" do
      log_in_as(@admin)
      post mark_reviewed_admin_version_path(@unreviewed_version, unreviewed: "true")
      assert_redirected_to admin_versions_path(unreviewed: "true")
    end

    test "non-admin cannot mark version as reviewed" do
      log_in_as(@verified_user)
      post mark_reviewed_admin_version_path(@unreviewed_version)
      assert_redirected_to root_path

      @unreviewed_version.reload
      assert_not @unreviewed_version.reviewed?
    end

    # === Mark All Reviewed ===

    test "admin can mark all unreviewed versions as reviewed" do
      log_in_as(@admin)
      unreviewed_count = Version.unreviewed.count
      assert unreviewed_count > 0

      post mark_all_reviewed_admin_versions_path
      assert_redirected_to admin_versions_path

      assert_equal 0, Version.unreviewed.count
    end

    test "mark all reviewed sets reviewed_by to current admin" do
      log_in_as(@admin)
      post mark_all_reviewed_admin_versions_path

      Version.where(reviewed: true).find_each do |version|
        assert_equal @admin.id, version.reviewed_by_id
      end
    end

    test "non-admin cannot mark all versions as reviewed" do
      log_in_as(@verified_user)
      unreviewed_count = Version.unreviewed.count

      post mark_all_reviewed_admin_versions_path
      assert_redirected_to root_path

      assert_equal unreviewed_count, Version.unreviewed.count
    end

    private

    def log_in_as(user)
      post login_path, params: { email: user.email, password: "password123" }
    end
  end
end
