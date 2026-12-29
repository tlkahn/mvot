ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "mocha/minitest"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Configure fixture class mappings for irregular plurals
    set_fixture_class lacunae: Lacuna

    # Add more helper methods to be used by all tests here...
  end
end

module IconAssertions
  # The buttons with only an icon in this part of the page, in this order, each with a tooltip and a label
  def assert_icon_buttons(names, within)
    buttons = css_select("#{within} .tool-btn")

    assert_equal names, buttons.map { |button| button["title"] }
    assert_equal names, buttons.map { |button| button["aria-label"] }
    assert buttons.all? { |button| button.at_css("svg.icon") && button.text.blank? }, "Not only icons: #{buttons.to_html}"
  end
end
ActionDispatch::IntegrationTest.include IconAssertions
