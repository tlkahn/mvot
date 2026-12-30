# Records the editor's work on pp. 8-10 of manuscript A9, VBT 1.35-1.48 (issue #73).
#
#   bin/rails runner script/a9_readings_p8_10.rb                                only shows what would change
#   APPLY=yes EDITOR_EMAIL=... bin/rails runner script/a9_readings_p8_10.rb     saves the changes, all or none
#
# EDITOR_EMAIL is the user who is named in the version history.
#
# It saves nothing if there is a conflict, for example a base text that is no longer as expected. Changes that are
# already in the data are listed as DONE, so it can be run again.
require Rails.root.join("lib/scripts/a9_pages_8_to_10")

exit 1 unless A9Pages8To10.new.run(apply: ENV["APPLY"] == "yes", editor_email: ENV["EDITOR_EMAIL"])
