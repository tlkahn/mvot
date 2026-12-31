require "test_helper"

# Pages without a link, or that did not work, are gone (#100)
class PagesTest < ActionDispatch::IntegrationTest
  test "nothing is left to create works, verses and words" do
    creating = routes.select { |route| route.defaults[:action].in?(%w[new create]) }.map { |route| route.defaults[:controller] }

    assert_empty creating & %w[works lines items admin/markdown_imports]
  end

  private

  # Without those of Rails and its engines
  def routes
    Rails.application.routes.routes.select { |route| route.defaults[:controller] && !route.defaults[:controller].match?(%r{\A(rails|turbo|active_storage|action_mailbox)/}) }
  end
end
