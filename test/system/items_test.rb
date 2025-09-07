require "application_system_test_case"

class ItemsTest < ApplicationSystemTestCase
  setup do
    @item = items(:one)
  end

  test "visiting the index" do
    visit items_url
    assert_selector "h1", text: "Items"
  end

  test "should create item" do
    visit items_url
    click_on "New item"

    fill_in "Form", with: @item.form
    fill_in "Gloss", with: @item.gloss
    fill_in "Gram", with: @item.gram
    fill_in "Lemma", with: @item.lemma
    fill_in "Original", with: @item.original_id
    fill_in "Pos", with: @item.pos
    fill_in "Seq", with: @item.seq
    click_on "Create Item"

    assert_text "Item was successfully created"
    click_on "Back"
  end

  test "should update Item" do
    visit item_url(@item)
    click_on "Edit this item", match: :first

    fill_in "Form", with: @item.form
    fill_in "Gloss", with: @item.gloss
    fill_in "Gram", with: @item.gram
    fill_in "Lemma", with: @item.lemma
    fill_in "Original", with: @item.original_id
    fill_in "Pos", with: @item.pos
    fill_in "Seq", with: @item.seq
    click_on "Update Item"

    assert_text "Item was successfully updated"
    click_on "Back"
  end

  test "should destroy Item" do
    visit item_url(@item)
    click_on "Destroy this item", match: :first

    assert_text "Item was successfully destroyed"
  end
end
