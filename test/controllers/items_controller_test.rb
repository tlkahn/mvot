require "test_helper"

class ItemsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @item = items(:one)
  end

  test "deleting a word leads to its verse" do
    assert_difference("Item.count", -1) { delete item_path(@item) }

    assert_redirected_to line_path(@item.original.line)
    assert Original.exists?(@item.original_id)
    follow_redirect!
    assert_select ".flash-notice", /Item was successfully destroyed/
  end

  test "links in a dictionary entry lead to the site they come from, outside mvot" do
    stored = <<~HTML
      <p><a href="/definition/nirmala#skt">nirmala</a> <a href="https://example.com/a">b</a> <a href="#note">c</a></p>
    HTML
    entry = Lemma.create!(lemma: "vimala", iast: "vimala", definition_html: stored)
    get query_word_entry_path("vimala")

    outside, *others = css_select(".scraped-content a")
    assert_equal [ "https://www.wisdomlib.org/definition/nirmala#skt", "_blank", "noopener" ], %w[href target rel].map { |name| outside[name] }
    assert_equal [ '<a href="https://example.com/a">b</a>', '<a href="#note">c</a>' ], others.map(&:to_html)
    assert_equal stored, entry.reload.definition_html
  end
end
