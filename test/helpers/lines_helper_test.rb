require "test_helper"

class LinesHelperTest < ActionView::TestCase
  test "the number of a verse is its locus without the short name of the work" do
    { "VBT 1.7ab" => "1.7ab", "VSpkC1.9:3" => "1.9:3", "AbhTs 1.3–AbhTs 1.4 [1/2]" => "1.3–1.4 [1/2]", "1.1" => "1.1", "maṅgala" => "maṅgala" }.each do |locus, number|
      assert_equal number, verse_number(Line.new(locus: locus))
    end
  end
end
