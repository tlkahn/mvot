require "test_helper"

class ManuscriptPageTest < ActiveSupport::TestCase
  include WitnessData

  setup do
    @a9, @verse, @next_verse = manuscript("A9"), verse("VBT 1.2"), verse("VBT 1.3")
  end

  test "the pages before and after are the next ones that have a verse" do
    [ 2, 5, 8 ].each { |number| outline(@a9, number, @verse => [ number ]) }
    outline(@a9, 1, {})                    # blank
    outline(@a9, 3, {}, duplicate_of: 2)
    outline(@a9, 6, {})                    # another text
    add_line(6, 1)
    outline(manuscript("B28"), 4, @verse => [ 0 ])

    assert_equal [ 2, 8 ], [ page(5).previous_with_verse, page(5).next_with_verse ].map(&:number)
    assert_nil page(2).previous_with_verse
    assert_nil page(8).next_with_verse
  end

  test "the first verse on a page is the one that goes on from the page before" do
    # The first line has no verse. The second holds the end of a verse and the start of the next, saved the other way round.
    outline(@a9, 5, {})
    add_line(5, 1)
    line = add_line(5, 2)
    line.places.create!(line: @next_verse, position: 0)
    line.places.create!(line: @verse, position: 3)

    assert_equal @verse, page(5).first_verse
  end

  private

  def page(number) = @a9.pages.find_by!(number: number)

  # A line that holds no verse yet
  def add_line(number, position)
    page(number).lines.create!(key: format("p%03d.l%02d", number, position), position: position, crop_sha256: "0" * 64, outline: [ [ 0, 0 ], [ 9, 0 ], [ 9, 9 ] ])
  end
end
