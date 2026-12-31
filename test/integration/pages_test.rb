require "test_helper"

# Pages without a link, or that did not work, are gone (#100)
class PagesTest < ActionDispatch::IntegrationTest
  test "nothing is left to create works, verses, words and segments" do
    creating = routes.select { |route| route.defaults[:action].in?(%w[new create]) }.map { |route| route.defaults[:controller] }

    assert_empty creating & %w[works lines items originals admin/markdown_imports]
  end

  test "only a verse has a history, and readings are listed for a verse" do
    paths = routes.map { |route| route.path.spec.to_s.delete_suffix("(.:format)") }.uniq

    assert_equal [ "/lines/:line_id/history" ], paths.grep(/history/)
    assert_equal [ "/lines/:line_id/readings", "/manuscripts/:id/readings" ], paths.grep(/readings\z/).sort
  end

  test "every route leads to an action" do
    without_action = routes.reject do |route|
      "#{route.defaults[:controller].camelize}Controller".safe_constantize&.action_methods&.include?(route.defaults[:action])
    end

    assert_empty without_action.map { |route| "#{route.verb} #{route.path.spec}" }
  end

  private

  # Without those of Rails and its engines
  def routes
    Rails.application.routes.routes.select { |route| route.defaults[:controller] && !route.defaults[:controller].match?(%r{\A(rails|turbo|active_storage|action_mailbox)/}) }
  end
end
