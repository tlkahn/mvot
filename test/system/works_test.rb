require "application_system_test_case"

class WorksTest < ApplicationSystemTestCase
  test "a work without a category can be created, changed, and saved with all works" do
    visit new_work_path
    fill_in "Name", with: "Śivasūtra"
    click_button "Create Work"
    assert_text "Work was successfully created."

    visit edit_work_path(Work.last)
    fill_in "Name", with: "Spandakārikā"
    click_button "Update Work"
    assert_text "Work was successfully updated."

    visit edit_all_works_path
    click_button "Update All Works"
    assert_text "Successfully updated #{Work.count} work(s)."
  end
end
