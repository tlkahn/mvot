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

  test "two works without a slug can be saved" do
    works = %w[Śivasūtra Spandakārikā].map { |name| Work.create!(name: name, slug: "") }

    assert_equal [ nil, nil ], works.map { |work| work.reload.slug }
  end

  test "a work saved with an empty subcategory stays last in its category" do
    last, first = [ nil, "Śaiva" ].map { |subcategory| Work.create!(name: "Tantrasāra", category: "Veda", subcategory: subcategory) }
    last.update!(subcategory: "")

    assert_equal [ first, last ], Work.where(category: "Veda").in_list_order
  end
end
