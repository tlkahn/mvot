# Says that a line of a manuscript holds a verse, or a part of it. `position` orders the lines of the verse.
class ManuscriptLinePlace < ApplicationRecord
  belongs_to :manuscript_line, inverse_of: :places
  belongs_to :line
end
