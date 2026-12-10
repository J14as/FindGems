class CreateFeatureTags < ActiveRecord::Migration[8.1]
  def change
    create_table :feature_tags do |t|
      t.string :name, null: false
      t.string :slug, null: false

      t.timestamps
    end

    add_index :feature_tags, :name, unique: true
    add_index :feature_tags, :slug, unique: true
    add_index :feature_tags, :name, using: :gin, opclass: :gin_trgm_ops, name: "index_feature_tags_on_name_trgm"
  end
end
