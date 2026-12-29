require "test_helper"

class IconHelperTest < ActionView::TestCase
  test "icon draws an SVG that screen readers skip" do
    svg = Nokogiri::HTML5.fragment(icon(:edit)).at_css("svg.icon")

    assert_equal "true", svg["aria-hidden"]
    assert_equal "currentColor", svg["stroke"]
    assert svg.at_css("path")["d"].present?
  end

  test "icon_label gives a tooltip and a label" do
    link = Nokogiri::HTML5.fragment(link_to(icon(:edit), "/", class: "tool-btn", **icon_label("Edit"))).at_css("a.tool-btn")

    assert_equal "Edit", link["title"]
    assert_equal "Edit", link["aria-label"]
  end

  test "an icon that does not exist is an error" do
    assert_raises(KeyError) { icon(:unknown) }
  end
end
