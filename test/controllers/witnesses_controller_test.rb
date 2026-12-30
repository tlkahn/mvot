require "test_helper"

# One verse in one manuscript (#61)
class WitnessesControllerTest < ActionDispatch::IntegrationTest
  include WitnessData

  setup do
    @verse, @b28 = verse("VBT 1.2"), manuscript("B28")
  end

  test "each line has its page, its number, what it reads and who says so" do
    lines = outline(@b28, 2, @verse => [ 0, 1 ]) + outline(@b28, 3, @verse => [ 2, 3 ])
    [ { machine_reading: "adyāpi <na>" }, { machine_reading: "nivrtto", editor_reading: "nivṛtto", checked: true },
      { machine_reading: "saṃsayaḥ", editor_reading: "saṃśayaḥ" }, {} ].each_with_index { |attributes, i| lines[i].update!(attributes) }
    outline(manuscript("A9"), 7, @verse => [ 0 ])
    get line_witness_path(@verse, @b28)

    assert_response :success
    assert_select "title", "B28: VBT 1.2"
    assert_select ".manuscript-view h1", "B28: VBT 1.2"
    assert_equal [ "p. 2", "p. 3" ], css_select(".manuscript-lines h2").map(&:text)
    assert_equal [ [ "1", "adyāpi <na>", "Machine draft" ], [ "2", "nivṛtto", "Checked by the editor" ],
                   [ "1", "saṃśayaḥ", "Corrected by the editor, not checked" ], [ "2", "", "Not read" ] ],
                 css_select(".manuscript-lines li").map { |line| [ line["value"], line.at_css(".manuscript-reading")&.text.to_s, line.at_css(".badge").text ] }
    assert_select ".manuscript-edition p", @verse.iast
  end

  test "the edition is in Devanagari if there is no IAST" do
    get line_witness_path(verse("VBT 1.3", nil, raw_line: "किं वा नवात्म"), @b28)

    assert_select ".manuscript-edition p", "किं वा नवात्म"
  end

  test "a manuscript of another work does not have the verse" do
    get line_witness_path(@verse, manuscripts(:kashmir_manuscript))

    assert_response :not_found
  end

  test "a line without a locus has a name too" do
    { { anchor: { prev: "VBT 1.6", next: "VBT 1.7", gap_index: 1, gap_count: 2 } } => "B28: VBT 1.6–VBT 1.7 [1/2]", {} => "B28: line without a number" }.each do |meta, name|
      get line_witness_path(verse(nil, "bhairava uvāca", meta: meta), @b28)

      assert_select "title", name
      assert_select ".manuscript-view h1", name
    end
  end

  test "it leads to the verse before and after, also if the manuscript does not have it" do
    speaker, last = verse(nil, "bhairava uvāca"), verse("VBT 1.3")
    names = [ "Previous: VBT 1.2", "Next: VBT 1.3" ]

    get line_witness_path(speaker, @b28)
    assert_icon_buttons names, ".manuscript-verses"
    assert_equal [ @verse, last ].map { |line| line_witness_path(line, @b28) }, css_select(".manuscript-verses a").pluck("href")
    { @verse => [ "Next: line without a number" ], last => [ "Previous: line without a number" ] }.each do |line, expected|
      get line_witness_path(line, @b28)
      assert_icon_buttons expected, ".manuscript-verses"
    end
  end
end
