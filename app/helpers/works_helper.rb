module WorksHelper
  # A stored category that is no longer in the list has to be an option, or the form would send an empty one.
  def category_options(work)
    Work::CATEGORIES | [ work.category ].compact
  end
end
