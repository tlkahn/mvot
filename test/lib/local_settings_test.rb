require "test_helper"

class LocalSettingsTest < ActiveSupport::TestCase
  setup do
    @env = ENV.to_h.slice(*LocalSettings::KEYS)
    @file = LocalSettings.file
    LocalSettings::KEYS.each { |key| ENV.delete(key) }
    LocalSettings.file = Rails.root.join("tmp/test_settings_#{Process.pid}")
    LocalSettings.load!
  end

  teardown do
    LocalSettings.file.delete if LocalSettings.file.exist?
    LocalSettings.file = @file
    LocalSettings::KEYS.each { |key| ENV[key] = @env[key] }
  end

  test "a saved value is used at once and again after a restart" do
    assert_empty LocalSettings.save("SANSKRIT_API_KEY" => "abc")
    assert_equal "abc", ENV["SANSKRIT_API_KEY"]
    assert_equal :saved, LocalSettings.source("SANSKRIT_API_KEY")

    restart

    assert_equal "abc", ENV["SANSKRIT_API_KEY"]
    assert_equal :saved, LocalSettings.source("SANSKRIT_API_KEY")
  end

  test "a variable from the shell wins" do
    LocalSettings.save("TRANSLITERATION_API_URL" => "http://127.0.0.1:1")
    restart("TRANSLITERATION_API_URL" => "http://127.0.0.1:2")

    LocalSettings.save("TRANSLITERATION_API_URL" => "http://127.0.0.1:3")

    assert_equal "http://127.0.0.1:2", ENV["TRANSLITERATION_API_URL"]
    assert_equal :shell, LocalSettings.source("TRANSLITERATION_API_URL")
  end

  test "a blank secret keeps the old one until it is removed" do
    LocalSettings.save("SANSKRIT_API_KEY" => "abc")

    LocalSettings.save("SANSKRIT_API_KEY" => "")
    assert_equal "abc", ENV["SANSKRIT_API_KEY"]

    LocalSettings.save({}, [ "SANSKRIT_API_KEY" ])
    assert_nil ENV["SANSKRIT_API_KEY"]
    assert_nil LocalSettings.source("SANSKRIT_API_KEY")
  end

  test "a blank normal value goes back to the default" do
    LocalSettings.save("USE_REAL_GENAI" => "true")
    LocalSettings.save("USE_REAL_GENAI" => "")

    assert_nil ENV["USE_REAL_GENAI"]
  end

  test "removing the saved OpenAI key brings back the one from the credentials" do
    Rails.application.credentials.stubs(:dig).with(:openai, :api_key).returns("built-in")
    LocalSettings.save("OPENAI_API_KEY" => "mine")
    assert_equal "mine", ENV["OPENAI_API_KEY"]

    LocalSettings.save({}, [ "OPENAI_API_KEY" ])

    assert_equal "built-in", ENV["OPENAI_API_KEY"]
    assert_equal :credentials, LocalSettings.source("OPENAI_API_KEY")
  end

  test "removing a key wins over a new value for it" do
    LocalSettings.save("SANSKRIT_API_KEY" => "abc")

    LocalSettings.save({ "SANSKRIT_API_KEY" => "def" }, [ "SANSKRIT_API_KEY" ])

    assert_nil ENV["SANSKRIT_API_KEY"]
  end

  test "an empty variable in the shell switches a saved key off" do
    LocalSettings.save("OPENAI_API_KEY" => "abc")

    restart("OPENAI_API_KEY" => "")

    assert_equal "", ENV["OPENAI_API_KEY"]
    assert_equal :shell, LocalSettings.source("OPENAI_API_KEY")
  end

  test "other lines in the file are kept" do
    LocalSettings.file.write("# my notes\nEDITOR=emacs\n\nSANSKRIT_API_KEY=abc\n")

    LocalSettings.save("SANSKRIT_API_KEY" => "def")

    assert_equal "# my notes\nEDITOR=emacs\n\nSANSKRIT_API_KEY=def\n", LocalSettings.file.read
  end

  test "quotes around a value written by hand are not part of it, as in .env" do
    LocalSettings.file.write(%(OPENAI_API_KEY="abc"\nSANSKRIT_API_KEY='it"s'\nTRANSLITERATION_API_URL="http://127.0.0.1:1\n))

    restart

    assert_equal [ "abc", 'it"s', '"http://127.0.0.1:1' ], ENV.values_at("OPENAI_API_KEY", "SANSKRIT_API_KEY", "TRANSLITERATION_API_URL")
  end

  test "a value entered with quotes means the same at once and after a restart" do
    LocalSettings.save("SANSKRIT_API_KEY" => '"abc"')
    assert_equal "abc", ENV["SANSKRIT_API_KEY"]

    restart

    assert_equal "abc", ENV["SANSKRIT_API_KEY"]
  end

  test "only the owner can read the file" do
    LocalSettings.save("SANSKRIT_API_KEY" => "abc")

    assert_equal "600", LocalSettings.file.stat.mode.to_s(8).last(3)
  end

  test "refuses values that cannot work and saves nothing" do
    [ { "SANSKRIT_API_KEY" => "a b" }, { "SANSKRIT_API_KEY" => "a\nOPENAI_API_KEY=x" }, { "OPENAI_API_KEY" => "a\u0000b" },
      { "TRANSLITERATION_API_URL" => "file:///etc/passwd" }, { "TRANSLITERATION_API_URL" => "nonsense" },
      { "TRANSLITERATION_API_URL" => "https://127.0.0.1:5443" }, { "TRANSLITERATION_API_URL" => "http://127.0.0.1:5101/api" },
      { "TRANSLITERATION_API_URL" => "http://127.0.0.1:0" },
      { "TRANSLITERATION_API_URL" => "http://127.0.0.1:65536" } ].each do |values|
      assert_equal values.keys, LocalSettings.save(values.merge("USE_REAL_GENAI" => "true")).keys, values.inspect
      assert_nil ENV["USE_REAL_GENAI"]
      assert_not LocalSettings.file.exist?
    end
  end

  test "two saves at the same time keep both values" do
    write = LocalSettings.method(:write)
    LocalSettings.define_singleton_method(:write) { |saved| sleep 0.1; write.call(saved) }

    [ "OPENAI_API_KEY", "SANSKRIT_API_KEY" ].map { |key| Thread.new { LocalSettings.save(key => "abc") } }.each(&:join)

    assert_equal %w[abc abc], ENV.values_at("OPENAI_API_KEY", "SANSKRIT_API_KEY")
  ensure
    LocalSettings.define_singleton_method(:write, write)
  end

  test "tests do not use the settings of the real app" do
    assert_not_equal Rails.root.join(".env.local"), @file.cleanpath
  end

  test "surrounding spaces from copy and paste are dropped" do
    LocalSettings.save("OPENAI_API_KEY" => " key\n")

    assert_equal "key", ENV["OPENAI_API_KEY"]
  end

  test "no other variable can be set" do
    LocalSettings.save("PATH" => "/evil", "SANSKRIT_API_KEY" => "abc")
    assert_not_includes LocalSettings.file.read, "PATH"

    path = ENV["PATH"]
    LocalSettings.file.write("PATH=/evil\nnonsense\n\nSANSKRIT_API_KEY=def\n")
    restart
    assert_equal path, ENV["PATH"]
    assert_equal "def", ENV["SANSKRIT_API_KEY"]
  end

  private

  def restart(shell = {})
    LocalSettings::KEYS.each { |key| ENV[key] = shell[key] }
    LocalSettings.load!
  end
end
