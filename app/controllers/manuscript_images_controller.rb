# The page images are next to the data and not in public/, so the web server does not send them.
class ManuscriptImagesController < ApplicationController
  # GET /manuscript_images/:name
  def show
    file = ManuscriptPage.find_by!(image: params[:name]).image_file
    return head :not_found unless file.file?

    expires_in 1.year, public: true, immutable: true # The name is the hash of the image.
    send_file file, disposition: "inline"
  end
end
