# A line of writing on a page. The outline is in pixels of the page image, before the page is turned.
# `machine_reading` is a draft that nobody checked. It never becomes a Reading.
class ManuscriptLine < ApplicationRecord
  belongs_to :page, class_name: "ManuscriptPage", foreign_key: :manuscript_page_id, inverse_of: :lines
  has_many :places, class_name: "ManuscriptLinePlace", inverse_of: :manuscript_line
  has_many :verses, through: :places, source: :line
end
