module ApplicationCable
  class Connection < ActionCable::Connection::Base
    # No identification needed for public broadcasts like versions_badge
    # The turbo_stream_from helper handles stream authorization
  end
end
