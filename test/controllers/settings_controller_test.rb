require "test_helper"

class SettingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @env = ENV.to_h.slice(*LocalSettings::KEYS)
    @file = LocalSettings.file
    LocalSettings::KEYS.each { |key| ENV.delete(key) }
    LocalSettings.file = Rails.root.join("tmp/test_settings_page_#{Process.pid}")
    LocalSettings.load!
  end

  teardown do
    LocalSettings.file.delete if LocalSettings.file.exist?
    LocalSettings.file = @file
    LocalSettings::KEYS.each { |key| ENV[key] = @env[key] }
  end

  test "is linked from every page" do
    get works_path

    assert_select "header a[href=?]", settings_path
  end

  test "saves the form and never sends a secret back" do
    patch settings_path, params: { settings: { "SANSKRIT_API_KEY" => "very-secret", "TRANSLITERATION_API_URL" => "http://127.0.0.1:9" } }
    assert_redirected_to settings_path
    follow_redirect!

    assert_equal "very-secret", ENV["SANSKRIT_API_KEY"]
    assert_select "input[name=?][value=?]", "settings[TRANSLITERATION_API_URL]", "http://127.0.0.1:9"
    assert_select "[data-setting=SANSKRIT_API_KEY]", text: /saved here/i
    assert_no_match(/very-secret/, response.body)
  end

  test "removes a secret" do
    LocalSettings.save("SANSKRIT_API_KEY" => "very-secret")

    patch settings_path, params: { settings: { "SANSKRIT_API_KEY" => "" }, remove: [ "SANSKRIT_API_KEY" ] }

    assert_nil ENV["SANSKRIT_API_KEY"]
  end

  test "shows why a value was refused" do
    patch settings_path, params: { settings: { "TRANSLITERATION_API_URL" => "nonsense" } }

    assert_response :unprocessable_entity
    assert_select ".form-errors li", text: /TRANSLITERATION_API_URL/
    assert_select ".form-errors", text: /Nothing was saved.*enter new keys again/m
    assert_nil ENV["TRANSLITERATION_API_URL"]
  end

  test "a refused form keeps the other choices" do
    LocalSettings.save("SANSKRIT_API_KEY" => "abc", "USE_REAL_GENAI" => "true")

    patch settings_path, params: { settings: { "USE_REAL_GENAI" => "", "TRANSLITERATION_API_URL" => "nonsense" }, remove: [ "SANSKRIT_API_KEY" ] }

    assert_select "input[type=checkbox][name=?]:not([checked])", "settings[USE_REAL_GENAI]"
    assert_select "input[type=checkbox][name='remove[]'][value=SANSKRIT_API_KEY][checked]"
  end

  test "a variable from the shell cannot be changed here" do
    ENV["TRANSLITERATION_API_URL"] = "http://127.0.0.1:2"
    LocalSettings.load!

    get settings_path

    assert_select "input[name=?][disabled]", "settings[TRANSLITERATION_API_URL]"
    assert_select "[data-setting=TRANSLITERATION_API_URL]", text: /shell/i
  end

  test "a form in which everything is locked can be sent" do
    patch settings_path

    assert_redirected_to settings_path
  end

  test "keys do not reach the log" do
    filtered = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
      .filter("settings" => { "OPENAI_API_KEY" => "very-secret", "SANSKRIT_API_KEY" => "very-secret" })

    assert_no_match(/very-secret/, filtered.inspect)
  end

  test "another website can neither read nor change the settings" do
    get settings_path, headers: { "Sec-Fetch-Site" => "cross-site" }
    assert_response :forbidden

    patch settings_path, params: { settings: { "SANSKRIT_API_KEY" => "evil" } }, headers: { "Sec-Fetch-Site" => "same-site" }
    assert_response :forbidden
    assert_nil ENV["SANSKRIT_API_KEY"]
  end
end
