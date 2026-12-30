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
  test "the witnesses are the manuscripts with a reading in the work, by number" do
    work, other = %w[Vijñānabhairava Tantrasāra].map { |name| Work.create!(name: name) }
    with, without, elsewhere = [ [ work, %w[S1328 A9 S617 A10] ], [ work, %w[G] ], [ other, %w[B28] ] ].map do |owner, sigla|
      sigla.map { |siglum| owner.manuscripts.create!(title: siglum, identifiers: { items: [ { type: "siglum", value: siglum } ] }) }
    end
    { work => with * 2, other => elsewhere }.each do |owner, manuscripts|
      line = owner.lines.create!(raw_line: "किं वा")
      manuscripts.each { |manuscript| line.readings.create!(manuscript: manuscript, lemma_text: "kiṃ", reading_text: "kim") }
    end

    assert_equal %w[A9 A10 S617 S1328], work.witnesses.map(&:siglum)
    assert_not_includes work.witnesses, without.first
  end
end
