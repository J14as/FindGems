class CreateGemFeatures < ActiveRecord::Migration[8.1]
  def change
    create_table :gem_features do |t|
      t.references :ruby_gem, null: false, foreign_key: true
      t.references :feature_tag, null: false, foreign_key: true
      t.integer :relevance_score, default: 10, null: false

      t.timestamps
    end

    add_index :gem_features, %i[ruby_gem_id feature_tag_id], unique: true
    add_index :gem_features, :relevance_score
  end
end
