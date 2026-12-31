require "test_helper"

# Every page opens, and a link leads to it. Pages without a link, or that did not work, are gone (#100)
class PagesTest < ActionDispatch::IntegrationTest
  # What scripts and other programs open
  WITHOUT_LINK = {
    "items#browse" => "the dictionary window, Emacs and Obsidian",
    "manuscript_images#show" => "the images in the pages",
    "sanskrit_fragments#analyze" => "Emacs",
    "sanskrit_fragments#index" => "Emacs, for the analysed text",
    "sanskrit_fragments#show" => "the same page for a single text",
    "search#index" => "the search bar"
  }.freeze

  test "every page opens, and a link leads to it" do
    changed_records.each { |record| record.versions.create!(event: "update") }
    opened, failed = follow_links_from root_path

    assert_empty failed
    assert_equal WITHOUT_LINK.keys, (pages - opened).sort
  end

  test "nothing is left to create works, verses, words and segments" do
    creating = routes.select { |route| route.defaults[:action].in?(%w[new create]) }.map { |route| route.defaults[:controller] }

    assert_empty creating & %w[works lines items originals admin/markdown_imports]
  end

  test "only a verse has a history, and readings are listed for a verse or a manuscript" do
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

  def changed_records
    translation = lines(:two).translations.create!(content: "A translation", translation_work: translation_works(:one))
    [ lines(:one), items(:one), originals(:one), readings(:one), translation ]
  end

  # The pages that opened, as controller#action, and the links that failed
  def follow_links_from(start)
    links, opened, failed = [ [ start, nil ] ], [], []

    # The list grows while the pages are read
    links.each do |path, from|
      get path
      follow_redirect! while response.redirect?
      next failed << "#{path} on #{from}: #{response.status}" unless response.successful?

      opened << page(Rails.application.routes.recognize_path(path))
      next unless response.media_type == "text/html"

      targets = css_select("a[href^='/']").map { |link| link["href"].sub(/#.*/, "") }.uniq - links.map(&:first)
      links.concat(targets.map { |target| [ target, path ] })
    rescue StandardError => error
      failed << "#{path} on #{from}: #{error.class}"
    end

    [ opened, failed ]
  end

  def pages = routes.select { |route| route.verb == "GET" }.map { |route| page(route.defaults) }.uniq

  def page(route) = route.values_at(:controller, :action).join("#")

  # Without those of Rails and its engines
  def routes
    Rails.application.routes.routes.select { |route| route.defaults[:controller] && !route.defaults[:controller].match?(%r{\A(rails|turbo|active_storage|action_mailbox)/}) }
  end
end
