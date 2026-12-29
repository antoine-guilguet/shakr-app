class CreateRecipeNotes < ActiveRecord::Migration[8.1]
  def change
    create_table :recipe_notes do |t|
      t.references :recipe, null: false, foreign_key: true, index: false
      t.references :user, null: false, foreign_key: true
      t.text :body, null: false
      t.integer :rating
      t.timestamps

      t.index [ :recipe_id, :user_id, :created_at ]
      t.check_constraint "rating BETWEEN 1 AND 5", name: "recipe_notes_rating_range"
    end
  end
end
