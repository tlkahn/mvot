require "test_helper"

class ManuscriptLineTest < ActiveSupport::TestCase
  include WitnessData

  setup do
    @a9 = manuscript("A9")
    @verse, @next_verse = verse("VBT 1.2"), verse("VBT 1.3")
  end

  test "the lines of a verse are listed in the order of the text, also if its pages are not" do
    outline(@a9, 44, @verse => [ 2 ])
    outline(@a9, 45, @verse => [ 0, 1 ])

    assert_equal %w[p045.l01 p045.l02 p044.l01], @verse.manuscript_lines.map(&:key)
  end

  test "the lines of a verse in one manuscript, in the order of the text" do
    b28 = manuscript("B28")
    outline(b28, 45, @verse => [ 0 ])
    outline(@a9, 1, @verse => [ 1 ])
    outline(b28, 42, @verse => [ 1, 2 ])

    assert_equal %w[p045.l01 p042.l01 p042.l02], @verse.lines_in(b28).map(&:key)
    assert_empty @next_verse.lines_in(b28)
  end

  test "a line can hold several verses" do
    line, = outline(@a9, 1, @verse => [ 0 ])
    line.places.create!(line: @next_verse, position: 0)

    assert_equal [ line ], @next_verse.manuscript_lines.to_a
    assert_equal [ @verse, @next_verse ], line.reload.verses.sort_by(&:id)
  end

  test "deleting a verse keeps the lines of the manuscript" do
    line, = outline(@a9, 1, @verse => [ 0 ])
    @verse.destroy!

    assert_empty line.reload.places
  end

  test "deleting a manuscript deletes its pages and lines" do
    outline(@a9, 1, @verse => [ 0 ])
    @a9.destroy!

    assert_equal [ 0, 0, 0 ], [ ManuscriptPage, ManuscriptLine, ManuscriptLinePlace ].map(&:count)
  end

  test "a page or line cannot be there twice" do
    line, = outline(@a9, 1, @verse => [ 0 ])

    assert_raises(ActiveRecord::RecordNotUnique) { line.page.dup.save! }
    assert_raises(ActiveRecord::RecordNotUnique) { line.dup.save! }
    assert_raises(ActiveRecord::RecordNotUnique) { line.places.first.dup.save! }
  end
end
