class AddVulgateManuscriptToWorks < ActiveRecord::Migration[8.0]
  def change
    # Add the column as nullable (works without manuscripts will have null)
    add_reference :works, :vulgate_manuscript, null: true, foreign_key: { to_table: :manuscripts }

    # Set default vulgate manuscript for existing works that have manuscripts
    reversible do |dir|
      dir.up do
        execute <<-SQL
          UPDATE works
          SET vulgate_manuscript_id = (
            SELECT id FROM manuscripts
            WHERE manuscripts.work_id = works.id
            ORDER BY id
            LIMIT 1
          )
          WHERE vulgate_manuscript_id IS NULL
            AND EXISTS (SELECT 1 FROM manuscripts WHERE manuscripts.work_id = works.id)
        SQL
      end
    end
  end
end
