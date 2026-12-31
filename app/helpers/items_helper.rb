module ItemsHelper
  WISDOMLIB = "https://www.wisdomlib.org"

  # A dictionary entry is a part of a page of wisdomlib.org. Its links have no host, so in mvot they led nowhere
  def dictionary_entry(html)
    entry = Nokogiri::HTML5.fragment(html)
    entry.css("a[href^='/definition/']").each do |link|
      link["href"] = "#{WISDOMLIB}#{link["href"]}"
      link["target"] = "_blank"
      link["rel"] = "noopener"
    end
    entry.to_html.html_safe
  end
end
