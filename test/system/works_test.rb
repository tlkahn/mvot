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

  test "a category that is no longer in the list is not lost" do
    work = works(:one)
    work.update_column(:category, "Material from Indonesia")
    visit edit_all_works_path
    click_button "Update All Works"

    assert_text "#{work.name}: Category is not included in the list."
    assert_equal "Material from Indonesia", work.reload.category
  end
end
