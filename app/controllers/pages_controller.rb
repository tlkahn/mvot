class PagesController < ApplicationController
  def about
    markdown_path = Rails.root.join("site-title.md")
    @content = File.read(markdown_path)
  end
end
