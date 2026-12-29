require "test_helper"

class LineAnalysisJobTest < ActiveSupport::TestCase
  include ActionCable::TestHelper

  setup do
    TransliterationService.any_instance.stubs(:healthy?).returns(false)
    @line = lines(:one)
    @line.originals.destroy_all
    @line.originals.create!(original: "old", seq: 1).items.create!(seq: 1, form: "old", lemma: "old", pos: "n", gram: "m", gloss: "g", notes: "by hand")
  end

  test "a new analysis replaces the old one" do
    answer '[{"original":"new","items":[{"form":"new","lemma":"new","pos":"n","gram":"m","gloss":"g"}]}]'

    LineAnalysisJob.new.perform(@line.id, force: true)

    assert_equal [ "new" ], @line.originals.reload.map(&:original)
  end

  test "the old analysis stays until the new one has arrived" do
    Line.any_instance.stubs(:analyze).raises("no network")

    assert_raises(RuntimeError) { LineAnalysisJob.new.perform(@line.id, force: true) }
    assert_equal "by hand", @line.originals.reload.first&.items&.first&.notes
  end

  test "an unusable answer keeps the old analysis and is reported" do
    [ "", "[]" ].each do |json|
      answer json

      LineAnalysisJob.new.perform(@line.id, force: true)

      assert_equal "by hand", @line.originals.reload.first&.items&.first&.notes, json
      assert_match "Analysis failed", broadcasts("line_#{@line.id}").last
    end
  end

  private

  def answer(json) = Line.any_instance.stubs(:analyze).returns(json)
end
