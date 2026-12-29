require "test_helper"

class EditorialNotesJobTest < ActiveSupport::TestCase
  include ActionCable::TestHelper

  # Without this, the retry is sent without force, and the job skips it because there are notes.
  test "the retry button after a failed regeneration knows that there are notes" do
    reading = readings(:orthographic_variant)
    reading.update!(editorial_notes: "old")
    Reading.any_instance.stubs(:generate_editorial_notes_for_variant!).raises("Request failed: 401")

    assert_raises(RuntimeError) { EditorialNotesJob.new.perform(reading.id, force: true) }

    button = broadcasts("line_#{reading.line_id}_readings").last
    assert_match "Click to retry", button
    assert_match(/has-notes-value=\\*"true/, button)
  end
end
