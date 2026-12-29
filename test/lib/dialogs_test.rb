require "test_helper"

# The web view of the desktop window has no confirm() dialog. It answers "no" without asking.
class DialogsTest < ActiveSupport::TestCase
  test "confirmations use dialogs.js instead of the browser's confirm" do
    files = Dir[Rails.root.join("app/{javascript,views}/**/*.{js,erb}")]
    callers = files.reject { |file| file.end_with?("dialogs.js") }.select { |file| File.read(file).match?(/(?<![\w.])(window\.)?confirm\(/) }

    assert_empty callers
    assert_match "Turbo.config.forms.confirm = ask", File.read(Rails.root.join("app/javascript/application.js"))
    assert_match 'pin "dialogs"', File.read(Rails.root.join("config/importmap.rb"))
  end
end
