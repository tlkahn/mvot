require "test_helper"

class NoSignInTest < ActionDispatch::IntegrationTest
  test "the start page lists the works" do
    get root_path

    assert_response :success
    assert_select "a", text: works(:one).name
  end

  test "edit pages open without an account" do
    [ edit_work_path(works(:one)), edit_line_path(lines(:one)), edit_reading_path(readings(:orthographic_variant)),
      admin_versions_path, new_admin_markdown_import_path ].each do |path|
      get path
      assert_response :success, path
    end
  end

  test "an edit is recorded without a user" do
    assert_difference "Version.count", 1 do
      patch line_path(lines(:one)), params: { line: { translation_en: "Changed without an account" } }
    end

    version = Version.last
    assert_nil version.user
    assert_equal "Local", version.editor_name
  end

  test "no route is left for accounts" do
    paths = Rails.application.routes.routes.map { |route| route.path.spec.to_s }

    assert_empty paths.grep(/login|logout|signup|password|verif|users/)
  end
end
