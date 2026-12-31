require "test_helper"

class ItemsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @item = items(:one)
  end

  test "deleting a word leads to its verse" do
    assert_difference("Item.count", -1) { delete item_path(@item) }

    assert_redirected_to line_path(@item.original.line)
    assert Original.exists?(@item.original_id)
    follow_redirect!
    assert_select ".flash-notice", /Item was successfully destroyed/
  end
end
