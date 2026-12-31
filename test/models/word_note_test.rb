require "test_helper"

class WordNoteTest < ActiveSupport::TestCase
  test "a note without a block of fields is only text" do
    assert_equal [ {}, "As in *B28*" ], split("As in *B28*")
    assert_equal [ {}, "" ], split(nil)
    assert_equal [ {}, "One\n\n---\n\nTwo" ], split("One\n\n---\n\nTwo")
  end

  test "a block at the start holds fields" do
    assert_equal [ { "sv" => "anackaṃ", "testt" => "AbhT 30.95" }, "First a\n\n---\n\ntechnical term" ],
                 split("---\nsv: anackaṃ\ntestt: AbhT 30.95\n---\nFirst a\n\n---\n\ntechnical term\n")
    assert_equal [ { "testt" => "MVT 1.18" }, "" ], split("---\ntestt: MVT 1.18\n---\n")
  end

  test "a block that cannot be read stays in the text" do
    [ "---\nsv: [a\n---\nText", "---\nA line, not a field\n---\nText", "--- a dash", "---",
      "---\nsv: !!float abc\n---\nText", "---\nsv: 2024-01-01\n---\nText" ].each { |notes| assert_equal [ {}, notes ], split(notes) }
  end

  test "the word is written as in the verse" do
    item = Item.new(form: "भेद", iast: "bheda", notes: "Text")
    assert_equal "bheda", item.note.word
    assert_equal "भेद", Item.new(form: "भेद", notes: "Text").note.word

    item.notes = "---\nlemma: bhinna\n---"
    assert_equal "bhinna", item.note.word
    item.notes = "---\nlemma: bhinna\nsv: triśirobhedabhinnaṃ\ntestt: MVT 3.12-15\n---"
    assert_equal [ "triśirobhedabhinnaṃ", "MVT 3.12-15" ], [ item.note.word, item.note.testimonia ]
  end

  private

  def split(notes) = WordNote.new(Item.new(notes: notes)).then { |note| [ note.fields, note.text ] }
end
