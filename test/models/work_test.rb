require "test_helper"

class WorkTest < ActiveSupport::TestCase
  test "an empty category is saved as nil" do
    [ "", "  " ].each do |empty|
      work = Work.new(name: "Śivasūtra", category: empty)

      assert work.save, work.errors.full_messages.to_sentence
      assert_nil work.reload.category
    end
  end

  test "a category that is not in the list is refused" do
    work = Work.new(name: "Śivasūtra", category: "Tantra")

    assert_not work.save
    assert_equal [ :category ], work.errors.attribute_names
  end
end
