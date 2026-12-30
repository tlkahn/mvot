require "test_helper"

# Tags such as {ms:B28} in the notes on a verse (#62)
class NotesHelperTest < ActionView::TestCase
  include WitnessData, ApplicationHelper, ReadingsHelper, WitnessesHelper

  setup { @verse, @b28 = verse("VBT 1.2"), manuscript("B28") }

  test "a tag becomes a link to the verse in the manuscript if its lines are imported" do
    outline(@b28, 1, @verse => [ 0 ])

    link = note("See {ms:B28}, *too*").at("a")
    assert_equal [ "B28", line_witness_path(@verse, @b28), "manuscript-panel" ], [ link.text, link["href"], link["data-turbo-frame"] ]
    assert_equal "VBT 1.2 in B28", link["title"]
    assert_equal "See B28, too", note("See {ms:B28}, *too*").text.strip
    assert_equal "too", note("See {ms:B28}, *too*").at("em").text
  end

  test "a tag becomes a link if a reading of the verse has an old image" do
    record(@verse, @b28, { "deva" => "devi" }, pdf_link: { dzi_path: "scan/page_5.dzi" })

    assert_equal line_witness_path(@verse, @b28), note("{ms:B28}").at("a")&.[]("href")
  end

  test "without an image of the verse a tag is plain text, and a tooltip says why" do
    record(@verse, @b28, { "deva" => "devi" })

    tag = note("{ms:B28}").at(".manuscript-tag")
    assert_equal [ "span", "B28", "No image of VBT 1.2 in B28" ], [ tag&.name, tag&.text, tag&.[]("title") ]
    assert_equal "B28", note("{ms:B28}").text.strip
  end

  test "an unknown siglum is plain text and marked, also if another work has the manuscript" do
    manuscript("S617", work: works(:one))
    outline(@b28, 1, @verse => [ 0 ])

    tags = note("{ms:C123} {ms:S617} {ms:B28}").css(".manuscript-tag--unknown")
    assert_equal [ [ "C123", "No manuscript of this work has the siglum C123" ], [ "S617", "No manuscript of this work has the siglum S617" ] ],
                 tags.map { |tag| [ tag.text, tag["title"] ] }
    assert_equal "C123 S617 B28", note("{ms:C123} {ms:S617} {ms:B28}").text.strip
  end

  test "spaces around the siglum are ignored" do
    outline(@b28, 1, @verse => [ 0 ])

    assert_equal "a B28 b", note("a {ms: B28 } b").text.strip
    assert_equal [ "B28" ], note("a {ms: B28 } b").css("a").map(&:text)
    assert_equal "{ms: } {ms:}", note("{ms: } {ms:}").text.strip
  end

  test "tags in code stay as they are" do
    outline(@b28, 1, @verse => [ 0 ])

    [ "`{ms:B28}`", "```\n{ms:B28}\n```", "    {ms:B28}" ].each do |code|
      assert_equal [ "{ms:B28}", 0 ], [ note(code).at("code").text.strip, note(code).css("a, .manuscript-tag").size ], code
    end
    assert_equal [ "{ms:B28}", "B28" ], note("`{ms:B28}` {ms:B28}").css("code, a").map(&:text)
  end

  test "in another link the siglum is plain text, because links cannot be nested" do
    outline(@b28, 1, @verse => [ 0 ])

    links = note("[the *reading* of {ms:B28}](https://example.org) and {ms:B28}").css("a")
    assert_equal [ [ "the reading of B28", "https://example.org" ], [ "B28", line_witness_path(@verse, @b28) ] ], links.map { |link| [ link.text, link["href"] ] }
    assert_equal "B28", note("[{ms:B28}](https://example.org)").text.strip
  end

  test "a siglum and the text around it are escaped" do
    siglum = "A&1 <\"b'"
    outline(manuscript(siglum), 1, @verse => [ 0 ])

    [ "{ms:#{siglum}}", "[{ms:#{siglum}}](https://example.org)", "{ms:C#{siglum}}" ].each do |tag|
      part = note("1 < 2 & &lt;img src=x> #{tag}")
      assert_equal "1 < 2 & <img src=x> #{tag[/\{ms:(.*)\}/, 1]}", part.text.strip
      assert_equal 1, part.css("p *").size, tag
    end
    assert_equal "VBT 1.2 in #{siglum}", note("{ms:#{siglum}}").at("a")["title"]
  end

  test "a note without a tag is the same as its Markdown, and needs no query" do
    [ nil, "", "Plain", "A \"quote\" & `code`  \nnext[^1]\n\n|a|b|\n|-|-|\n|1|2|\n\n- [ ] x\n\n[^1]: foot", "{B28} ms:B28", "{ms:}" ].each do |text|
      assert_no_queries { assert_equal markdown(text), note_html(text, @verse) }
    end
  end

  test "many notes need as many queries as one" do
    verses = [ @verse, verse("VBT 1.3"), verse("VBT 1.18") ].map { |verse| Line.find(verse.id) }
    outline(@b28, 1, verses.first => [ 0 ], verses.last => [ 0 ])
    record(verses.second, manuscript("S617"), { "vā" => "ca" }, pdf_link: { dzi_path: "scan/page_5.dzi" })

    html = nil
    assert_queries_count(3) { html = verses.map { |verse| note_html("{ms:B28} {ms:S617} {ms:X}", verse) } }
    assert_equal [ %w[B28], %w[S617], %w[B28] ], html.map { |note| Nokogiri::HTML5.fragment(note).css("a").map(&:text) }
  end

  private

  def note(text) = Nokogiri::HTML5.fragment(note_html(text, @verse))
end
